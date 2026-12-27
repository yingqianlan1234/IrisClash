import 'dart:convert';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/connection/ai/change.dart';
import 'package:fl_clash/features/connection/ai/gateway.dart';
import 'package:fl_clash/features/connection/ai/snapshot.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

const _host = 'www.example.org';
const _first = Rule(
  id: 87,
  profileId: 5,
  content: 'other.example.org',
  ruleTarget: 'DIRECT',
  order: 'a0',
);
const _second = Rule(
  id: 19,
  profileId: 5,
  content: _host,
  ruleTarget: 'Office',
  order: 'a1',
);
const _edit = {
  'type': 'update',
  'domain': _host,
  'policy': 'DIRECT',
  'id': 'R2',
};
const _add = {'type': 'add', 'domain': _host, 'policy': 'G1', 'before': 'R2'};

Sample _sample(List<Rule> rules, {int count = 1}) {
  final now = DateTime.utc(2026, 1, 1);
  return Sample.capture(
    profile: const Profile(id: 5, autoUpdateDuration: Duration.zero),
    rules: rules,
    connections: List.generate(
      count,
      (i) => TrackerInfo(
        id: i + 100,
        start: now.subtract(const Duration(seconds: 5)),
        metadata: const Metadata(
          host: 'https://www.example.org/private?token=fake',
          network: 'tcp',
          destinationPort: '443',
          processPath: 'private',
          sourceIP: '192.0.2.1',
        ),
        chains: const ['Fast', 'Office'],
        rule: 'Domain',
        rulePayload: _host,
        ruleIndex: 1,
        uploadSpeed: 0,
        download: 23,
      ),
    ),
    lines: const [
      Group(
        name: 'Office',
        type: GroupType.Selector,
        all: [
          Proxy(name: 'Fast', type: 'test'),
          Proxy(name: 'token:fake', type: 'test'),
        ],
      ),
    ],
    delays: const {
      'https://test.example.org/private?token=fake': {'Fast': -1},
    },
    now: now,
  );
}

class _Memory implements RuleStore {
  List<Rule> rows;
  int puts = 0;
  bool wrong = false;
  _Memory(this.rows);
  @override
  Future<void> transaction(Future<void> Function() work) => work();
  @override
  Future<List<Rule>> read(Profile profile) async => List.of(rows);
  @override
  Future<void> put(Rule rule, {required bool insertOnly}) async {
    expect(insertOnly, !rows.any((row) => row.id == rule.id));
    puts++;
    rows = [
      for (final r in rows)
        if (r.id != rule.id) r,
      rule,
    ]..sort((a, b) => a.order!.compareTo(b.order!));
    if (wrong) rows = rows.reversed.toList();
  }
}

void main() {
  test(
    'only bounded redacted records, relevant lines and verified IDs leave the sample',
    () {
      final sample = _sample([_first, _second], count: 14);
      final json = jsonEncode(sample.data);
      expect(sample.data['connections'], hasLength(10));
      expect(json, contains('"host":"www.example.org"'));
      expect(json, contains('"timeout":true'));
      expect(json, contains('"uploadBps":0'));
      expect(json, contains('"id":"R2"'));
      for (final text in [
        'private',
        'token',
        'fake',
        '192.0.2.1',
        'https://',
        'other.example.org',
      ]) {
        expect(json, isNot(contains(text)));
      }
      expect(sample.positions, {'R1': 0, 'R2': 1});
      expect(sample.groups, {'G1': 'Office'});
    },
  );

  test('sensitive aliases, credentials and URLs are blocked', () {
    for (final text in [
      'https://example.org/?x=y',
      'Bearer fake',
      'myToken',
      'IC-FAKE-FAKE-FAKE',
      'a@example.org',
    ]) {
      expect(alias(text), isNull);
      expect(
        () => _sample([]).payload(text, [], null),
        throwsA(AssistantError.sensitive),
      );
    }
    expect(hostOnly('https://user:fake@example.org'), isNull);
    expect(hostOnly('192.0.2.1'), isNull);
  });

  test(
    'update follows DAO position rather than primary key or sorted ID',
    () async {
      final db = _Memory([_first, _second]);
      final change = ProposedChange.check(_sample(db.rows), _edit);
      expect(change.rule.id, 19);
      await change.confirm(db, () => true);
      expect(db.rows, [_first, _second.copyWith(ruleTarget: 'DIRECT')]);
      await expectLater(
        change.confirm(db, () => true),
        throwsA(AssistantError.expired),
      );
      expect(db.puts, 1);
    },
  );

  test('before R2 creates one key strictly between its neighbours', () async {
    final anchor = _second.copyWith(
      ruleAction: RuleAction.DOMAIN_SUFFIX,
      content: 'example.org',
    );
    final db = _Memory([_first, anchor]);
    final change = ProposedChange.check(_sample(db.rows), _add);
    await change.confirm(db, () => true);
    expect(db.rows, [_first, change.rule, anchor]);
    expect(change.rule.rawValue, 'DOMAIN,www.example.org,Office');
  });

  test('unsupported, duplicate and shadowed drafts cannot write', () {
    final sample = _sample([_first, _second]);
    expect(
      () => ProposedChange.check(_sample([]), {..._add, 'before': null}),
      throwsA(AssistantError.unsupported),
    );
    for (final draft in [
      {..._edit, 'id': 'R1'},
      {..._edit, 'id': 'R3'},
      {..._edit, 'policy': 'Office'},
      {..._edit, 'domain': 'different.org'},
      {..._add, 'before': 'R0'},
    ]) {
      expect(
        () => ProposedChange.check(sample, draft),
        throwsA(AssistantError.unsupported),
      );
    }
    expect(
      () => ProposedChange.check(sample, _add),
      throwsA(AssistantError.duplicate),
    );
    expect(
      () => ProposedChange.check(sample, {..._add, 'policy': 'DIRECT'}),
      throwsA(AssistantError.shadow),
    );
    final suffix = _first.copyWith(
      ruleAction: RuleAction.DOMAIN_SUFFIX,
      content: 'example.org',
    );
    expect(
      () => ProposedChange.check(_sample([suffix, _second]), _edit),
      throwsA(AssistantError.shadow),
    );
    expect(
      () => ProposedChange.check(
        _sample([_first, _second.copyWith(profileId: null)]),
        _edit,
      ),
      throwsA(AssistantError.unsupported),
    );
  });

  test(
    'changed order blocks persistence and incorrect readback never retries',
    () async {
      final db = _Memory([_second, _first]);
      final sample = _sample([_first, _second]);
      await expectLater(
        ProposedChange.check(sample, _edit).confirm(db, () => true),
        throwsA(AssistantError.stale),
      );
      expect(db.puts, 0);
      db.rows = [_first, _second];
      await expectLater(
        ProposedChange.check(sample, _edit).confirm(db, () => false),
        throwsA(AssistantError.stale),
      );
      expect(db.puts, 0);
      db.wrong = true;
      await expectLater(
        ProposedChange.check(sample, _edit).confirm(db, () => true),
        throwsA(AssistantError.unverified),
      );
      expect(db.puts, 1);
    },
  );
}
