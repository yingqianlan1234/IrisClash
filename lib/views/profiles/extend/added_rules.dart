import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/clash_config.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/rule_management.dart';
import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'exits.dart';

export 'exits.dart' show ExitsSection;

class AddedRulesContent extends ConsumerStatefulWidget {
  const AddedRulesContent({super.key});

  @override
  ConsumerState createState() => _AddedRulesContentState();
}

class _AddedRulesContentState extends ConsumerState<AddedRulesContent> {
  final _key = uniqueId;
  late int _profileId;

  Future<OutboundPick?> _pickTarget(
    BuildContext context,
    OutboundPick current,
  ) {
    final profileId = _profileId;
    final disabled =
        (ref.read(profileDisabledRuleIdsProvider(profileId)).value ??
                const <int>[])
            .toSet();
    final exits = {
      ...customExitsOf([
        ...?ref
            .read(globalRulesProvider)
            .value
            ?.where((rule) => !disabled.contains(rule.id)),
      ]),
      if (current.exit) current.name,
    };
    return showNestedSheet<OutboundPick>(
      context,
      builder: (_) => ProfileOutboundSheet(
        profileId: profileId,
        title: context.appLocalizations.splitStrategy,
        exits: exits,
        selectedOf: (_) => current,
      ),
    );
  }

  Future<void> _handleAddOrUpdate([Rule? rule]) async {
    final res = await showFormSheet<Rule>(
      context: context,
      props: nestedPagedSheetProps,
      builder: (_) => continueSettings(
        context,
        NestedPagedSheet(
          builder: (_) => RuleForm(rule: rule, pickTarget: _pickTarget),
        ),
      ),
    );
    if (res == null) {
      return;
    }
    ref.read(profileRulesProvider(_profileId).notifier).put(res);
  }

  void _handleQuickActions() {
    showNestedSheet<void>(
      context,
      builder: (_) => RulePresetSheet(
        onAdd: ref.read(profileRulesProvider(_profileId).notifier).putAll,
      ),
    );
  }

  void _handleSelected(int ruleId) {
    ref.read(itemsProvider(_key).notifier).update((selectedRules) {
      final newSelectedRules = Set<int>.from(selectedRules)
        ..addOrRemove(ruleId);
      return newSelectedRules;
    });
  }

  void _handleSelectAll() {
    final ids =
        ref
            .read(profileRulesProvider(_profileId))
            .value
            ?.map((item) => item.id)
            .toSet() ??
        {};
    ref.read(itemsProvider(_key).notifier).update((selected) {
      return selected.containsAll(ids) ? {} : ids;
    });
  }

  Future<void> _handleDelete() async {
    final appLocalizations = context.appLocalizations;
    final res = await dialogs.showMessage(
      title: appLocalizations.tip,
      message: TextSpan(
        text: appLocalizations.deleteMultipTip(appLocalizations.rule),
      ),
      destructive: true,
      confirmText: appLocalizations.delete,
    );
    if (res != true) {
      return;
    }
    final selectedRules = ref.read(itemsProvider(_key));
    ref
        .read(profileRulesProvider(_profileId).notifier)
        .delAll(selectedRules.cast<int>());
    ref.read(itemsProvider(_key).notifier).value = {};
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _profileId = ProfileIdProvider.of(context)!.profileId;
  }

  Widget _buildRuleItem(
    List<Rule> rules,
    int index,
    Set<dynamic> selected,
    List<String> meshOutbounds,
    Set<String>? names,
  ) {
    final rule = rules[index];
    return ReorderDragStartListener(
      key: ObjectKey(rule),
      index: index,
      child: ItemPositionProvider(
        position: ItemPosition.get(index, rules.length),
        child: Container(
          margin: context.listInsets.page(),
          child: RuleItem(
            isEditing: selected.isNotEmpty,
            isSelected: selected.contains(rule.id),
            rule: rule,
            meshOutbounds: meshOutbounds,
            invalidMessageOf: (rule) =>
                names == null ||
                    rule.customExit ||
                    outboundDefined(
                      rule.ruleTarget ?? '',
                      defined: names,
                      mesh: meshOutbounds,
                    )
                ? null
                : context.appLocalizations.invalidPolicy(rule.ruleTarget ?? ''),
            onSelected: () {
              _handleSelected(rule.id);
            },
            onEdit: (rule) {
              _handleAddOrUpdate(rule);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    _profileId = ProfileIdProvider.of(context)!.profileId;
    final addedRules = ref.watch(profileRulesProvider(_profileId)).value ?? [];
    final selectedRules = ref.watch(itemsProvider(_key));
    final meshOutbounds = ref.watch(meshOutboundsProvider);
    final outbounds = watchProfileOutbounds(ref, _profileId);
    final names = outbounds == null ? null : outboundNamesOf(outbounds);
    return PopGuard(
      onPop: selectedRules.isEmpty
          ? null
          : (_) {
              ref.read(itemsProvider(_key).notifier).value = {};
              return false;
            },
      child: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: context.listInsets.page(),
              child: locateAny(
                context,
                const ['added', 'routing'],
                ListHeader(
                  title: appLocalizations.addedRules,
                  caption: appLocalizations.addedRulesAfterScript,
                  actions: [
                    if (selectedRules.isNotEmpty) ...[
                      IconButtonData(
                        glyph: AppGlyphs.delete,
                        tooltip: appLocalizations.delete,
                        onPressed: _handleDelete,
                      ),
                      IconButtonData(
                        glyph: AppGlyphs.selectAll,
                        tooltip: appLocalizations.selectAll,
                        onPressed: _handleSelectAll,
                      ),
                    ] else ...[
                      IconButtonData(
                        glyph: AppGlyphs.rulePresets,
                        tooltip: appLocalizations.quickActions,
                        onPressed: _handleQuickActions,
                      ),
                      IconButtonData(
                        glyph: AppGlyphs.addCircle,
                        tooltip: appLocalizations.add,
                        onPressed: _handleAddOrUpdate,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SliverPrismReorderableList(
            itemCount: addedRules.length,
            itemBuilder: (_, index) => _buildRuleItem(
              addedRules,
              index,
              selectedRules,
              meshOutbounds,
              names,
            ),
            proxyDecorator: (child, index, animation) => commonProxyDecorator(
              _buildRuleItem(
                addedRules,
                index,
                selectedRules,
                meshOutbounds,
                names,
              ),
              index,
              animation,
            ),
            itemExtent: ruleItemHeight,
            onReorderItem: ref
                .read(profileRulesProvider(_profileId).notifier)
                .order,
          ),
          if (addedRules.isNotEmpty)
            const SliverToBoxAdapter(child: ListSectionGap()),
          SliverPadding(
            padding: context.listInsets.page(),
            sliver: SliverToBoxAdapter(
              child: locateAny(
                context,
                const ['global', 'disable'],
                generateGroup([_GlobalAddedRulesItem(_profileId)]),
              ),
            ),
          ),
          SliverPadding(
            padding: context.listInsets.page(),
            sliver: SliverToBoxAdapter(
              child: locateSetting(
                context,
                'exitTargets',
                ExitsSection(_profileId),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlobalAddedRulesItem extends ConsumerWidget {
  final int profileId;

  const _GlobalAddedRulesItem(this.profileId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(globalRulesProvider).value ?? const <Rule>[];
    final disabled =
        (ref.watch(profileDisabledRuleIdsProvider(profileId)).value ??
                const <int>[])
            .toSet();
    final enabled = rules.where((rule) => !disabled.contains(rule.id)).length;
    return ListItem.open(
      title: Text(context.appLocalizations.controlGlobalAddedRules),
      trailing: rules.isEmpty
          ? null
          : Row(
              spacing: 2,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$enabled/${rules.length}'),
                const GlyphIcon(AppGlyphs.chevronForward),
              ],
            ),
      widget: _EditGlobalAddedRules(profileId),
    );
  }
}

class _EditGlobalAddedRules extends ConsumerStatefulWidget {
  final int profileId;

  const _EditGlobalAddedRules(this.profileId);

  @override
  ConsumerState<_EditGlobalAddedRules> createState() =>
      _EditGlobalAddedRulesState();
}

class _EditGlobalAddedRulesState extends ConsumerState<_EditGlobalAddedRules> {
  var _query = SearchQuery('');
  final _searchTexts = Expando<String>();

  int get profileId => widget.profileId;

  void _handleChange(bool status, int ruleId) {
    if (status) {
      ref.read(profileDisabledRuleIdsProvider(profileId).notifier).put(ruleId);
    } else {
      ref.read(profileDisabledRuleIdsProvider(profileId).notifier).del(ruleId);
    }
  }

  void _handleSearch(String query) {
    setState(() {
      _query = SearchQuery(query);
    });
  }

  void _handleToAddedRules() {
    showNestedSheet<void>(context, builder: (_) => const RuleManagementView());
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final disabledRuleIdsState = ref.watch(
      profileDisabledRuleIdsProvider(profileId),
    );
    final disabledRuleIds = (disabledRuleIdsState.value ?? const <int>[])
        .toSet();
    final rulesState = ref.watch(globalRulesProvider);
    final rules = (rulesState.value ?? [])
        .whereMatches(_query, (rule) => rule.searchFields, texts: _searchTexts)
        .toList();
    return Scaffold(
      title: appLocalizations.editGlobalRules,
      searchState: AppBarSearchState(onSearch: _handleSearch),
      body: NullStatusSwitcher(
        isLoading: rulesState.isLoading || disabledRuleIdsState.isLoading,
        isEmpty: rules.isEmpty,
        isSearching: _query.isNotEmpty,
        nullStatus: NullStatus(
          label: appLocalizations.nullTip(appLocalizations.rule),
          illustration: NullStatusIllustration.rules,
          action: TonalButton(
            size: TonalButtonSize.bar,
            label: appLocalizations.goToConfigureAddedRules,
            onPressed: _handleToAddedRules,
          ),
        ),
        child: ScrollConfiguration(
          behavior: const ShowBarScrollBehavior(),
          child: Builder(
            builder: (context) => CustomScrollView(
              slivers: [
                SliverSections(
                  bottom: 16,
                  slivers: [
                    if (_query.isEmpty)
                      SliverToBoxAdapter(
                        child: generateSection(
                          items: [
                            ListItem.open(
                              title: Text(
                                appLocalizations.goToConfigureAddedRules,
                              ),
                              widget: const RuleManagementView(),
                            ),
                          ],
                        ),
                      ),
                    const SliverToBoxAdapter(child: ListSectionGap()),
                    SliverFixedExtentList.builder(
                      itemExtent: ruleItemHeight,
                      itemBuilder: (context, index) {
                        final rule = rules[index];
                        final position = ItemPosition.get(index, rules.length);
                        return ItemPositionProvider(
                          position: position,
                          child: RuleStatusItem(
                            status: !disabledRuleIds.contains(rule.id),
                            rule: rule,
                            onChange: (status) {
                              _handleChange(!status, rule.id);
                            },
                          ),
                        );
                      },
                      itemCount: rules.length,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
