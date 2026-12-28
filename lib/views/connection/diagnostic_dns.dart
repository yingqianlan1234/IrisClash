import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'requests_detail_pane.dart';
import 'requests_dns.dart';

class DiagnosticDnsView extends ConsumerStatefulWidget {
  const DiagnosticDnsView({super.key, required this.header});

  final Widget header;

  @override
  ConsumerState<DiagnosticDnsView> createState() => _DiagnosticDnsViewState();
}

class _DiagnosticDnsViewState extends ConsumerState<DiagnosticDnsView>
    with RouteMotionHoldMixin<DiagnosticDnsView> {
  late final ScrollController _scroll;
  late final DnsSegmentController _dns;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    _scroll = sheetScrollController(context);
    _dns = DnsSegmentController(
      ref: ref,
      entry: null,
      isMounted: () => mounted,
      isShowing: () => _active,
      updateWhenRouteSettled: (update) => updateWhenRouteSettled(update),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = isPageActiveOf(context);
    if (active && !_active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _active) updateWhenRouteSettled(_dns.catchUpIfBehind);
      });
    }
    _active = active;
  }

  @override
  void dispose() {
    _dns.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return Scaffold(
      title: l.diagnosticsTitle,
      searchState: AppBarSearchState(onSearch: _dns.search),
      menuItems: [
        PopupMenuItem(
          label: l.clearDnsCache,
          onPressed: () => _dns.clearCache(l),
        ),
      ],
      header: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          widget.header,
          ConditionFilterRow(controller: _dns.filters),
        ],
      ),
      body: TrackerClock(
        child: WidthBuilder(
          builder: (context, width) {
            final split =
                !ViewScope.isMobileOf(context) &&
                width >= RequestsSplitLayout.minWidth;
            final list = DnsQueryList(
              feed: _dns.feed,
              filters: _dns.filters,
              scrollController: _scroll,
              selected: _dns.selected,
              onSelect: (query) {
                if (split) {
                  _dns.select(query, split: true);
                } else {
                  showDnsQueryDetail(context, query);
                }
              },
              onFollow: _dns.follow,
            );
            if (!split) return list;
            return ValueListenableBuilder<DnsQuery?>(
              valueListenable: _dns.selected,
              builder: (context, query, _) => query == null
                  ? list
                  : RequestsSplitLayout(
                      header: const SizedBox.shrink(),
                      list: list,
                      detail: RequestDetailFrame.card(
                        detail: DnsQueryDetailView(
                          key: ObjectKey(query),
                          dnsQuery: query,
                        ),
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}
