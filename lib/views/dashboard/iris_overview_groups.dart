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
