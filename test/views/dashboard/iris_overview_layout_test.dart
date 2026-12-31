import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/manager/app_manager.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/iris_overview.dart';
import 'package:fl_clash/views/dashboard/iris_overview_bands.dart';
import 'package:fl_clash/views/dashboard/iris_telemetry.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

class _SilentIpProbe extends OutboundIpProbe {
  @override
  RoutedProbeState<String, IpInfo> build() => const RoutedProbeState({
    '🇸🇬 新加坡 aws 1Gbps': ProbeEntry<IpInfo>(
      phase: ProbePhase.fresh,
      value: IpInfo(ip: '203.0.113.10', countryCode: 'SG'),
    ),
  });

  @override
  void watch(String target) {}

  @override
  void unwatch(String target) {}
}

void main() {
  testWidgets('quota uses the space up to the sync action', (tester) async {
    final profile = Profile.normal(url: 'https://example.com/sub').copyWith(
      label: 'Long subscription name for a narrow screen',
      lastUpdateDate: DateTime.now(),
      subscriptionInfo: const SubscriptionInfo(download: 4096, total: 8192),
    );
    final container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
        currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    for (final width in [296.0, 390.0]) {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(
            child: Center(
              child: SizedBox(
                width: width,
                height: 56,
                child: const IrisSubscriptionBand(groups: []),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ruler = tester.getRect(find.byType(IrisQuotaRuler));
      final band = tester.getRect(find.byType(IrisSubscriptionBand));
      final sync = tester.getRect(find.text(currentAppLocalizations.sync));
      expect(ruler.left, band.left + 12);
      expect(ruler.width, greaterThan(width / 2));
      expect(ruler.right, lessThan(sync.left));
      expect(tester.takeException(), isNull);
    }
  });

  const normalGroups = [
    Group(
      name: '🖥️ 日常使用',
      type: GroupType.Fallback,
      hidden: false,
      now: '🇸🇬 新加坡 aws 1Gbps',
      all: [
        Proxy(name: '🇸🇬 新加坡 aws 1Gbps', type: 'AnyTLS'),
        Proxy(name: '🇭🇰 香港 伪装住宅', type: 'Vless'),
      ],
    ),
    Group(
      name: '备用连接',
      type: GroupType.Smart,
      hidden: false,
      now: '🇵🇭 菲律宾 机房',
      all: [Proxy(name: '🇵🇭 菲律宾 机房', type: 'Vless')],
    ),
    Group(
      name: '🔗 静态住宅IP 前置',
      type: GroupType.Selector,
      hidden: false,
      now: '🇭🇰 香港 伪装住宅',
      all: [Proxy(name: '🇭🇰 香港 伪装住宅', type: 'Vless')],
    ),
    Group(
      name: '🏡 静态住宅IP',
      type: GroupType.Selector,
      hidden: false,
      now: '🇸🇬 原生住宅',
      all: [Proxy(name: '🇸🇬 原生住宅', type: 'Vless')],
    ),
    Group(
      name: '📨 Telegram',
      type: GroupType.Selector,
      hidden: false,
      now: '🇯🇵 东京 aws 1Gbps',
      all: [Proxy(name: '🇯🇵 东京 aws 1Gbps', type: 'AnyTLS')],
    ),
  ];

  final fewGroups = normalGroups.take(2).toList();

  for (final size in const [Size(1280, 900), Size(1440, 900)]) {
    for (final (caseLabel, groups) in [
      ('few groups', fewGroups),
      ('normal groups', normalGroups),
    ]) {
      testWidgets(
        'full shell keeps last content visible without overflow and paired telemetry '
        '($caseLabel at ${size.width.toInt()}x${size.height.toInt()})',
        (tester) async {
          tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester
                .binding
                .platformDispatcher
                .clearAccessibilityFeaturesTestValue,
          );
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final profile = Profile.normal(url: 'https://example.com/sub.yaml')
              .copyWith(
                label: '汇流',
                lastUpdateDate: DateTime.now().subtract(
                  const Duration(hours: 2),
                ),
                selectedMap: const {
                  '🖥️ 日常使用': '🇸🇬 新加坡 aws 1Gbps',
                  '备用连接': '🇵🇭 菲律宾 机房',
                  '📨 Telegram': '🇯🇵 东京 aws 1Gbps',
                },
              );

          final container = ProviderContainer(
            overrides: [
              viewSizeProvider.overrideWithBuild((_, _) => size),
              coreStatusProvider.overrideWithBuild(
                (_, _) => CoreStatus.connected,
              ),
              runTimeProvider.overrideWithBuild((_, _) => 35000),
              patchClashConfigProvider.overrideWithBuild(
                (_, _) => const PatchClashConfig(mode: Mode.rule),
              ),
              profilesProvider.overrideWith(() => TestProfiles([profile])),
              currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
              profileMatchTargetProvider(
                profile.id,
              ).overrideWith((_) async => null),
              groupsProvider.overrideWithValue(groups),
              outboundIpProbeProvider.overrideWith(_SilentIpProbe.new),
              navigationItemsStateProvider.overrideWithValue(
                NavigationItemsState(
                  value: [
                    NavigationItem(
                      glyph: AppGlyphs.dashboard,
                      label: PageLabel.dashboard,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                    NavigationItem(
                      glyph: AppGlyphs.proxies,
                      label: PageLabel.proxies,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                    NavigationItem(
                      glyph: AppGlyphs.connections,
                      label: PageLabel.requests,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                    NavigationItem(
                      glyph: AppGlyphs.settings,
                      label: PageLabel.tools,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          );
          addTearDown(container.dispose);
          globalState.container = container;

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: TestApp(
                theme: ThemeData(
                  colorScheme: irisScheme(
                    seededColorScheme(
                      seedColor: const Color(0xFF03A9F4),
                      brightness: Brightness.light,
                    ),
                  ),
                ),
                child: const AppSidebarContainer(
                  child: DashboardView(overview: true),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final navRect = tester.getRect(find.byType(IrisTopNavBar));
          final viewportRect = tester.getRect(find.byType(IrisOverview));
          expect(navRect.height, irisTopNavHeight);
          expect(viewportRect.top, navRect.top);
          final hero = tester.getRect(find.byKey(const ValueKey('M01')));
          expect(hero.top, greaterThan(navRect.bottom));
          final exit = tester.getRect(find.byKey(const ValueKey('exit')));
          expect(hero.intersect(exit).size, const Size(108, 54));
          final speed = tester.getRect(find.byType(IrisSpeed));
          final quota = tester.getRect(find.byType(IrisQuota));
          expect(speed.left, quota.right);
          expect(speed.top, quota.top);
          expect(speed.bottom, lessThanOrEqualTo(viewportRect.bottom));
          expect(viewportRect.bottom, lessThanOrEqualTo(size.height + 0.5));

          final scrollable = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(IrisOverview),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(
            scrollable.position.maxScrollExtent,
            equals(0.0),
            reason:
                'overview overflowed vertically at $size ($caseLabel): '
                'maxScrollExtent=${scrollable.position.maxScrollExtent}',
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
