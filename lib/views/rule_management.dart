import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/iris_motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/rules.dart';
import 'config/scripts.dart';
import 'resources.dart';
import 'rule_page.dart';

export 'rule_page.dart' show RuleTab;

class RuleManagementView extends ConsumerStatefulWidget {
  const RuleManagementView({
    super.key,
    this.initialTab = RuleTab.rules,
    this.showResources = false,
  });

  final RuleTab initialTab;
  final bool showResources;

  @override
  ConsumerState<RuleManagementView> createState() => _RuleManagementViewState();
}

class _RuleManagementViewState extends ConsumerState<RuleManagementView> {
  late RuleTab _tab = widget.initialTab;
  late bool _expanded = widget.showResources;
  final _selection = uniqueId;
  final _visited = <RuleTab>{};

  @override
  void initState() {
    super.initState();
    if (!_expanded) _retain(_tab);
  }

  // Keep auto-disposed lists and selection alive without rebuilding on edits.
  void _retain(RuleTab tab) {
    if (!_visited.add(tab)) return;
    switch (tab) {
      case RuleTab.rules:
        ref.listenManual(itemsProvider(_selection), (_, _) {});
        ref.listenManual(globalRulesProvider, (_, _) {});
      case RuleTab.scripts:
        ref.listenManual(scriptsProvider, (_, _) {});
    }
  }

  void _select(RuleTab tab) {
    _retain(tab);
    setState(() {
      _tab = tab;
      _expanded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final header = RuleHeader(
      tab: _tab,
      expanded: _expanded,
      select: _select,
      toggle: () {
        if (_expanded) {
          _select(_tab);
        } else {
          setState(() => _expanded = true);
        }
      },
    );
    return IrisPageArrival(
      destination: (_tab, _expanded),
      child: _expanded
          ? ResourcesView(header: header)
          : switch (_tab) {
              RuleTab.rules => AddedRulesView(
                header: header,
                selection: _selection,
              ),
              RuleTab.scripts => ScriptsView(header: header),
            },
    );
  }
}
