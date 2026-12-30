import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';
import 'package:movera/presentation/driver/content/stale_position_banner.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/widgets/movera_page_style.dart';

// Owner 2026-12-23: on Home the map goes up to the top edge of the screen,
// behind the time, the signal and the battery. A ride has its own
// black part. Owner 24 Dec 01:34 (SPEC-BUILD "NO BLACK STRIP on any screen"):
// no page has the black strip (DriverOnlineStrip) any more. Every page goes up
// to the edge in its own colour, with the status-bar inset given back to it;
// only "Your position is old" sits under the time, as a part of its page.

/// Around the screens of a live build: hands each page what its own top
/// needs ([DriverPageTop], [HomeEdgeFrame]).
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) => ValueListenableBuilder<bool>(
        valueListenable: StalePositionWarning.instance.stale,
        builder: (context, stale, child) => _TopSpace(
          height: box.maxHeight,
          media: MediaQuery.of(context),
          stale: stale,
          session: session,
          navigatorKey: navigatorKey,
          child: child!,
        ),
        child: Theme(
          data:
              _sheetsUpTo(
                theme,
                box.maxHeight - MediaQuery.paddingOf(context).top,
              ).copyWith(
                pageTransitionsTheme: _PagesWithTop(theme.pageTransitionsTheme),
              ),
          child: child,
        ),
      ),
    );
  }
}

/// Every [MaterialPageRoute] moves with its own strip.
class _PagesWithTop extends PageTransitionsTheme {
  _PagesWithTop(PageTransitionsTheme plain) : super(builders: plain.builders);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions<T>(
    route,
    context,
    animation,
    secondaryAnimation,
    DriverPageTop(child: child),
  );
}

/// The live build's screen: its whole height and the phone's own insets.
class _TopSpace extends InheritedWidget {
  const _TopSpace({
    required this.height,
    required this.media,
    required this.stale,
    required this.session,
    required this.navigatorKey,
    required super.child,
  });

  final double height;
  final MediaQueryData media;

  /// "Your position is old" is up: a bar of its own, above the map too.
  final bool stale;
  final DriverSessionController session;
  final GlobalKey<NavigatorState> navigatorKey;

  double get top => media.padding.top;

  static _TopSpace? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TopSpace>();

  @override
  bool updateShouldNotify(_TopSpace old) =>
      old.height != height ||
      old.media != media ||
      old.stale != stale ||
      old.session != session ||
      old.navigatorKey != navigatorKey;
}

/// [below] under the page's [bars]. The bars take the status-bar inset: what
/// is below must not pad for it again.
Widget _under(
  BuildContext context, {
  required Widget bars,
  required Widget below,
  double keepFree = 0,
}) => Column(
  children: [
    bars,
    Expanded(
      child: LayoutBuilder(
        builder: (context, box) {
          final theme = Theme.of(context);
          return MediaQuery(
            data: MediaQuery.of(context).removePadding(removeTop: true),
            child: Theme(
              // A bottom sheet of this page ends under its bars.
              data: _sheetsUpTo(theme, box.maxHeight - keepFree),
              child: below,
            ),
          );
        },
      ),
    ),
  ],
);

/// [page] from the very top edge, with the status-bar inset its own: a bottom
/// sheet of it still ends under the time.
Widget _edge(BuildContext context, _TopSpace space, Widget page) => Theme(
  data: _sheetsUpTo(Theme.of(context), space.height - space.top),
  child: page,
);

ThemeData _sheetsUpTo(ThemeData theme, double height) => theme.copyWith(
  bottomSheetTheme: theme.bottomSheetTheme.copyWith(
    constraints: BoxConstraints(maxWidth: 640, maxHeight: math.max(0, height)),
  ),
);

/// Around one full page of a live build. The page goes up to the screen's
/// edge in its own colour and pads for the time itself; only "Your position
/// is old" stands above it, under the time. Home and a ride draw their own
/// top ([HomeEdgeFrame], [RideEdgeFrame]). In a demo or preview build, whose
/// own bar stays above every screen, this does nothing.
class DriverPageTop extends StatefulWidget {
  const DriverPageTop({super.key, required this.child});

  final Widget child;

  /// How much the page of [context] keeps free at its top: the status bar,
  /// or the "position is old" bar. 0 in a demo or preview build.
  static double heightOf(BuildContext context) {
    final height = context.getInheritedWidgetOfExactType<_TopSpace>()?.height;
    final room = Theme.of(context).bottomSheetTheme.constraints?.maxHeight;
    return height == null || room == null ? 0 : math.max(0, height - room);
  }

  /// The page of [context] has the black strip on its top now: never any
  /// more (owner 24 Dec 01:34, NO BLACK STRIP). Kept for its callers (the
  /// waybill): over an ordinary page they go up to the very edge.
  static bool hasStrip(BuildContext context) => false;

  /// A dialog of its own making keeps [top] ([heightOf]) free, so that it
  /// never sits under the time.
  static Widget keepFree(double top, Widget child) => top == 0
      ? child
      : Padding(
          padding: EdgeInsets.only(top: top),
          child: Builder(
            builder: (context) => MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: child,
            ),
          ),
        );

  @override
  State<DriverPageTop> createState() => _DriverPageTopState();
}

class _DriverPageTopState extends State<DriverPageTop> {
  final Set<Object> _homes = {};

  /// Home, or a ride, is on this page. It paints over the strip from its very first
  /// frame; this only gives it the touches up there, right after.
  void _home(Object home, bool here) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        final before = _homes.isEmpty;
        here ? _homes.add(home) : _homes.remove(home);
        if (_homes.isEmpty != before) setState(() {});
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final space = _TopSpace.of(context);
    if (space == null) return widget.child;
    final banner = _homes.isEmpty && space.stale;
    return _PageScope(
      page: this,
      // Dark time, signal and battery over a light page; a dark page (camera,
      // SOS) gives its own style inside.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: HomeEdgeFrame.statusBarFor(context),
        child: banner
            ? _under(
                context,
                bars: const StalePositionBanner(underStatusBar: true),
                below: widget.child,
              )
            : _edge(context, space, widget.child),
      ),
    );
  }
}

class _PageScope extends InheritedWidget {
  const _PageScope({required this.page, required super.child});

  final _DriverPageTopState page;

  @override
  bool updateShouldNotify(_PageScope old) => old.page != page;
}

/// A page that draws its own top, from the very edge of the screen.
mixin _OwnTop<T extends StatefulWidget> on State<T> {
  _DriverPageTopState? _page;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final page = context.dependOnInheritedWidgetOfExactType<_PageScope>()?.page;
    if (page == _page) return;
    _page?._home(this, false);
    _page = page?.._home(this, true);
  }

  @override
  void dispose() {
    _page?._home(this, false);
    super.dispose();
  }
}

/// Around a ride (decision 318): the full height of the screen, without the
/// strip and its "online" line. The ride's own black part goes up to the
/// edge, in its first frame too.
class RideEdgeFrame extends StatefulWidget {
  const RideEdgeFrame({super.key, required this.child});

  final Widget child;

  /// The ride's own top inset, for a [context] above this frame.
  static double topOf(BuildContext context) =>
      _TopSpace.of(context)?.top ?? MediaQuery.paddingOf(context).top;

  /// "Your position is old", under the ride's black part.
  static Widget staleBanner(BuildContext context) =>
      _TopSpace.of(context) == null
      ? const SizedBox.shrink()
      : const StalePositionBanner();

  @override
  State<RideEdgeFrame> createState() => _RideEdgeFrameState();
}

class _RideEdgeFrameState extends State<RideEdgeFrame> with _OwnTop {
  @override
  Widget build(BuildContext context) {
    final space = _TopSpace.of(context);
    final ride = LayoutViewport(child: widget.child);
    if (space == null) return ride;
    final media = MediaQuery.of(context);
    return OverflowBox(
      alignment: Alignment.bottomCenter,
      minHeight: space.height,
      maxHeight: space.height,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: DriverOnlineStrip.overlayStyle,
        child: MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(top: space.top),
            viewPadding: media.viewPadding.copyWith(
              top: space.media.viewPadding.top,
            ),
          ),
          child: ride,
        ),
      ),
    );
  }
}

/// Around Home: always the full height of the screen.
class HomeEdgeFrame extends StatefulWidget {
  const HomeEdgeFrame({super.key, required this.map, required this.child});

  /// False: Home shows its Radar list or destination panel (white header, no
  /// strip either; the page pads for the time itself).
  final bool map;
  final Widget child;

  /// Dark time, signal and battery, over the map.
  static final SystemUiOverlayStyle darkStatusBar = SystemUiOverlayStyle(
    // A web page has no see-through bar: there this is the bar's colour.
    statusBarColor: kIsWeb
        ? MoveraTokens.light.surfaceRaised
        : Colors.transparent,
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
  );

  /// Dark mode G1: light time, signal and battery over a dark page or map.
  static final SystemUiOverlayStyle lightStatusBar = SystemUiOverlayStyle(
    statusBarColor: kIsWeb ? MoveraTokens.dark.surface : Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
  );

  /// The status bar of Home and of the pages: it follows the mode. A page
  /// with a white picture of its own (the waybill) keeps [darkStatusBar].
  static SystemUiOverlayStyle statusBarFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? lightStatusBar
      : darkStatusBar;

  /// Home's own top inset, for a [context] above this frame.
  static double topOf(BuildContext context, {required bool map}) {
    final space = _TopSpace.of(context);
    if (space == null) return MediaQuery.paddingOf(context).top;
    return space.stale ? 0 : space.top;
  }

  @override
  State<HomeEdgeFrame> createState() => _HomeEdgeFrameState();
}

class _HomeEdgeFrameState extends State<HomeEdgeFrame> with _OwnTop {
  @override
  Widget build(BuildContext context) {
    final space = _TopSpace.of(context);
    final home = LayoutViewport(child: widget.child);
    if (space == null) return home;
    final media = MediaQuery.of(context);
    final edge = !space.stale;
    return OverflowBox(
      alignment: Alignment.bottomCenter,
      minHeight: space.height,
      maxHeight: space.height,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: HomeEdgeFrame.statusBarFor(context),
        child: Column(
          children: [
            MediaQuery(
              data: space.media,
              child: const StalePositionBanner(underStatusBar: true),
            ),
            Expanded(
              child: MediaQuery(
                data: media.copyWith(
                  padding: media.padding.copyWith(top: edge ? space.top : 0),
                  viewPadding: media.viewPadding.copyWith(
                    top: edge ? space.media.viewPadding.top : 0,
                  ),
                ),
                child: Theme(
                  // A bottom sheet over Home still ends under the time.
                  data: _sheetsUpTo(
                    Theme.of(context),
                    space.height - space.top,
                  ),
                  child: home,
                ),
              ),
            ),
          ],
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
    child: IgnorePointer(
      child: DecoratedBox(
        key: const ValueKey<String>('home-top-fade'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // White at 55 % in light (0x8CFFFFFF), the raised dark in dark.
            colors: [
              MoveraTokens.of(context).surfaceRaised.withAlpha(0x8C),
              MoveraTokens.of(context).surfaceRaised.withAlpha(0),
            ],
          ),
        ),
      ),
    ),
  );
}
