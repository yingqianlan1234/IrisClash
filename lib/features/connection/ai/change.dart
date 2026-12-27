import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/database.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter/foundation.dart';

import 'gateway.dart';
import 'snapshot.dart';

Future<List<Rule>> readAssistantRules(Profile? profile) async {
  if (profile == null) return [];
  final dao = database.rulesDao;
  return profile.type == ProfileType.custom
      ? dao.queryProfileRules(profile.id).get()
      : dao.queryAddedRules(profile.id).get();
}

abstract interface class RuleStore {
  Future<void> transaction(Future<void> Function() work);
  Future<List<Rule>> read(Profile profile);
  Future<void> put(Rule rule, {required bool insertOnly});
}

class ProfileRuleStore implements RuleStore {
  @override
  Future<void> transaction(Future<void> Function() work) =>
      database.transaction(work);
  @override
  Future<List<Rule>> read(Profile profile) async {
    final saved = await database.profilesDao.get(profile.id);
    if (saved == null ||
        saved.lastUpdateDate != profile.lastUpdateDate ||
        saved.type != profile.type ||
        saved.scriptId != profile.scriptId)
      throw AssistantError.stale;
    return readAssistantRules(profile);
  }

  @override
  Future<void> put(Rule rule, {required bool insertOnly}) => database.rulesDao
      .putRule(rule, profileId: rule.profileId, insertOnly: insertOnly);
}

class ProposedChange {
  final Sample sample;
  final int position;
  final Rule rule;
  final Rule? original;
  final _age = Stopwatch()..start();
  bool _consumed = false;
  ProposedChange._(this.sample, this.position, this.rule, this.original);

  factory ProposedChange.check(Sample sample, Map<String, dynamic> draft) {
    final profile = sample.profile;
    final type = draft['type'];
    final add = type == 'add';
    final host = draft['domain'];
    final policy = draft['policy'];
    final target = policy == 'DIRECT' ? 'DIRECT' : sample.groups[policy];
    final key = add ? 'before' : 'id';
    if (profile == null ||
        profile.scriptId != null ||
        (!add && type != 'update') ||
        draft.length != 4 ||
        !draft.containsKey(key) ||
        host is! String ||
        !sample.routes.containsKey(host) ||
        hostOnly(host) != host ||
        target == null)
      throw AssistantError.unsupported;
    final rules = sample.rules;
    final index = sample.positions[draft[key]];
    if (index == null) throw AssistantError.unsupported;
    final old = add ? null : rules[index];
    if (old != null &&
        (old.profileId != profile.id ||
            old.ruleAction != RuleAction.DOMAIN ||
            old.content?.toLowerCase() != host ||
            old.src ||
            old.noResolve ||
            old.customExit ||
            alias(old.ruleTarget) == null)) {
      throw AssistantError.unsupported;
    }
    for (final (i, r) in rules.indexed) {
      if (r.ruleAction == RuleAction.DOMAIN && matchesDomain(r, host)) {
        if (r.ruleTarget == target) throw AssistantError.duplicate;
        if (add || i != index) throw AssistantError.shadow;
      }
      if (i < index &&
          (matchesDomain(r, host) ||
              !const {
                RuleAction.DOMAIN,
                RuleAction.DOMAIN_SUFFIX,
                RuleAction.DOMAIN_KEYWORD,
              }.contains(r.ruleAction)))
        throw AssistantError.shadow;
    }
    final previous = index == 0 ? null : rules[index - 1];
    final next = rules.elementAtOrNull(index);
    if (add &&
        ((previous != null &&
                (previous.profileId != profile.id || previous.order == null)) ||
            (next?.profileId == profile.id && next?.order == null)))
      throw AssistantError.unsupported;
    final rule =
        old?.copyWith(ruleTarget: target) ??
        Rule(
          id: snowflake.id,
          profileId: profile.id,
          content: host,
          ruleTarget: target,
          order: indexing.generateKeyBetween(
            previous?.order,
            next?.profileId == profile.id ? next?.order : null,
          ),
        );
    if (add && rule.order == null) throw AssistantError.unsupported;
    return ProposedChange._(sample, index, rule, old);
  }

  Future<void> confirm(RuleStore store, bool Function() current) async {
    if (_consumed) throw AssistantError.expired;
    _consumed = true;
    final profile = sample.profile!;
    final expected = sample.rules.toList();
    if (original == null) {
      expected.insert(position, rule);
    } else {
      expected[position] = rule;
    }
    try {
      await store.transaction(() async {
        final before = await store.read(profile);
        if (!current() || !listEquals(before, sample.rules))
          throw AssistantError.stale;
        if (_age.elapsed >= const Duration(minutes: 2))
          throw AssistantError.expired;
        await store.put(rule, insertOnly: original == null);
        if (!listEquals(await store.read(profile), expected))
          throw AssistantError.unverified;
      });
      if (!listEquals(await store.read(profile), expected))
        throw AssistantError.unverified;
    } on AssistantError {
      rethrow;
    } catch (_) {
      throw AssistantError.unverified;
    }
  }
}
