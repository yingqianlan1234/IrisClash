import 'dart:convert';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';

import 'gateway.dart';

final _sensitive = RegExp(
  r'://|(?:user(?:name)?|account|key|pass|pwd)\s*[:：]|[/\\@?#=&%]|token|bearer|secret|password|passcode|auth|cookie|api[-_ ]?key|private[-_ ]?key|sk-|ic-[\da-z]{4}-|[a-z0-9_-]{28,}|密码|密钥|激活码|通行证|订阅链接|账号|\d{11,}|[\x00-\x1f\u200b-\u200f\u202a-\u202e\u2066-\u2069]',
  caseSensitive: false,
);

bool sensitive(String value) => _sensitive.hasMatch(value);

bool unsafeMessage(String value) =>
    sensitive(value) ||
    RegExp(
      r'(?:DOMAIN|DOMAIN-SUFFIX|DOMAIN-KEYWORD|RULE-SET|MATCH),',
      caseSensitive: false,
    ).hasMatch(value);

String? alias(String? value) =>
    value == null ||
        value.trim().isEmpty ||
        value.length > 80 ||
        sensitive(value) ||
        value.contains(',')
    ? null
    : value;

final _domain = RegExp(
  r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z](?:[a-z0-9-]{0,61}[a-z0-9])?$',
);

String? hostOnly(String input) {
  final uri = Uri.tryParse(input.contains('://') ? input : '//$input');
  if (uri == null || uri.userInfo.isNotEmpty) return null;
  final host = uri.host.toLowerCase();
  return host.length <= 253 && !sensitive(host) && _domain.hasMatch(host)
      ? host
      : null;
}

bool matchesDomain(Rule rule, String host) {
  final value = rule.content?.toLowerCase() ?? '';
  return switch (rule.ruleAction) {
    RuleAction.DOMAIN => host == value,
    RuleAction.DOMAIN_SUFFIX => host == value || host.endsWith('.$value'),
    RuleAction.DOMAIN_KEYWORD => host.contains(value),
    RuleAction.MATCH => true,
    _ => false,
  };
}

class Sample {
  final List<Rule> rules;
  final Profile? profile;
  final Map<String, String> groups;
  final Map<String, String?> routes;
  final Map<String, int> positions;
  final Map<String, Object?> data;
  Sample._(
    this.profile,
    this.rules,
    this.groups,
    this.routes,
    this.positions,
    this.data,
  );

  factory Sample.capture({
    required Profile? profile,
    required List<Rule> rules,
    required List<TrackerInfo> connections,
    required List<Group> lines,
    required DelayMap delays,
    required DateTime now,
  }) {
    final groups = <String, String>{};
    final ids = <String, String>{};
    for (final group in lines) {
      if (connections.isEmpty) break;
      final name = alias(group.name);
      if (name == null ||
          name == 'GLOBAL' ||
          name == 'DIRECT' ||
          name != name.trim() ||
          ids.containsKey(name))
        continue;
      final id = 'G${groups.length + 1}';
      ids[name] = id;
      groups[id] = name;
    }
    String? policy(String? name) => ids[name] ?? alias(name);
    final routes = <String, String?>{};
    final used = <String>{};
    final records = <Map<String, Object?>>[];
    for (final (i, t) in connections.take(10).indexed) {
      final host = hostOnly(t.metadata.host);
      final target = t.chains.lastOrNull;
      if (host != null) routes[host] = alias(target);
      used.addAll(t.chains);
      final port = int.tryParse(t.metadata.destinationPort);
      final index = t.ruleIndex;
      final hit =
          index != null &&
          index >= 0 &&
          index < rules.length &&
          rules[index].ruleAction.value.replaceAll('-', '').toLowerCase() ==
              t.rule.replaceAll('-', '').toLowerCase() &&
          (rules[index].content ?? '') == t.rulePayload &&
          rules[index].ruleTarget == target;
      records.add({
        'id': 'C${i + 1}',
        'host': host,
        'port': port != null && port > 0 && port <= 65535 ? port : null,
        'protocol': alias(t.metadata.network),
        'durationSeconds': (t.endedAt ?? now).difference(t.start).inSeconds,
        'uploadBps': t.uploadSpeed,
        'downloadBps': t.downloadSpeed,
        'uploadBytes': t.upload,
        'downloadBytes': t.download,
        'end': t.failure?.kind.name ?? t.end?.reason.name,
        'route': t.chains.reversed.map(policy).toList(),
        'actual': alias(t.chains.firstOrNull),
        'hit': {
          'type': alias(t.rule),
          'policy': policy(target),
          if (hit) 'id': 'R${index + 1}',
          if (t.rule.toLowerCase().startsWith('domain'))
            'match': alias(t.rulePayload),
        },
      });
    }
    final positions = <String, int>{};
    final fragments = <Object>[];
    for (final (i, r) in rules.indexed) {
      final relevant = routes.keys.any((h) => matchesDomain(r, h));
      if (routes.isEmpty || i != 0 && !relevant) continue;
      final id = 'R${i + 1}';
      positions[id] = i;
      fragments.add({
        'id': id,
        'type': r.ruleAction.value,
        'policy': policy(r.ruleTarget),
        'editable': r.profileId == profile?.id && profile != null,
        if (relevant &&
            (r.ruleAction == RuleAction.DOMAIN ||
                r.ruleAction == RuleAction.DOMAIN_SUFFIX ||
                r.ruleAction == RuleAction.DOMAIN_KEYWORD))
          'match': alias(r.content),
      });
    }
    final data = <String, Object?>{
      'sampledAt': now.toUtc().toIso8601String(),
      'connections': records,
      'groups': groups,
      'lines': [
        for (final name in used)
          if (alias(name) != null) _lineStatus(delays, name),
      ],
      'candidates': {
        for (final g in lines)
          if (used.contains(g.name) && ids.containsKey(g.name))
            ids[g.name]!: [
              for (final p in g.all.take(10))
                if (alias(p.name) != null) _lineStatus(delays, p.name),
            ],
      },
      'rules': fragments,
      if (routes.isNotEmpty) 'ruleCount': rules.length,
      if (routes.isNotEmpty)
        'version': profile?.lastUpdateDate?.toUtc().toIso8601String(),
    };
    return Sample._(
      profile,
      List.unmodifiable(rules),
      groups,
      routes,
      positions,
      data,
    );
  }

  static Map<String, Object?> _lineStatus(DelayMap delays, String name) {
    final tests = <Object>[];
    for (final e in delays.entries) {
      final ms = e.value[name];
      final host = hostOnly(e.key);
      if (ms == null || host == null || ms == 0) continue;
      tests.add({
        'target': host,
        'at': null,
        'ms': ms > 0 ? ms : null,
        'timeout': ms < 0,
      });
      if (tests.length == 3) break;
    }
    return {'name': alias(name), 'tests': tests, 'tested': tests.isNotEmpty};
  }

  String payload(String question, List<Message> history, String? receipt) {
    if (unsafeMessage(question) ||
        history.any((m) => unsafeMessage(m['content']!)) ||
        receipt != null && sensitive(receipt))
      throw AssistantError.sensitive;
    return const JsonEncoder.withIndent('  ').convert({
      'question': question,
      if (receipt != null) 'appReceipt': receipt,
      'snapshot': data,
    });
  }
}
