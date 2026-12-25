import 'package:flutter/widgets.dart';
import 'package:movera/core/logging/crash_breadcrumbs.dart';
import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/core/logging/restart_watch.dart';
import 'package:movera/core/logging/trace_log.dart';

/// The app's route observer. Subscribers hear about every modal route,
/// dialogs and bottom sheets included; [pages] only about full screens,
/// and is told after them.
class DriverRouteObserver extends RouteObserver<ModalRoute<void>> {
  /// driver-r4-31: a sheet or a dialog leaves the screen under it visible,
  /// so a screen that pauses itself while covered listens here.
  final pages = _ScreenObserver();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    pages.didPush(route, previousRoute);
    _top(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    pages.didPop(route, previousRoute);
    _top(previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    pages.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    pages.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _top(newRoute);
  }

  /// Contract v0.16.0: a crash report names the screen on top.
  static void _top(Route<dynamic>? route) {
    if (route != null) CrashReports.currentScreen = route.settings.name;
    // v0.18.158: the screen change is a breadcrumb (contract.json#crashCatcher).
    if (route != null) CrashBreadcrumbs.instance.route(route.settings.name);
    // v0.18.193 (contract.json#diagnosticTrace, area screen).
    if (route != null) {
      TraceLog.instance.screen(
        CrashBreadcrumbs.withoutIds(route.settings.name ?? ''),
      );
    }
    RestartWatch.touch();
  }
}

/// A route that counts as a full screen although the page under it is still
/// seen, dimmed (the page Destination as a sheet, owner 2026-12-25): that
/// page pauses, and a new Exclusive offer brings Home back.
abstract interface class CoversScreen {}

/// driver-r5-28: a full screen is an opaque route, whatever its class.
/// The trip (ActiveRideTransition, BottomToTopTransition) and the side
/// menu's pages are plain [ModalRoute]s, not [PageRoute]s.
class _ScreenObserver extends RouteObserver<ModalRoute<dynamic>> {
  static bool _opaque(Route<dynamic> route) =>
      route is ModalRoute && (route.opaque || route is CoversScreen);

  /// The full screen pushed last: the screen under it reads it while it
  /// is told it is covered (audit 2026-11-07 B1: a trip, not a menu page).
  Route<dynamic>? lastPushed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_opaque(route)) {
      lastPushed = route;
      super.didPush(route, previousRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_opaque(route)) {
      super.didPop(route, previousRoute);
    }
  }
}

/// A [RouteAware] for [DriverRouteObserver.pages], from two callbacks.
class PageCover with RouteAware {
  PageCover({required this.covered, required this.uncovered});

  /// A full screen was pushed over this route.
  final VoidCallback covered;

  /// The full screen over this route closed.
  final VoidCallback uncovered;

  @override
  void didPushNext() => covered();

  @override
  void didPopNext() => uncovered();
}

final driverRouteObserver = DriverRouteObserver();
