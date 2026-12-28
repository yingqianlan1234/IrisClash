import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/iris_motion.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

class SettingsRequest {
  SettingsRequest(
    this.anchor,
    this.label,
    this.current, {
    this.expand = const [],
    this.field = '',
    this.seek = true,
    this.object = false,
  });

  final String anchor;
  final String label;
  final String field;
  final bool seek;
  final bool object;
  final bool Function() current;
  final List<String> expand;
  bool claimed = false;

  bool active(BuildContext context) =>
      context.mounted &&
      current() &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  Widget wrap(Widget child) => SettingsLocation(request: this, child: child);

  SettingsRequest next({String? anchor}) => SettingsRequest(
    anchor ?? this.anchor,
    label,
    current,
    expand: expand,
    field: field,
    seek: seek,
    object: object,
  );
}

class SettingsLocation extends InheritedWidget {
  const SettingsLocation({
    super.key,
    required this.request,
    required super.child,
  });

  final SettingsRequest request;

  static SettingsRequest? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsLocation>()?.request;

  static SettingsRequest? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsLocation>()?.request;

  @override
  bool updateShouldNotify(SettingsLocation oldWidget) =>
      request != oldWidget.request;
}

Widget locateSetting(BuildContext context, String anchor, Widget child) {
  final request = SettingsLocation.of(context);
  if (request == null || request.anchor != anchor) {
    return child;
  }
  return _Highlight(
    key: child.key is GlobalKey ? null : child.key,
    request: request,
    child: child,
  );
}

class _Highlight extends StatefulWidget {
  const _Highlight({super.key, required this.request, required this.child});

  final SettingsRequest request;
  final Widget child;

  @override
  State<_Highlight> createState() => _HighlightState();
}

class _HighlightState extends State<_Highlight>
    with RouteSettledMixin<_Highlight> {
  final _focus = FocusNode(skipTraversal: true);
  Timer? _timer;
  bool _shown = false;

  @override
  void didSettleRoute() {
    final request = widget.request;
    if (request.claimed || !request.active(context)) {
      return;
    }
    request.claimed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !request.active(context)) {
        return;
      }
      unawaited(_reveal(request));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _reveal(SettingsRequest request) async {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (Scrollable.maybeOf(context) != null) {
      await Scrollable.ensureVisible(
        context,
        alignment: 0.45,
        duration: disableAnimations
            ? Duration.zero
            : context.motionDuration(IrisMotion.feedback),
      );
    }
    if (!mounted || !request.active(context)) {
      return;
    }
    _focus.requestFocus();
    setState(() => _shown = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _shown = false);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      child: Semantics(
        container: true,
        liveRegion: _shown,
        label: _shown ? widget.request.label : null,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: AppShape.md,
            color: _shown
                ? context.colorScheme.primary.withValues(alpha: 0.16)
                : const Color(0x00000000),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class SettingsSeek extends StatefulWidget {
  const SettingsSeek({super.key, required this.child, this.fromEnd = false});

  final Widget child;
  final bool fromEnd;

  @override
  State<SettingsSeek> createState() => _SettingsSeekState();
}

class _SettingsSeekState extends State<SettingsSeek>
    with
        AutomaticKeepAliveClientMixin<SettingsSeek>,
        RouteSettledMixin<SettingsSeek> {
  @override
  bool get wantKeepAlive => true;

  @override
  void didSettleRoute() {
    final request = SettingsLocation.read(context);
    if (request != null && request.seek && request.active(context)) {
      unawaited(_seek(request));
    }
  }

  Future<void> _seek(SettingsRequest request) async {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) {
      return;
    }
    for (var step = 0; step < 32; step++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          !request.active(context) ||
          request.claimed ||
          !position.hasPixels ||
          position.isScrollingNotifier.value) {
        return;
      }
      final next = widget.fromEnd
          ? position.maxScrollExtent
          : (position.pixels + position.viewportDimension * 0.85)
                .clamp(0.0, position.maxScrollExtent)
                .toDouble();
      if (next <= position.pixels) {
        return;
      }
      position.jumpTo(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

List<Widget> locatedRows(
  BuildContext context,
  List<String> ids,
  List<Widget> rows,
) {
  final anchor = SettingsLocation.of(context)?.anchor;
  if (anchor == null) {
    return rows;
  }
  final index = ids.indexOf(anchor);
  if (index < 0 || index >= rows.length) {
    return rows;
  }
  return [...rows]..[index] = locateSetting(context, anchor, rows[index]);
}

Widget locateAny(BuildContext context, Iterable<String> anchors, Widget child) {
  final request = SettingsLocation.of(context);
  return request != null && anchors.contains(request.anchor)
      ? locateSetting(context, request.anchor, child)
      : child;
}

Widget continueSettings(BuildContext context, Widget child) =>
    SettingsLocation.read(context)?.next().wrap(child) ?? child;

Widget? settingsSelection(BuildContext context) {
  final request = SettingsLocation.of(context);
  if (request == null || !request.object) {
    return null;
  }
  return locateSetting(
    context,
    request.anchor,
    ListFooter(
      text: '${context.appLocalizations.searchSelect} · ${request.label}',
    ),
  );
}
