@TestOn('linux')
library;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/connection/requests.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../flutter_test_config.dart';
import '../helpers/core_mocks.dart';
import '../helpers/mitm_fakes.dart';
import '../helpers/request_tracker.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';
import '../views/iris_nodes_test.dart' show pumpNodes;

const _tokyo = Proxy(name: '东京 AWS | 3TB 大流量', type: 'AnyTLS');
const _singapore = Proxy(name: '新加坡 AWS | 2TB', type: 'AnyTLS');
const _hk = Proxy(name: '香港 伪装住宅', type: 'Vless');
const _la = Proxy(name: '洛杉矶 panstar', type: 'Vless');
const _backup = Proxy(name: '备用连接', type: 'URLTest');

List<Group> _groups(String current) => [
  Group(
    name: '日常使用',
    type: GroupType.URLTest,
    hidden: false,
    now: current,
    all: const [_tokyo, _singapore, _hk, _backup],
  ),
  Group(
    name: _backup.name,
    type: GroupType.URLTest,
    hidden: false,
    now: _la.name,
    all: const [_la],
  ),
  Group(
    name: 'AI专用',
    type: GroupType.Selector,
    hidden: false,
    now: _singapore.name,
    all: const [_singapore, _tokyo],
  ),
  Group(
    name: 'Telegram',
    type: GroupType.URLTest,
    hidden: false,
    now: _backup.name,
    all: const [_backup, _hk],
  ),
];

enum _Page {
  overview('proxies_overview'),
  selected('proxies_selected'),
  nested('proxies_nested'),
  settings('settings_landing'),
  connections('connections_mixed');

  const _Page(this.file);
  final String file;
}

void main() {
  for (final device in {
    'phone': const Size(390, 844),
    'desktop': const Size(1280, 860),
  }.entries) {
    for (final brightness in Brightness.values) {
      for (final page in _Page.values) {
        final name = '${page.file}_${device.key}_${brightness.name}';
        testWidgets(name, (tester) async {
          final size = device.value;
          final theme = ThemeData(
            fontFamily: cjkFamily,
            fontFamilyFallback: const [cjkFamily, 'Twemoji'],
            colorScheme: irisScheme(
              seededColorScheme(
                seedColor: const Color(0xFF03A9F4),
                brightness: brightness,
              ),
            ),
          );
          if (page == _Page.connections || page == _Page.settings) {
            await _pumpLanding(tester, size, theme, page == _Page.connections);
          } else {
            final overview = page == _Page.overview;
            final selected = page == _Page.nested ? _backup.name : _tokyo.name;
            await pumpNodes(
              tester,
              size: size,
              locale: const Locale('zh'),
              theme: theme,
              wrapPage: (child) => _frame(
                overview && size.width >= 840
                    ? ColoredBox(
                        color: theme.scaffoldBackgroundColor,
                        child: Center(
                          child: SizedBox(width: 800, child: child),
                        ),
                      )
                    : child,
              ),
              groups: _groups(selected),
              unfoldSet: const {},
              selectedMap: overview ? const {} : {'日常使用': selected},
              delayMap: {
                defaultTestUrl: {
                  _tokyo.name: 62,
                  _singapore.name: 222,
                  _hk.name: 47,
                  _la.name: 134,
                },
              },
            );
            if (!overview && size.width < 840) {
              await tester.tap(find.byKey(const ValueKey('node-group-日常使用')));
              await tester.pumpAndSettle();
            }
            if (!overview) {
              expect(find.textContaining('转交策略组'), findsOneWidget);
            }
          }
          await expectLater(find.byKey(_key), matchesGoldenFile('$name.png'));
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 2));
        });
      }
    }
  }
}

Future<void> _pumpLanding(
  WidgetTester tester,
  Size size,
  ThemeData theme,
  bool connections,
) async {
  final rows = [
    requestTracker(
      id: 1,
      host: 'docs.example.org',
      process: 'Firefox',
      chains: ['DIRECT'],
      download: 28732,
    ),
    requestTracker(
      id: 2,
      host: 'api.example.com',
      process: 'Code',
      chains: [_tokyo.name, '日常使用'],
      download: 8942,
    ),
    requestTracker(
      id: 3,
      host: 'cdn.example.net',
      process: 'Firefox',
      chains: [_la.name, '备用连接'],
      download: 235671,
    ),
  ];
  final container = ProviderContainer(
    overrides: [
      testViewSize(tester, size),
      profilesProvider.overrideWith(TestProfiles.new),
      noMitmCertificate,
      initProvider.overrideWithBuild((_, _) => true),
      packageIconSourceProvider.overrideWithValue(null),
      if (connections) ...[
        coreHandlerProvider.overrideWithValue(coreMocks().controller),
      ],
    ],
  );
  addTearDown(container.dispose);
  globalState.container = container;
  globalState.appEnv = 'dev';
  if (connections) {
    container.listen(requestsProvider, (_, _) {});
    container.read(requestsProvider.notifier)
      ..addRequests(rows)
      ..closeAll(at: DateTime.utc(2026, 1, 1, 0, 1, 32));
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TestApp(
        locale: const Locale('zh'),
        theme: theme,
        homeBuilder: _frame,
        child: connections ? const RequestsView() : const ToolsView(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _key = ValueKey('golden-page');
Widget _frame(Widget child) => RepaintBoundary(key: _key, child: child);
