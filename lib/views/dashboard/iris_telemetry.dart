import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../usage/usage.dart';
import 'globe_calibration.dart';
import 'iris_glass.dart';
import 'style.dart';

class IrisSpeed extends ConsumerStatefulWidget {
  const IrisSpeed({super.key});
  @override
  ConsumerState<IrisSpeed> createState() => _IrisSpeedState();
}

class _IrisSpeedState extends ConsumerState<IrisSpeed> {
  Traffic sample = const Traffic();
  Timer? throttle;
  @override
  void initState() {
    super.initState();
    sample = ref.read(trafficsProvider).list.safeLast(const Traffic());
  }

  @override
  void dispose() {
    throttle?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = GlobeScope.of(context)?.layout.anchors;
    final interval = int.tryParse(options?['interval'] ?? '') ?? 1;
    final unit = options?['unit'] == 'KB/s' ? 'KB/s' : 'MB/s';
    final running = ref.watch(isStartProvider);
    if (!running) {
      sample = const Traffic();
      throttle?.cancel();
    }
    ref.listen(trafficsProvider, (_, next) {
      if (!running || throttle?.isActive == true) return;
      if (interval <= 1) {
        setState(() => sample = next.list.safeLast(const Traffic()));
        return;
      }
      throttle = Timer(Duration(seconds: interval), () {
        setState(
          () => sample = ref
              .read(trafficsProvider)
              .list
              .safeLast(const Traffic()),
        );
      });
    });
    final s = context.appLocalizations;
    return Row(
      children: [
        for (final down in [true, false]) ...[
          if (!down) const TelemetryDivider(),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width >= 840 ? 34 : 24,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      down ? '↓   ${s.download}' : '↑   ${s.upload}',
                      style: glassText(context, 15),
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                ((down ? sample.down : sample.up) /
                                        (unit == 'MB/s' ? 1048576 : 1024))
                                    .toStringAsFixed(2),
                          ),
                          TextSpan(text: '  $unit', style: glassText(context)),
                        ],
                      ),
                      style: glassText(context, 21, true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class TelemetryDivider extends StatelessWidget {
  const TelemetryDivider({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 56,
    color: context.colorScheme.irisInk1.withValues(alpha: .14),
  );
}

class IrisQuota extends ConsumerWidget {
  const IrisQuota({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quota = ref.watch(
      currentProfileProvider.select((p) => p?.subscriptionInfo),
    );
    final used = (quota?.upload ?? 0) + (quota?.download ?? 0);
    final total = quota?.total ?? 0;
    final s = context.appLocalizations;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.sizeOf(context).width >= 840 ? 34 : 24,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  s.irisQuota,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: glassText(context, 15),
                ),
              ),
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    total > 0
                        ? '${dashboardTraffic(used)} / ${dashboardTraffic(total)}'
                        : s.noData,
                    style: glassText(context, 15, true),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            height: 4,
            color: context.colorScheme.irisInk1.withValues(alpha: .15),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: total > 0 ? (used / total).clamp(0, 1) : 0,
              child: ColoredBox(
                color: context.colorScheme.irisInk1,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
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
  conns,
  traffic;

  String format(num value) => switch (this) {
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
  });

  final String label;

  final num value;
  final _Reading kind;
  final Widget foot;
  final VoidCallback? onTap;

  Widget _buildHeader(BuildContext context, double scale) {
    final scheme = context.colorScheme;
    return SizedBox(
      height: 18 * scale,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.custom(
                context,
                size: 12,
                leading: 16,
                weight: FontWeight.w500,
              ).copyWith(color: scheme.irisInk2),
            ),
          ),
          Text(
            (kind == _Reading.conns ? '↗' : '⇅'),
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: scheme.irisInk3),
          ),
        ],
      ),
    );
  }

  Widget _buildReading(BuildContext context) {
    final scheme = context.colorScheme;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        label: kind.format(value),
        excludeSemantics: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.toDouble()),
          duration: context.motionDuration(
            Duration(milliseconds: kind == _Reading.conns ? 220 : 420),
          ),
          curve: IrisMotion.trace,
          builder: (context, current, _) {
            final text = kind.format(current);
            final split = text.indexOf(' ');
            return Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: split < 0 ? text : text.substring(0, split)),
                  if (split >= 0) ...[
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: SizedBox(width: 4),
                    ),
                    TextSpan(
                      text: text.substring(split + 1),
                      style: AppTextStyle.custom(
                        context,
                        size: 12,
                        leading: 16,
                        weight: FontWeight.w500,
                      ).toTabular.copyWith(color: scheme.irisInk3),
                    ),
                  ],
                ],
              ),
              style: AppTextStyle.custom(
                context,
                size: 22,
                leading: 26,
                weight: FontWeight.w600,
              ).toTabular.copyWith(letterSpacing: -.44, color: scheme.irisInk1),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 90;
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
                _buildHeader(context, scale),
                SizedBox(height: 6 * scale),
              ],
              SizedBox(
                height: compact ? math.max(0.0, box.maxHeight - 6) : 28 * scale,
                child: _buildReading(context),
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
