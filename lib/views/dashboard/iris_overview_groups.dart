part of 'iris_overview.dart';

IrisLabelCatalog _overviewLabelCatalog(List<Group> groups) =>
    resolveIrisLabelCatalog(
      groupNames: [for (final item in groups) item.name],
      nodesByGroup: {
        for (final item in groups)
          item.name: [for (final proxy in item.all) proxy.name],
      },
    );

class _OverviewGroups {
  List<Group>? _source;
  late IrisLabelCatalog _catalog;

  IrisLabelCatalog labels(WidgetRef ref) {
    final all = ref.watch(groupsProvider);
    final groups = all.isEmpty
        ? ref.watch(currentGroupsStateProvider).value
        : all;
    final previous = _source;
    if (!identical(previous, groups)) {
      if (previous == null || !_sameNames(previous, groups)) {
        _catalog = _overviewLabelCatalog(groups);
      }
      _source = groups;
    }
    return _catalog;
  }

  bool _sameNames(List<Group> a, List<Group> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (identical(a[i], b[i])) continue;
      final left = a[i].all, right = b[i].all;
      if (a[i].name != b[i].name || left.length != right.length) return false;
      for (var j = 0; j < left.length; j++) {
        if (left[j].name != right[j].name) return false;
      }
    }
    return true;
  }

  Mode modeOf(WidgetRef ref) =>
      ref.watch(patchClashConfigProvider.select((state) => state.mode));

  List<Group>? _current;
  Mode? _mode;
  String? _target;
  Group? _primary;

  Group? primary(WidgetRef ref) {
    final mode = modeOf(ref);
    final groups = ref.watch(currentGroupsStateProvider).value;
    final profileId = ref.watch(currentProfileIdProvider);
    final matchTarget = mode == Mode.rule && profileId != null
        ? ref.watch(profileMatchTargetProvider(profileId)).asData?.value
        : null;
    if (!identical(groups, _current) ||
        mode != _mode ||
        matchTarget != _target) {
      _current = groups;
      _mode = mode;
      _target = matchTarget;
      _primary = resolveOverviewPrimaryGroup(
        mode,
        groups,
        matchTarget: matchTarget,
      );
    }
    return _primary;
  }

  List<Group> display(WidgetRef ref) {
    final mode = modeOf(ref);
    final groups = ref.watch(currentGroupsStateProvider).value;
    return mode == Mode.rule
        ? [
            for (final item in groups)
              if (item.name != GroupName.GLOBAL.name) item,
          ]
        : groups;
  }
}

class _ExitMap extends ConsumerStatefulWidget {
  const _ExitMap({
    required this.link,
    required this.delay,
    required this.node,
    required this.embedded,
    required this.mode,
    required this.active,
    required this.paused,
    required this.available,
  });

  final int? delay;
  final String? node;
  final GlobeLink link;
  final bool embedded;
  final Mode mode;
  final bool active;
  final bool paused;
  final bool available;

  @override
  ConsumerState<_ExitMap> createState() => _ExitMapState();
}

class _ExitMapState extends ConsumerState<_ExitMap> {
  late final OutboundIpProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = ref.read(outboundIpProbeProvider.notifier);
    if (widget.node case final name?) _probe.watch(name);
  }

  @override
  void didUpdateWidget(_ExitMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.node == widget.node) return;
    if (oldWidget.node case final name?) _probe.unwatch(name);
    if (widget.node case final name?) _probe.watch(name);
  }

  @override
  void dispose() {
    if (widget.node case final name?) _probe.unwatch(name);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.node;
    final probedCode = name == null
        ? null
        : ref.watch(
            outboundIpProbeProvider.select(
              (state) => state.entryOf(name).value?.countryCode,
            ),
          );
    final upperProbed = probedCode?.toUpperCase();
    final hudText = switch ((widget.active, widget.paused, widget.mode)) {
      (false, _, _) => 'STANDBY',
      (true, true, _) => 'SUSPENDED',
      (true, false, Mode.direct) => 'DIRECT · LOCAL',
      (true, false, Mode.global) when !widget.available =>
        'GLOBAL · UNAVAILABLE',
      (true, false, _) when !widget.available => 'EXIT · UNAVAILABLE',
      _ when upperProbed != null && upperProbed.isNotEmpty =>
        'LOCAL → ${irisDestinationLabelOf(upperProbed)}',
      _ => context.appLocalizations.noData,
    };
    if (widget.embedded) {
      return GlobeScene(
        link: widget.link,
        active: widget.active && !widget.paused,
        mode: widget.mode,
        region: upperProbed,
        hudText: widget.link == GlobeLink.normal ? hudText : null,
        surface: context.colorScheme.surface,
        delay: widget.delay,
        ink: context.colorScheme.onSurface,
      );
    }
    return IrisMap(
      embedded: widget.embedded,
      beat: name == null
          ? 0
          : ref.watch(runTimeProvider.select((time) => (time ?? 0) ~/ 1000)),
      ink: context.colorScheme.irisSlate,
      node: name,
      country: upperProbed,
      hudText: widget.link == GlobeLink.normal ? hudText : null,
    );
  }
}
