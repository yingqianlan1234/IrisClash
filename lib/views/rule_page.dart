import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

class RulePage extends StatelessWidget {
  const RulePage({
    super.key,
    required this.header,
    required this.body,
    this.actions,
    this.iconActions = const [],
    this.selectionActions = const [],
    this.searchState,
    this.isLoading = false,
    this.canSort = false,
  });

  final RuleHeader? header;
  final Widget body;
  final List<Widget>? actions;
  final List<IconButtonData> iconActions;
  final List<IconButtonData> selectionActions;
  final AppBarSearchState? searchState;
  final bool isLoading;
  final bool canSort;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final list = header?.expanded == true
        ? 'resources'
        : (header?.tab ?? RuleTab.scripts).name;
    return Scaffold(
      title: header == null ? l.script : l.ruleManagement,
      header: header,
      actions: actions,
      iconActions: iconActions,
      selectionActions: selectionActions,
      searchState: searchState,
      isLoading: isLoading,
      canSort: canSort,
      body: KeyedSubtree(key: PageStorageKey(list), child: body),
    );
  }
}

enum RuleTab { rules, scripts }

class RuleHeader extends StatelessWidget {
  const RuleHeader({
    super.key,
    required this.tab,
    required this.expanded,
    required this.select,
    required this.toggle,
  });
  final RuleTab tab;
  final bool expanded;
  final ValueChanged<RuleTab> select;
  final VoidCallback toggle;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!expanded)
            locateAny(
              context,
              const ['rules', 'list', 'scripts', 'add', 'sort', 'selectAll'],
              SegmentedControl<RuleTab>(
                segments: [
                  (RuleTab.rules, l.globalAddedRules),
                  (RuleTab.scripts, l.script),
                ],
                value: tab,
                onChanged: select,
              ),
            ),
          generateGroup([
            locateAny(
              context,
              const ['advanced', 'resources'],
              Semantics(
                expanded: expanded,
                child: ListItem(
                  title: Text(l.advancedResources),
                  trailing: GlyphIcon(
                    expanded ? AppGlyphs.chevronDown : AppGlyphs.chevronForward,
                  ),
                  onTap: toggle,
                ),
              ),
            ),
          ]),
          if (!expanded) ?settingsSelection(context),
        ],
      ),
    );
  }
}
