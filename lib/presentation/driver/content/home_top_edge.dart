import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';
import 'package:movera/presentation/driver/content/stale_position_banner.dart';
import 'package:movera/widgets/layout_viewport.dart';

/// Owner 2026-12-23: on Home the map goes up to the top edge of the screen,
/// behind the time, the signal and the battery. Every other screen keeps
/// the black strip ([DriverOnlineStrip]).
///
/// This knows whether Home is the full screen on top: a dialog or a bottom
/// sheet over Home leaves it so. The app's route observer tells it about
/// every route; a screen that closes counts until it has moved away.
class HomeTopEdge extends ChangeNotifier {
  HomeTopEdge._();

  static final HomeTopEdge instance = HomeTopEdge._();

  /// Dark time, signal and battery, over the map.
  static const SystemUiOverlayStyle darkStatusBar = SystemUiOverlayStyle(
    // A web page has no see-through bar: there this is the bar's colour.
    statusBarColor: kIsWeb ? Color(0xFFFFFFFF) : Colors.transparent,
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
  );

  final List<Route<dynamic>> _screens = [];
  final Map<Object, Route<dynamic>> _homes = {};
  bool _onHome = false;
  bool _queued = false;

  bool get onHome => _onHome;

  void pushed(Route<dynamic> route) {
    if (route is PopupRoute) return;
    _screens.add(route);
    _changed();
  }

  void popped(Route<dynamic> route) {
    if (route is TransitionRoute) {
      route.completed.whenComplete(() => removed(route));
    } else {
      removed(route);
    }
  }

  void removed(Route<dynamic> route) {
    if (_screens.remove(route)) _changed();
  }

  void replaced(Route<dynamic>? oldRoute, Route<dynamic>? newRoute) {
    final at = oldRoute == null ? -1 : _screens.indexOf(oldRoute);
    if (at >= 0) _screens.removeAt(at);
    if (newRoute != null && newRoute is! PopupRoute) {
      _screens.insert(at < 0 ? _screens.length : at, newRoute);
    }
    _changed();
  }

  /// Home [owner] shows its map on [route] (null: it shows something else).
  void home(Object owner, Route<dynamic>? route) {
    if (_homes[owner] == route) return;
    if (route == null) {
      _homes.remove(owner);
    } else {
      _homes[owner] = route;
    }
    _changed();
  }

  bool get _homeOnTop =>
      _screens.isNotEmpty && _homes.containsValue(_screens.last);

  void _changed() {
    if (_homeOnTop == _onHome) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // In the middle of a frame: tell it right after.
      if (_queued) return;
      _queued = true;
      SchedulerBinding.instance
        ..addPostFrameCallback((_) {
          _queued = false;
          _tell();
        })
        ..ensureVisualUpdate();
    } else {
      _tell();
    }
  }

  void _tell() {
    final now = _homeOnTop;
    if (now == _onHome) return;
    _onHome = now;
    notifyListeners();
  }
}

/// What a live build has above its screens: the black strip, or nothing
/// while Home is on top.
class DriverTopFrame extends StatelessWidget {
  const DriverTopFrame({
    super.key,
    required this.session,
    required this.navigatorKey,
    required this.child,
  });

  final DriverSessionController session;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ListenableBuilder(
      listenable: Listenable.merge([
        HomeTopEdge.instance,
        StalePositionWarning.instance.stale,
      ]),
      builder: (context, _) {
        final onHome = HomeTopEdge.instance.onHome;
        // "Your position is old" stays a bar of its own, above the map.
        final stale = StalePositionWarning.instance.stale.value;
        final media = MediaQuery.of(context);
        final theme = Theme.of(context);
        final below = onHome && !stale
            ? media
            : media.removePadding(removeTop: true);
        return Column(
          children: [
            if (onHome)
              const SizedBox.shrink()
            else
              DriverOnlineStrip(
                session: session,
                navigatorKey: navigatorKey,
                sosOpen: DriverOnlineStrip.sosScreenOpen,
              ),
            StalePositionBanner(underStatusBar: onHome),
            // The strip took the status-bar inset: the screens below must
            // not pad for it again.
            Expanded(
              child: _HomeTopSpace(
                height: box.maxHeight,
                top: media.padding.top,
                fills: !stale,
                child: MediaQuery(
                  data: below,
                  child: Theme(
                    // A bottom sheet over Home still ends under the time.
                    data: theme.copyWith(
                      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
                        constraints: BoxConstraints(
                          maxWidth: 640,
                          maxHeight: math.max(
                            0,
                            box.maxHeight - media.padding.top,
                          ),
                        ),
                      ),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The whole height a live build has, for [HomeEdgeFrame].
class _HomeTopSpace extends InheritedWidget {
  const _HomeTopSpace({
    required this.height,
    required this.top,
    required this.fills,
    required super.child,
  });

  final double height;
  final double top;

  /// False: a bar stands above Home, which then keeps to the room below it.
  final bool fills;

  @override
  bool updateShouldNotify(_HomeTopSpace old) =>
      old.height != height || old.top != top || old.fills != fills;
}

/// Around Home. While another screen is on top and the strip is back, Home
/// keeps its full height, reaching up behind the strip: its map is never
/// resized and never jumps.
class HomeEdgeFrame extends StatefulWidget {
  const HomeEdgeFrame({super.key, required this.map, required this.child});

  /// False: Home shows its Radar list or destination panel, which keep the
  /// black strip.
  final bool map;
  final Widget child;

  @override
  State<HomeEdgeFrame> createState() => _HomeEdgeFrameState();
}

class _HomeEdgeFrameState extends State<HomeEdgeFrame> {
  Route<dynamic>? _route;

  void _tell() => HomeTopEdge.instance.home(this, widget.map ? _route : null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _tell();
  }

  @override
  void didUpdateWidget(HomeEdgeFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tell();
  }

  @override
  void dispose() {
    HomeTopEdge.instance.home(this, null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final space = context.dependOnInheritedWidgetOfExactType<_HomeTopSpace>();
    // A demo or preview build: its own bar stays above every screen.
    final home = LayoutViewport(child: widget.child);
    if (space == null) return home;
    final full = widget.map && space.fills;
    final media = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HomeTopEdge.darkStatusBar,
      child: OverflowBox(
        alignment: Alignment.bottomCenter,
        minHeight: full ? space.height : null,
        maxHeight: full ? space.height : null,
        child: MediaQuery(
          data: full
              ? media.copyWith(
                  padding: media.padding.copyWith(top: space.top),
                  viewPadding: media.viewPadding.copyWith(top: space.top),
                )
              : media,
          child: home,
        ),
      ),
    );
  }
}

/// The very light white fade over the top of Home's map, so the time, the
/// signal and the battery read well.
class HomeTopFade extends StatelessWidget {
  const HomeTopFade({super.key});

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: 0,
    height: MediaQuery.paddingOf(context).top + 48,
    child: const IgnorePointer(
      child: DecoratedBox(
        key: ValueKey<String>('home-top-fade'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x8CFFFFFF), Color(0x00FFFFFF)],
          ),
        ),
      ),
    ),
  );
}
