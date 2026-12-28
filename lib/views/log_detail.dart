part of 'logs.dart';

String _copyText(Log log) =>
    '${log.dateTime} [${log.logLevel.name}] ${log.payload}';

Future<void> _showLogDetail(BuildContext context, Log log) {
  final appLocalizations = context.appLocalizations;
  return showNestedSheet<void>(
    context,
    builder: (context) => Scaffold(
      title: appLocalizations.details(appLocalizations.log),
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.copy,
          tooltip: appLocalizations.copy,
          onPressed: () => _copyLog(context, log),
        ),
      ],
      body: ListTextScope(
        scale: ListTextScale.compact,
        child: _LogDetailView(log: log),
      ),
    ),
  );
}

Future<void> _copyLog(BuildContext context, Log log) async {
  final copySuccess = context.appLocalizations.copySuccess;
  await Clipboard.setData(ClipboardData(text: _copyText(log)));
  dialogs.showBanner(copySuccess);
}

class _LogDetailView extends StatelessWidget {
  final Log log;

  const _LogDetailView({required this.log});

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final payload = log.parsed;
    final route = payload.route;
    return SectionsView(
      bottom: 20,
      children: [
        generateSection(
          title: appLocalizations.basicInfo,
          items: [
            DetailRow.text(title: appLocalizations.time, value: log.dateTime),
            DetailRow.text(
              title: appLocalizations.logLevel,
              value: log.logLevel.name,
            ),
            if (payload.tag.isNotEmpty)
              DetailRow.text(
                title: appLocalizations.source,
                value: payload.tag,
              ),
          ],
        ),
        if (route != null)
          generateSection(
            title: appLocalizations.connections,
            items: [
              DetailRow.text(
                title: appLocalizations.target,
                value: route.destination,
              ),
              if (route.sourceDetail.isNotEmpty)
                DetailRow.text(
                  title: appLocalizations.app,
                  value: route.sourceDetail,
                ),
              if (route.rule.isNotEmpty)
                DetailRow.text(title: appLocalizations.rule, value: route.rule),
              DetailRow.text(
                title: appLocalizations.outboundExit,
                value: route.proxy,
              ),
              if (route.error.isNotEmpty)
                DetailRow.text(
                  title: appLocalizations.error,
                  value: route.error,
                ),
            ],
          ),
        generateSection(
          title: appLocalizations.content,
          items: [
            DecorationListItem(
              minVerticalPadding: 14,
              title: SelectableText(log.payload),
            ),
          ],
        ),
      ],
    );
  }
}
