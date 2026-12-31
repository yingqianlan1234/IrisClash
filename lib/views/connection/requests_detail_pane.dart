import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/iris_optics.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

const _detailMinWidth = 420.0;

const _detailMargin = EdgeInsetsDirectional.fromSTEB(0, 0, 20, 12);

/// The bar spans both panes; the list keeps its header to itself, and the
/// pane beside it starts level with the header.
class RequestsSplitLayout extends StatelessWidget {
  static const minWidth = 900.0;

  final Widget header;
  final Widget list;
  final Widget detail;

  const RequestsSplitLayout({
    super.key,
    required this.header,
    required this.list,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final barInset = MediaQuery.paddingOf(context).top;
    return WidthBuilder(
      builder: (_, width) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: (width * .58)
                .clamp(440.0, 760.0)
                .clamp(
                  0.0,
                  (width - RequestsDetailPane.minWidth - 16).clamp(0.0, width),
                ),
            child: Padding(
              padding: EdgeInsets.only(top: barInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: FloatingBarScope(
                        inset: 0,
                        child: TopInsetScope(inset: 0, child: list),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(child: detail),
        ],
      ),
    );
  }
}

/// The selection of [segment] shown in a narrow-desktop side sheet.
class RequestsDetailSheet extends StatelessWidget {
  final RequestsSegment segment;
  final TrackerMenuActions menuActions;
  final ValueListenable<int?> selected;
  final ConnectionRows rows;
  final DnsQuery? dnsQuery;
  final int? httpId;
  final String detailTitle;

  const RequestsDetailSheet({
    super.key,
    required this.segment,
    required this.menuActions,
    required this.selected,
    required this.rows,
    required this.dnsQuery,
    required this.httpId,
    required this.detailTitle,
  });

  @override
  Widget build(BuildContext context) => switch (segment) {
    RequestsSegment.connections => TrackerMenuScope(
      actions: menuActions,
      child: TrackerClock(
        child: TrackerInfoDetailSheet(
          selected: selected,
          rows: rows,
          title: detailTitle,
        ),
      ),
    ),
    RequestsSegment.dns => DnsQueryDetailSheet(dnsQuery: dnsQuery!),
    RequestsSegment.http => MitmExchangeView(
      id: httpId!,
      showsConnection: true,
    ),
  };
}

class RequestsDetailPane extends StatelessWidget {
  static final minWidth =
      _detailMinWidth + _detailMargin.start + _detailMargin.end;

  final RequestsSegment segment;
  final ValueListenable<int?> selected;
  final ConnectionRows rows;
  final ValueListenable<DnsQuery?> dnsSelected;
  final ValueListenable<int?> httpSelected;
  final String detailTitle;
  final double top;
  final Widget overview;
  final ValueChanged<TrackerInfo> onOpenConnection;

  const RequestsDetailPane({
    super.key,
    required this.segment,
    required this.selected,
    required this.rows,
    required this.dnsSelected,
    required this.httpSelected,
    required this.detailTitle,
    required this.top,
    required this.overview,
    required this.onOpenConnection,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([selected, dnsSelected, httpSelected]),
      builder: (context, _) {
        final dnsQuery = dnsSelected.value;
        final httpId = httpSelected.value;
        final detail = switch (segment) {
          RequestsSegment.connections when selected.value != null =>
            TrackerSelectedDetail(
              selected: selected,
              rows: rows,
              title: detailTitle,
            ),
          RequestsSegment.http when httpId != null => MitmExchangeView(
            key: ValueKey(httpId),
            id: httpId,
            inPane: true,
            showsConnection: true,
            onOpenConnection: onOpenConnection,
          ),
          RequestsSegment.dns when dnsQuery != null => DnsQueryDetailView(
            key: ObjectKey(dnsQuery),
            dnsQuery: dnsQuery,
            onOpenConnection: onOpenConnection,
          ),
          _ => null,
        };
        return RequestDetailFrame(
          top: top,
          child: IrisSwitcher(
            duration: IrisMotion.fast,
            reverseDuration: IrisMotion.fast,
            fill: true,
            child: KeyedSubtree(
              key: ValueKey((segment, selected.value, httpId, dnsQuery)),
              child: detail == null ? overview : _DetailCard(detail),
            ),
          ),
        );
      },
    );
  }
}

class RequestDetailFrame extends StatelessWidget {
  RequestDetailFrame.card({super.key, required Widget detail})
    : top = 0,
      child = _DetailCard(detail);

  const RequestDetailFrame({super.key, this.top = 0, required this.child});

  final double top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + top,
        bottom: context.bottomInset,
      ),
      child: Padding(padding: _detailMargin, child: child),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final Widget detail;

  const _DetailCard(this.detail);

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return IrisLens(
      enabled: IrisPageGlass.of(context),
      shape: IrisRadius.sheetShape(),
      child: DecoratedBox(
        decoration: IrisPageGlass.of(context)
            ? IrisPageGlass.panel(context, IrisRadius.sheetShape())
            : ShapeDecoration(
                color: scheme.irisSurface,
                shape: IrisRadius.sheetShape(
                  side: BorderSide(color: scheme.irisLineSurface, width: 1),
                ),
                shadows: IrisShadows.surface(scheme.brightness),
              ),
        child: ClipRSuperellipse(
          borderRadius: IrisRadius.sheetRadius,
          child: SurfaceScope(
            level: SurfaceLevel.card,
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: BottomInsetScope(
                inset: 0,
                child: TopInsetScope(
                  inset: LargeCardInsets.wide.top,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          LargeCardInsets.wide.left - context.listInsets.margin,
                    ),
                    child: detail,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
