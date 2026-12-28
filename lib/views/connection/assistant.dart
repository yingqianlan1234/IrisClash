import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/connection/ai/change.dart';
import 'package:fl_clash/features/connection/ai/gateway.dart';
import 'package:fl_clash/features/connection/ai/prompt.dart';
import 'package:fl_clash/features/connection/ai/snapshot.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConnectionAssistant extends ConsumerStatefulWidget {
  final TrackerInfo? selected;
  final List<TrackerInfo> Function()? visible;
  final AssistantGateway Function() createGateway;
  const ConnectionAssistant({
    super.key,
    this.selected,
    this.visible,
    this.createGateway = AssistantGateway.new,
  });
  @override
  ConsumerState<ConnectionAssistant> createState() => _AssistantState();
}

typedef _Preview = ({
  Sample sample,
  List<Message> messages,
  String question,
  List<Group> lines,
});

class _AssistantState extends ConsumerState<ConnectionAssistant> {
  late final AssistantGateway _gateway;
  final _input = TextEditingController();
  final _history = <Message>[];
  String? _pass, _quota, _receipt, _reply;
  AssistantError? _error;
  _Preview? _preview;
  ProposedChange? _change;
  List<Group>? _lines;
  bool _busy = true, _list = false, _details = false, _malformed = false;

  @override
  void initState() {
    super.initState();
    _gateway = widget.createGateway();
    _run(() async {
      _pass = await preferences.assistantPass();
      await _refresh();
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _gateway.close();
    super.dispose();
  }

  Future<void> _refresh() async {
    final pass = _pass;
    if (pass == null) return;
    try {
      final quota = await _gateway.quota(pass);
      _quota = '${quota.used} / ${quota.limit}';
    } on AssistantError catch (e) {
      if (e == AssistantError.invalid) rethrow;
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AssistantError catch (e) {
      _error = e;
      if (e == AssistantError.invalid) {
        _pass = null;
        _quota = null;
        _receipt = null;
        _reply = null;
        _change = null;
        _preview = null;
        _history.clear();
        if (mounted) _input.clear();
        try {
          await preferences.saveAssistantPass(null);
        } catch (_) {}
      }
    } catch (_) {
      _error = AssistantError.network;
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
        });
    }
  }

  Future<void> _activate() async {
    final code = _input.text.trim();
    if (code.isEmpty) return;
    final pass = await _gateway.redeem(code);
    if (mounted) _input.clear();
    if (!await preferences.saveAssistantPass(pass))
      throw AssistantError.storage;
    _pass = pass;
    await _refresh();
  }

  Future<void> _prepare() async {
    final question = _input.text.trim();
    if (question.isEmpty && _receipt == null) return;
    final profile = ref.read(currentProfileProvider);
    final rules = widget.selected == null && !_list
        ? const <Rule>[]
        : await readAssistantRules(profile);
    if (!mounted) return;
    if (profile != ref.read(currentProfileProvider)) throw AssistantError.stale;
    final selected = widget.selected;
    final live = selected == null
        ? null
        : ref.read(requestsProvider)[selected.id];
    final lines = ref.read(groupsProvider);
    final sample = Sample.capture(
      profile: profile,
      rules: rules,
      connections: _list
          ? widget.visible!()
          : [
              if (selected != null)
                live != null && live.start == selected.start ? live : selected,
            ],
      lines: lines,
      delays: ref.read(delayDataSourceProvider),
      now: DateTime.now(),
    );
    final content = sample.payload(question, _history, _receipt);
    _preview = (
      sample: sample,
      lines: lines,
      question: question,
      messages: [
        const {'role': 'system', 'content': assistantPrompt},
        ..._history,
        {'role': 'user', 'content': content},
      ],
    );
    _details = false;
  }

  Future<void> _send() async {
    final preview = _preview!;
    _preview = null;
    _list = false;
    _details = false;
    if (preview.sample.profile != ref.read(currentProfileProvider)) {
      throw AssistantError.stale;
    }
    final raw = await _gateway.chat(_pass!, preview.messages);
    if (!mounted) return;
    final answer = parseAnswer(raw);
    _input.clear();
    _reply = answer.malformed
        ? answer.reply
        : answer.reply.replaceAll(
            RegExp(
              r'(?:DOMAIN(?:-SUFFIX|-KEYWORD)?|RULE-SET|MATCH),[^\n]+',
              caseSensitive: false,
            ),
            '…',
          );
    _malformed = answer.malformed;
    final receipt = _receipt;
    _receipt = null;
    if (!answer.malformed &&
        !unsafeMessage(answer.reply) &&
        answer.reply.length <= 1500) {
      _history.addAll([
        {'role': 'user', 'content': preview.question},
        {'role': 'assistant', 'content': answer.reply},
      ]);
      if (_history.length > 6) _history.removeRange(0, 2);
    }
    if (answer.rule case final rule?) {
      if (receipt != null ||
          preview.sample.routes.length != 1 ||
          preview.messages.length == 2)
        throw AssistantError.unsupported;
      _lines = preview.lines;
      _change = ProposedChange.check(preview.sample, rule);
    }
    await _refresh();
  }

  Future<void> _write() async {
    final change = _change!;
    _change = null;
    await change.confirm(
      ProfileRuleStore(),
      () =>
          mounted &&
          ref.read(currentProfileProvider) == change.sample.profile &&
          identical(ref.read(groupsProvider), _lines),
    );
    _reply = null;
    _receipt =
        'verified: ${change.rule.content}, R${change.position + 1}, ${change.rule.ruleTarget}';
    if (mounted &&
        ref.read(currentProfileProvider)?.id == change.sample.profile?.id) {
      ref
          .read(setupActionProvider.notifier)
          .applyProfileDebounce(silence: true);
    }
  }

  Widget _action(String label, Future<void> Function() action) => FilledButton(
    onPressed: _busy
        ? null
        : () {
            if (!_busy) _run(action);
          },
    child: Text(label),
  );

  Widget _cancel(AppLocalizations s) => TextButton(
    onPressed: _busy
        ? null
        : () => setState(() {
            _change = null;
            _preview = null;
            _details = false;
          }),
    child: Text(s.aiCancel),
  );

  List<Widget> _review(AppLocalizations s, ProposedChange change) {
    String route(String? name) =>
        name == 'DIRECT' ? s.aiDirect : name ?? s.aiDefault;
    final rule = change.rule;
    final old =
        change.original?.ruleTarget ?? change.sample.routes[rule.content];
    return [
      Text(rule.content!),
      Text('${s.aiBefore} · ${route(old)}'),
      Text('${s.aiAfter} · ${route(rule.ruleTarget)}'),
      Text('${s.aiPriority} · R${change.position + 1}'),
      Text(s.aiImpact),
      Text(change.original == null ? s.aiUndoAdd : s.aiUndoEdit),
      TextButton(
        onPressed: () => setState(() {
          _details = !_details;
        }),
        child: Text(s.aiDetails),
      ),
      if (_details) Text(rule.rawValue),
      _action(s.aiConfirm, _write),
      _cancel(s),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final active = _pass != null;
    final preview = _preview;
    final change = _change;
    final error = _error;
    return Scaffold(
      title: s.aiAsk,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (_quota != null)
                    locateSetting(
                      context,
                      'quota',
                      Text('${s.aiQuota} · $_quota'),
                    ),
                  if (error != null)
                    Text(
                      _explain(s, error),
                      style: TextStyle(color: context.colorScheme.error),
                    ),
                  if (_busy)
                    Text(s.aiWait)
                  else if (preview != null) ...[
                    Text(s.aiRecipient),
                    Text(
                      '${s.aiCount} · ${(preview.sample.data['connections'] as List).length}',
                    ),
                    for (final m in preview.messages.skip(1))
                      Text('${m['role']}\n${m['content']}'),
                    TextButton(
                      onPressed: () => setState(() {
                        _details = !_details;
                      }),
                      child: Text(s.aiDetails),
                    ),
                    if (_details) const Text(assistantPrompt),
                    _action(s.aiSend, _send),
                    _cancel(s),
                  ] else ...[
                    if (_history.isNotEmpty)
                      for (final m in _history.take(
                        _history.length -
                            (_reply == _history.last['content'] ? 1 : 0),
                      ))
                        if (m['content']!.isNotEmpty) Text(m['content']!),
                    if (_reply != null) ...[
                      if (_malformed) Text(s.aiMalformed),
                      Text(_reply!),
                    ],
                    if (change != null)
                      ..._review(s, change)
                    else ...[
                      if (active) ...[
                        if (_receipt != null) Text(s.aiSaved),
                        if (widget.visible == null)
                          Text(s.aiSettingsScope)
                        else ...[
                          Text(s.aiScope),
                          TextButton(
                            onPressed: () => setState(() {
                              _list = !_list;
                            }),
                            child: Text(_list ? s.aiSingle : s.aiList),
                          ),
                        ],
                      ],
                      locateAny(
                        context,
                        active
                            ? const ['assistant', 'question']
                            : const [
                                'assistant',
                                'activation',
                                'quota',
                                'question',
                                'preview',
                                'send',
                                'confirm',
                                'receipt',
                              ],
                        FilledInputTheme(
                          borderRadius: AppRadius.lg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: TextField(
                            controller: _input,
                            obscureText: !active,
                            autocorrect: false,
                            enableIMEPersonalizedLearning: false,
                            maxLines: active ? 4 : 1,
                            decoration: InputDecoration(
                              hintText: active ? s.aiPrompt : s.aiCode,
                            ),
                          ),
                        ),
                      ),
                      if (active)
                        locateAny(
                          context,
                          const ['preview', 'send', 'confirm', 'receipt'],
                          _action(
                            _receipt == null ? s.aiPreview : s.aiReceipt,
                            _prepare,
                          ),
                        )
                      else
                        _action(s.aiActivate, _activate),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _explain(AppLocalizations s, AssistantError error) => switch (error) {
  AssistantError.missing => s.aiMissing,
  AssistantError.revoked => s.aiRevoked,
  AssistantError.redeemed => s.aiRedeemed,
  AssistantError.invalid => s.aiInvalid,
  AssistantError.limited => s.aiLimited,
  AssistantError.unavailable => s.aiUnavailable,
  AssistantError.upstream => s.aiUpstream,
  AssistantError.network => s.aiNetwork,
  AssistantError.sensitive => s.aiSensitive,
  AssistantError.stale => s.aiStale,
  AssistantError.duplicate => s.aiDuplicate,
  AssistantError.shadow => s.aiShadow,
  AssistantError.unsupported => s.aiUnsupported,
  AssistantError.unverified => s.aiUnverified,
  AssistantError.storage => s.aiStorage,
  AssistantError.expired => s.aiExpired,
};
