import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/manager/app_manager.dart';
import 'package:fl_clash/models/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/globe_calibration.dart';
import 'package:fl_clash/views/dashboard/iris_board.dart';
import 'package:fl_clash/views/dashboard/iris_glass.dart';
import 'package:fl_clash/widgets/iris_bottom_bar.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasViewSize = ref.watch(
      viewSizeProvider.select((size) => !size.isEmpty),
    );
    // The window is revealed on this frame; under the Windows sidebar
    // material an unpainted body shows black until the next frame lands.
    if (!hasViewSize) {
      return ColoredBox(color: SurfaceLevel.page.colorOf(context.colorScheme));
    }
    return HomeBackScopeContainer(
      child: AppSidebarContainer(
        child: _HomeShell(
          child: Consumer(
            builder: (_, ref, _) {
              final navigationItems = ref.watch(homePagesProvider).value;
              return _HomePageView(
                navigationItems: navigationItems,
                pageBuilder: (_, index) {
                  final navigationItem = navigationItems[index];
                  return _NavigationPage(
                    key: ValueKey(navigationItem.label),
                    item: navigationItem,
                    view: navigationItem.builder(context),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

bool _usesRootNavigator(WidgetRef ref, PageLabel label) {
  final mobile = ref.watch(isMobileViewProvider);
  return ref.watch(
    stackedDestinationsProvider.select(
      (stacked) => mobile && !stacked.contains(label),
    ),
  );
}

class _HomeShell extends ConsumerStatefulWidget {
  const _HomeShell({required this.child});

  final Widget child;

  @override
  ConsumerState<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<_HomeShell> {
  bool _calibrating = false;
  void _edit(bool value) {
    if (mounted && value != _calibrating) setState(() => _calibrating = value);
  }

  void _handleToPage(PageLabel pageLabel, WidgetRef ref) {
    ref.read(currentPageLabelProvider.notifier).toPage(pageLabel);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(navigationStateProvider);
    final showBar =
        _usesRootNavigator(ref, state.pageLabel) &&
        !(_calibrating && state.pageLabel == PageLabel.dashboard);
    final navigationItems = state.navigationItems;
    final floating = ref.watch(
      appSettingProvider.select((state) => state.floatingNavigationBar),
    );
    final canvas = context.colorScheme.irisCanvas;
    Widget bar(bool floating) => _NavigationPadding(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          floating ? IrisSpace.pageX : 0,
          0,
          floating ? IrisSpace.pageX : 0,
          floating
              ? IrisBottomBar.marginOf(context)
              : MediaQuery.paddingOf(context).bottom,
        ),
        child: IrisBottomBar(
          items: navigationItems,
          selectedIndex: state.currentIndex,
          floating: floating,
          onSelected: (index) =>
              _handleToPage(navigationItems[index].label, ref),
        ),
      ),
    );

    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: FocusTraversalGroup(
                    policy: PageTraversalPolicy(),
                    child: BottomInsetScope(
                      inset: showBar && floating
                          ? IrisBottomBar.insetOf(context)
                          : 0,
                      child: _BodyPadding(
                        hasBottomBar: showBar,
                        child: CalibrationHost(
                          onEditing: _edit,
                          child: IrisEnvironment(child: widget.child),
                        ),
                      ),
                    ),
                  ),
                ),
                if (showBar && floating)
                  PositionedDirectional(
                    start: 0,
                    end: 0,
                    bottom: 0,
                    height:
                        IrisBottomBar.insetOf(context) +
                        IrisSpace.dockVeilExtra,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            stops: const [0.32, 1.0],
                            colors: [canvas, canvas.withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                  ),
                PositionedDirectional(
                  key: const ValueKey('floatingNavigation'),
                  start: 0,
                  end: 0,
                  bottom: 0,
                  child: AnimatedVisibility.bottomNavigation(
                    visible: showBar && floating,
                    child: BarItemPresence.held(child: bar(true)),
                  ),
                ),
              ],
            ),
          ),
          AnimatedVisibility.bottomNavigation(
            visible: showBar && !floating,
            child: bar(false),
          ),
        ],
      ),
    );
  }
}

class _BodyPadding extends StatelessWidget {
  const _BodyPadding({required this.hasBottomBar, required this.child});

  final bool hasBottomBar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.removePadding(
      removeTop: false,
      removeBottom: hasBottomBar,
      removeLeft: hasBottomBar,
      removeRight: hasBottomBar,
      context: context,
      child: child,
    );
  }
}

class _NavigationPadding extends StatelessWidget {
  const _NavigationPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.removePadding(
      removeTop: true,
      removeBottom: false,
      removeLeft: true,
      removeRight: true,
      context: context,
      child: child,
    );
  }
}

class _DestinationObserver extends NavigatorObserver {
  _DestinationObserver(this.onChanged);

  final ValueChanged<bool> onChanged;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (topRoute.settings is! RootPage) {
      onChanged(true);
      return;
    }
    if (previousTopRoute == null) return;
    void release() {
      if (navigator != null && topRoute.isCurrent) onChanged(false);
    }

    if (previousTopRoute is TransitionRoute) {
      unawaited(previousTopRoute.completed.whenComplete(release));
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => release());
    }
  }
}

class _NavigationPage extends ConsumerStatefulWidget {
  const _NavigationPage({super.key, required this.item, required this.view});

  final NavigationItem item;
  final Widget view;

  @override
  ConsumerState<_NavigationPage> createState() => _NavigationPageState();
}

class _NavigationPageState extends ConsumerState<_NavigationPage> {
  late final _observer = _DestinationObserver((stacked) {
    ref
        .read(stackedDestinationsProvider.notifier)
        .setStacked(widget.item.label, stacked);
  });

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    // The global key lives here, not on the view: the same view also opens as
    // a pushed page, which may overlap a pop of itself.
    final scopedView = PageFocusScope(
      child: KeyedSubtree(
        key: GlobalObjectKey(item.label),
        child: switch (item.label) {
          PageLabel.proxies ||
          PageLabel.requests ||
          PageLabel.tools => IrisPageGlass(
            child: Stack(
              fit: StackFit.expand,
              children: [const IrisBackdrop(), widget.view],
            ),
          ),
          _ => widget.view,
        },
      ),
    );
    final keptView = KeepScope(
      key: ValueKey(item.label),
      child: _usesRootNavigator(ref, item.label)
          ? scopedView
          : Navigator(
              key: ValueKey('${item.label.name}_navigator'),
              observers: [_observer],
              pages: [RootPage(child: scopedView)],
              onDidRemovePage: (_) {},
            ),
    );
    return Consumer(
      builder: (_, ref, child) {
        final isActive = ref.watch(
          shownPageLabelProvider.select((label) => label == item.label),
        );
        // A kept-alive page off screen still ticks its animations, and
        // each tick asks for a frame.
        return PageActivityScope(
          isActive: isActive,
          child: TickerMode(
            enabled: isActive,
            child: ExcludeFocus(
              excluding: !isActive,
              child: IgnorePointer(
                ignoring: !isActive,
                child: ExcludeSemantics(
                  excluding: !isActive,
                  child: KeyboardInsetHold(child: child!),
                ),
              ),
            ),
          ),
        );
      },
      child: keptView,
    );
  }
}

class _HomePageView extends ConsumerStatefulWidget {
  final IndexedWidgetBuilder pageBuilder;
  final List<NavigationItem> navigationItems;

  const _HomePageView({
    required this.pageBuilder,
    required this.navigationItems,
  });

  @override
  ConsumerState createState() => _HomePageViewState();
}

class _HomePageViewState extends ConsumerState<_HomePageView> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _pageIndex);
    ref.listenManual(currentPageLabelProvider, (prev, next) {
      if (prev != next) {
        _toPage(next);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _HomePageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(
      _labelsOf(oldWidget.navigationItems),
      _labelsOf(widget.navigationItems),
    )) {
      _toPage(ref.read(currentPageLabelProvider));
    }
  }

  static List<PageLabel> _labelsOf(List<NavigationItem> items) => [
    for (final item in items) item.label,
  ];

  int get _pageIndex => _indexOf(ref.read(currentPageLabelProvider));

  int _indexOf(PageLabel pageLabel) {
    final shown = shownPageLabelOf(pageLabel, widget.navigationItems);
    return widget.navigationItems.indexWhere((item) => item.label == shown);
  }

  void _toPage(PageLabel pageLabel) {
    final index = _indexOf(pageLabel);
    if (index >= 0 && _pageController.hasClients) {
      _pageController.jumpToPage(index);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (_, ref, child) => IrisPageArrival(
        destination: ref.watch(shownPageLabelProvider),
        distance:
            ref.watch(appSettingProvider.select((s) => s.tabAnimation)) ==
                TabAnimation.slide
            ? 8
            : IrisMotion.lift,
        child: child!,
      ),
      child: PageView.builder(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.navigationItems.length,
        findChildIndexCallback: (key) {
          if (key is! ValueKey<PageLabel>) {
            return null;
          }
          final index = widget.navigationItems.indexWhere(
            (item) => item.label == key.value,
          );
          return index == -1 ? null : index;
        },
        itemBuilder: (context, index) {
          final page = widget.pageBuilder(context, index);
          return KeyedSubtree(
            key: page.key,
            child: LiquidGlassHost(
              enabled: LiquidGlassScope.of(context),
              child: page,
            ),
          );
        },
      ),
    );
  }
}

class HomeBackScopeContainer extends ConsumerStatefulWidget {
  final Widget child;

  const HomeBackScopeContainer({super.key, required this.child});

  @override
  ConsumerState<HomeBackScopeContainer> createState() => _HomeBackState();
}

class _HomeBackState extends ConsumerState<HomeBackScopeContainer> {
  bool _handling = false;

  Future<bool> _onPop(BuildContext context) async {
    if (_handling) return false;
    _handling = true;
    try {
      final home = ModalRoute.of(context);
      final label = ref.read(shownPageLabelProvider);
      final key = GlobalObjectKey(label);
      final page = key.currentContext;
      if (home == null || !home.isCurrent || page == null) return false;
      final navigator = Navigator.maybeOf(page);
      if (navigator == null || navigator.userGestureInProgress) return false;
      if (navigator != Navigator.of(context) && await navigator.maybePop()) {
        return false;
      }
      if (!mounted ||
          !context.mounted ||
          !page.mounted ||
          !home.isCurrent ||
          home.willHandlePopInternally ||
          key.currentContext != page ||
          ref.read(shownPageLabelProvider) != label ||
          !navigator.mounted ||
          navigator.userGestureInProgress ||
          navigator.canPop() ||
          ModalRoute.isCurrentOf(page) != true) {
        return false;
      }
      final root = ModalRoute.of(page);
      if (root == null ||
          root.animation?.isAnimating == true ||
          root.secondaryAnimation?.isAnimating == true) {
        return false;
      }
      if (system.isTV && label != PageLabel.dashboard) {
        ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.dashboard);
      } else {
        await ref.read(systemActionProvider.notifier).handleClose();
      }
      return false;
    } finally {
      _handling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopGuard(onPop: _onPop, child: widget.child);
  }
}
