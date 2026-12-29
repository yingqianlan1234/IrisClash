import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../usage/usage.dart';
import 'style.dart';
import 'globe_calibration.dart';

class IrisSpeed extends ConsumerWidget {
  const IrisSpeed({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final samples = ref.watch(trafficsProvider).list;
    final latest = samples.safeLast(const Traffic());
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    final width = MediaQuery.sizeOf(context).width;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: width >= 840
          ? 12
          : width > 600
          ? 10
          : 8,
      children: [
        for (final down in [true, false]) ...[
          Expanded(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: scheme.irisSurface,
                shape: IrisRadius.sheetShape(
                  side: BorderSide(color: scheme.irisLineSurface),
                ),
                shadows: IrisShadows.surface(scheme.brightness),
              ),
              child: _TelemetryCell(
                label: down ? strings.download : strings.upload,
                value: down ? latest.down : latest.up,
                kind: _Reading.speed,
                direction: down ? '↓ ' : '↑ ',
                foot: IrisHalftoneWave(
                  values: [
                    for (final sample in samples.skip(
                      math.max(0, samples.length - 12),
                    ))
                      (down ? sample.down : sample.up).toDouble(),
                  ],
                  stroke: down ? scheme.irisInk1 : scheme.irisInk3,
                  dotInk: (down ? scheme.irisInk1 : scheme.irisInk3).withValues(
                    alpha: 0.08,
                  ),
                  dashed: !down,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class IrisConnections extends ConsumerWidget {
  const IrisConnections({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(requestsProvider.select((log) => log.activeCount));
    return _TelemetryCell(
      label: context.appLocalizations.connections,
      value: count,
      kind: _Reading.conns,
      foot: Text(
        context.appLocalizations.captureLive,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.caption1
            .of(context)
            .copyWith(color: context.colorScheme.irisInk3),
      ),
      onTap: () => ref
          .read(currentPageLabelProvider.notifier)
          .toPage(PageLabel.requests),
    );
  }
}

class IrisTraffic extends ConsumerWidget {
  const IrisTraffic({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(totalTrafficProvider);
    final bytes = total.up + total.down;
    return _TelemetryCell(
      label: context.appLocalizations.totalTraffic,
      value: bytes,
      kind: _Reading.traffic,
      onTap: () => showUsageSheet(context),
      foot: Center(
        child: _GrowingTrack(
          ratio: bytes == 0 ? 0 : total.down / bytes,
          active: context.colorScheme.irisAccent,
        ),
      ),
    );
  }
}

enum _Reading {
  speed,
  conns,
  traffic;

  String format(num value) => switch (this) {
    speed => '${dashboardTraffic(value)}/s',
    conns => value.round().toString(),
    traffic => dashboardTraffic(value),
  };
}

class _TelemetryCell extends StatelessWidget {
  const _TelemetryCell({
    required this.label,
    required this.kind,
    required this.value,
    required this.foot,
    this.onTap,
    this.direction,
  });

  final String label;
  final String? direction;
  final num value;
  final _Reading kind;
  final Widget foot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final calibration =
        kind == _Reading.speed && GlobeScope.of(context)?.change != null;
    final content = LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 90;
        final scheme = context.colorScheme;
        final scale = math.max(
          1.0,
          MediaQuery.textScalerOf(context).scale(16) / 16,
        );
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact
                ? 3
                : box.maxHeight >= 108
                ? 16
                : 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!compact) ...[
                SizedBox(
                  height: 18 * scale,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.caption1
                              .of(context)
                              .copyWith(
                                height: 16 / 12,
                                fontWeight: FontWeight.w500,
                                color: scheme.irisInk2,
                              ),
                        ),
                      ),
                      Text(
                        direction?.trim() ??
                            (kind == _Reading.conns ? '↗' : '⇅'),
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: scheme.irisInk3),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 6 * scale),
              ],
              SizedBox(
                height: compact ? math.max(0.0, box.maxHeight - 6) : 28 * scale,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    label: calibration
                        ? '$label ${kind.format(value)}'
                        : kind.format(value),
                    excludeSemantics: true,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: value.toDouble()),
                      duration: context.motionDuration(
                        Duration(
                          milliseconds: kind == _Reading.conns ? 220 : 420,
                        ),
                      ),
                      curve: IrisMotion.trace,
                      builder: (context, current, _) {
                        final text = kind.format(current);
                        final split = text.indexOf(' ');
                        return Text.rich(
                          TextSpan(
                            children: [
                              if (calibration)
                                TextSpan(
                                  text: direction,
                                  style: AppTextStyle.callout.of(context),
                                ),
                              TextSpan(
                                text: split < 0
                                    ? text
                                    : text.substring(0, split),
                              ),
                              if (split >= 0) ...[
                                const WidgetSpan(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: SizedBox(width: 4),
                                ),
                                TextSpan(
                                  text: text.substring(split + 1),
                                  style: AppTextStyle.caption1
                                      .of(context)
                                      .toTabular
                                      .copyWith(
                                        color: scheme.irisInk3,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                              ],
                            ],
                          ),
                          style:
                              AppTextStyle.custom(
                                context,
                                size: 22,
                                leading: 26,
                                weight: FontWeight.w600,
                              ).toTabular.copyWith(
                                letterSpacing: -.44,
                                color: scheme.irisInk1,
                              ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              if (!compact) ...[
                SizedBox(height: 8 * scale),
                SizedBox(
                  height: 20 * scale,
                  width: double.infinity,
                  child: kind == _Reading.conns
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(fit: BoxFit.scaleDown, child: foot),
                        )
                      : foot,
                ),
              ],
            ],
          ),
        );
      },
    );
    return onTap == null ? content : PressRegion(onTap: onTap, child: content);
  }
}

class IrisHalftoneWave extends StatelessWidget {
  const IrisHalftoneWave({
    super.key,
    required this.values,
    required this.stroke,
    required this.dotInk,
    required this.dashed,
  });

  final List<double> values;
  final Color stroke;
  final Color dotInk;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final calibration = GlobeScope.of(context)?.change != null;
    return RepaintBoundary(
      child: TweenAnimationBuilder<List<double>>(
        tween: _Samples(values),
        duration: context.motionDuration(IrisMotion.expand),
        curve: IrisMotion.reveal,
        builder: (context, samples, _) => CustomPaint(
          painter: _HalftoneWavePainter(
            values: samples,
            calibration: calibration,
            stroke: stroke,
            dotInk: dotInk,
            dashed: dashed,
          ),
        ),
      ),
    );
  }
}

class _Samples extends Tween<List<double>> {
  _Samples(List<double> samples) : super(end: samples);
  @override
  List<double> lerp(double t) {
    final from = begin!;
    final to = end!;
    return List.generate(to.length, (i) {
      final old = i < from.length ? from[i] : 0.0;
      return old + (to[i] - old) * t;
    }, growable: false);
  }
}

class _HalftoneWavePainter extends CustomPainter {
  const _HalftoneWavePainter({
    required this.values,
    required this.calibration,
    required this.stroke,
    required this.dotInk,
    required this.dashed,
  });

  final List<double> values;
  final Color stroke;
  final Color dotInk;
  final bool dashed, calibration;

  static const _minScale = 8 * 1024.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final baselineY = size.height - 1.5;
    final series = values.length < 2 ? [0.0, 0.0] : values;
    var peak = _minScale;
    for (final v in series) {
      if (v > peak) peak = v;
    }
    final stepX = size.width / (series.length - 1);
    final points = <Offset>[
      for (var i = 0; i < series.length; i++)
        Offset(
          i * stepX,
          baselineY - (series[i] / peak).clamp(0.0, 1.0) * (size.height - 4),
        ),
    ];

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final cur = points[i];
      final midX = (prev.dx + cur.dx) / 2;
      path.cubicTo(midX, prev.dy, midX, cur.dy, cur.dx, cur.dy);
    }

    if (!dashed) {
      final wash = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          calibration ? stroke.withValues(alpha: 0.20) : dotInk,
          stroke.withValues(alpha: 0),
        ],
      );
      canvas.drawPath(
        wash,
        Paint()..shader = gradient.createShader(Offset.zero & size),
      );
    }
    final linePaint = Paint()
      ..color = stroke
      ..strokeWidth = dashed ? 1.25 : 1.75
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (!dashed) {
      canvas.drawPath(path, linePaint);
      return;
    }
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 4.0;
      const gap = 3.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), linePaint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_HalftoneWavePainter oldDelegate) =>
      oldDelegate.calibration != calibration ||
      oldDelegate.stroke != stroke ||
      oldDelegate.dotInk != dotInk ||
      oldDelegate.dashed != dashed ||
      oldDelegate.values.length != values.length ||
      (values.isNotEmpty &&
          oldDelegate.values.isNotEmpty &&
          oldDelegate.values.last != values.last);
}

class IrisQuotaRuler extends StatelessWidget {
  const IrisQuotaRuler({
    super.key,
    required this.ratio,
    required this.usedLabel,
    required this.totalLabel,
  });

  final double ratio;
  final String usedLabel;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final clamped = ratio.clamp(0.0, 1.0);
    final warn = clamped >= 0.9;
    return LayoutBuilder(
      builder: (context, box) => Row(
        spacing: 8,
        children: [
          Expanded(
            child: _GrowingTrack(
              ratio: clamped,
              active: warn ? scheme.irisDanger : scheme.irisAccent,
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * .72),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$usedLabel / $totalLabel',
                style: AppTextStyle.caption1
                    .of(context, emphasized: warn)
                    .toTabular
                    .copyWith(
                      color: warn ? scheme.irisDanger : scheme.irisInk3,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GrowingTrack extends StatelessWidget {
  const _GrowingTrack({required this.ratio, required this.active});
  final double ratio;
  final Color active;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 10,
    width: double.infinity,
    child: RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: ratio),
        duration: context.motionDuration(IrisMotion.scan),
        curve: IrisMotion.trace,
        builder: (context, value, _) => CustomPaint(
          painter: _QuotaTrackPainter(
            ratio: value,
            active: active,
            track: context.colorScheme.irisWell,
          ),
        ),
      ),
    ),
  );
}

class _QuotaTrackPainter extends CustomPainter {
  const _QuotaTrackPainter({
    required this.ratio,
    required this.active,
    required this.track,
  });

  final double ratio;
  final Color active;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const barHeight = 4.0;
    final top = (size.height - barHeight) / 2;
    const radius = Radius.circular(barHeight / 2);
    final trackRect = Rect.fromLTWH(0, top, size.width, barHeight);
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(trackRect, radius),
      Paint()..color = track,
    );
    final fillWidth = (size.width * ratio.clamp(0.0, 1.0)).clamp(
      0.0,
      size.width,
    );
    if (fillWidth > 0) {
      final fillRect = Rect.fromLTWH(0, top, fillWidth, barHeight);
      canvas.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(fillRect, radius),
        Paint()..color = active,
      );
    }
  }

  @override
  bool shouldRepaint(_QuotaTrackPainter oldDelegate) =>
      oldDelegate.ratio != ratio ||
      oldDelegate.active != active ||
      oldDelegate.track != track;
}
