import 'dart:convert';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/views/dashboard/iris_board.dart';
import 'package:fl_clash/views/dashboard/iris_modules.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('glass overlap leaves the controls clear at both widths', () {
    for (final wide in [false, true]) {
      final grid = IrisGrid(
        readSlots(null),
        wide ? 980 : 358,
        wide: wide,
        groupCount: 0,
        scale: 1,
        tight: false,
      );
      final status = grid.rects[IrisModule.status]!;
      final exit = grid.rects[IrisModule.exit]!;
      final modes = grid.rects[IrisModule.mode]!;
      expect(status.intersect(exit).height, wide ? 54 : 22);
      if (wide) {
        expect(status.intersect(exit).width, 108);
      } else {
        expect(exit.left, 25);
      }
      expect(modes.overlaps(exit), isFalse);
      expect(modes.height, 56);
      expect(grid.telemetry!.bottom, grid.height);
      expect(
        grid.rects[IrisModule.speed]!.overlaps(grid.rects[IrisModule.quota]!),
        isFalse,
      );
    }
  });
  test('old boards gain controls once and keep explicit choices', () {
    final slots = overviewSlots(['M02', 'M05']);
    expect(slots.map((s) => s.module), [
      ...irisDefaults.take(3),
      IrisModule.speed,
      IrisModule.subscription,
    ]);
    slots.removeAt(1);
    expect(overviewSlots(writeSlots(slots, null)), slots);
  });
  test('edits survive JSON reload with unknown and hidden IDs intact', () {
    final old = ['M01', 'M02', 'M02', 'future:s', 'M11', 'M09'];
    final slots = readSlots(old);
    expect(slots.length, 2);
    slots.removeAt(0);
    slots.insert(0, (module: IrisModule.groups, tier: IrisTier.large));
    final props = AppSettingProps(irisOverviewModules: writeSlots(slots, old));
    final restored = AppSettingProps.fromJson(
      jsonDecode(jsonEncode(props)) as Map<String, dynamic>,
    );
    expect(restored.irisOverviewModules, [
      'future:s',
      'M11',
      'M04:large',
      'M09:small',
    ]);
    expect(readSlots(restored.irisOverviewModules), slots);
    final backup = jsonEncode(
      Config(themeProps: defaultThemeProps, appSettingProps: props),
    );
    expect(
      Config.fromJson(
        jsonDecode(backup) as Map<String, dynamic>,
      ).appSettingProps.irisOverviewModules,
      props.irisOverviewModules,
    );
    expect(readSlots(const []), isEmpty);
    expect(readSlots(null).map((s) => s.module), irisDefaults);
  });
  test(
    'legacy import follows visible order and leaves the old fields untouched',
    () {
      final props = AppSettingProps.fromJson({
        'dashboardWidgets': [
          'currentOutbound',
          'profiles',
          'connectionStats',
          'outboundMode',
          'proxyGroups',
          'networkSpeed',
        ],
      });
      final slots = importSlots(props.dashboardWidgets);
      expect(slots.map((e) => e.module.id), [
        'M05',
        'M09',
        'M04',
        'M02',
        'M03',
      ]);
      final next = props.copyWith(irisOverviewModules: writeSlots(slots, null));
      expect(next.dashboardWidgets, props.dashboardWidgets);
      expect(next.dashboardSlots, props.dashboardSlots);
      expect(
        importSlots([
          DashboardWidget.currentOutbound,
          DashboardWidget.outboundMode,
        ]),
        isEmpty,
      );
    },
  );

  test(
    'legacy platform switches merge and optional cards keep their order',
    () {
      expect(
        importSlots([
          DashboardWidget.vpnButton,
          DashboardWidget.networkTakeover,
          DashboardWidget.memoryInfo,
          DashboardWidget.intranetIp,
          DashboardWidget.usageToday,
          DashboardWidget.serviceStatus,
        ]).map((slot) => slot.module.id),
        ['takeover', 'memory', 'lan', 'today', 'services'],
      );
    },
  );
}
