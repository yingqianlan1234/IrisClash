import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

Future<ProviderContainer> pumpDns(
  WidgetTester tester, {
  bool profile = false,
  Future<MitmTakeover> Function()? takeover,
}) async {
  tester.view.physicalSize = const Size(1200, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      currentProfileIdProvider.overrideWithBuild((_, _) => 1),
      if (takeover != null)
        mitmTakeoverProvider.overrideWith((_) => takeover()),
      profilesProvider.overrideWith(
        () => TestProfiles([
          const Profile(
            id: 1,
            label: 'Local',
            type: ProfileType.custom,
            autoUpdateDuration: Duration.zero,
          ),
          const Profile(id: 2, autoUpdateDuration: Duration.zero),
        ]),
      ),
    ],
  );
  addTearDown(container.dispose);
  globalState.container = container;
  container
      .read(viewSizeProvider.notifier)
      .update((_) => const Size(1200, 2200));

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TestApp(child: profile ? DnsView.profile(1) : const DnsView()),
    ),
  );
  await tester.pump();
  return container;
}
