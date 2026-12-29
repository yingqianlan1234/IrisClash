import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import 'config/general.dart';
import 'config/iris_config_canvas.dart';
import 'connection/diagnostic_dns.dart';
import 'dashboard/widgets/memory_info.dart';
import 'dashboard/widgets/service_status_sheet.dart';
import 'logs.dart';
import 'settings_location.dart';

enum DiagnosticTab { logs, dns, status }

enum DiagnosticPanel {
  service,
  memory;

  Future<void> open(BuildContext context) => switch (this) {
    DiagnosticPanel.service => showServiceStatusSheet(context),
    DiagnosticPanel.memory => showNestedSheet<void>(
      context,
      builder: (_) => MemoryDetailSheet(coreInProcess: system.isAndroid),
    ),
  };
}

class DiagnosticsView extends StatefulWidget {
  const DiagnosticsView({
    super.key,
    this.initialTab = DiagnosticTab.logs,
    this.panel,
  }) : assert(panel == null || initialTab == DiagnosticTab.status);

  final DiagnosticTab initialTab;
  final DiagnosticPanel? panel;

  @override
  State<DiagnosticsView> createState() => _DiagnosticsViewState();
}

class _DiagnosticsViewState extends State<DiagnosticsView>
    with RouteSettledMixin<DiagnosticsView> {
  late DiagnosticTab _tab = widget.initialTab;
  Widget? _logs;
  late DiagnosticPanel? _pending = widget.panel;

  @override
  void didSettleRoute() {
    final panel = _pending;
    _pending = null;
    if (_tab == DiagnosticTab.status) panel?.open(context);
  }

  void _select(DiagnosticTab tab) {
    if (_tab == tab) return;
    _pending = null;
    FocusScope.of(context).unfocus();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final header = _Header(tab: _tab, select: _select);
    final live = _tab == DiagnosticTab.logs;
    if (live) _logs ??= LogsView(header: header);
    return IrisPageArrival(
      destination: _tab,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_logs case final logs?)
            Offstage(
              offstage: !live,
              child: ExcludeFocus(
                excluding: !live,
                child: TickerMode(enabled: live, child: logs),
              ),
            ),
          if (_tab == DiagnosticTab.dns) DiagnosticDnsView(header: header),
          if (_tab == DiagnosticTab.status)
            Scaffold(
              title: l.diagnosticsTitle,
              header: header,
              body: IrisConfigCanvas(
                children: [
                  generateGroup([
                    locateSetting(
                      context,
                      'service',
                      ListItem(
                        leading: const NeonIcon(AppGlyphs.signal),
                        title: Text(l.serviceStatus),
                        onTap: () => DiagnosticPanel.service.open(context),
                      ),
                    ),
                    locateSetting(
                      context,
                      'memory',
                      ListItem(
                        leading: const GlyphIcon(AppGlyphs.memory),
                        title: Text(l.memoryInfo),
                        onTap: () => DiagnosticPanel.memory.open(context),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.tab, required this.select});

  final DiagnosticTab tab;
  final ValueChanged<DiagnosticTab> select;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          locateSetting(context, 'openLogs', logCaptureSwitch()),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: locateAny(
              context,
              const ['diagnostics', 'logs', 'dns', 'status'],
              SegmentedControl<DiagnosticTab>(
                segments: [
                  (DiagnosticTab.logs, l.liveLogs),
                  (DiagnosticTab.dns, l.dnsQueries),
                  (DiagnosticTab.status, l.statusMemory),
                ],
                value: tab,
                onChanged: select,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
