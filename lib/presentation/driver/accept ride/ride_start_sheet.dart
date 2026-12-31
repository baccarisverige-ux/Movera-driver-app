import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/geo/compact_address.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/whole_words_text.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

// Owner 2026-12-25 (approved films booked-ride-APPROVED.mp4 and
// normal-ride-13.mp4): a ride starts and, at the same moment, this sheet
// comes over it. A lighter blue moves along OK in five seconds; when it is
// full the sheet goes by itself. Its top is straight.

/// The pickup as this sheet says it: the street or the place alone.
String rideStartPlace(String address) {
  final short = compactAddress(address);
  final first = short.split(',').first.trim();
  // "12, rue de Rivoli": a number alone says nothing.
  return RegExp(r'^\d*$').hasMatch(first) ? short : first;
}

/// A booked ride's chime, once, and a short vibration of the phone.
void rideStartAlert() {
  unawaited(AppTones.playBookedRide());
  OfferVibration.short();
}

/// Shows the sheet over the ride of [context]. [second]: a light grey
/// button under OK; the sheet waits while [onSecond] runs, then goes.
Future<void> showRideStartSheet(
  BuildContext context, {
  required Key sheetKey,
  required String picture,
  required String small,
  required String title,
  required String line,
  String? second,
  Future<void> Function()? onSecond,
}) => _push<void>(
  context,
  barrierColor: const Color(0xAD05080B),
  // Not by a tap beside it: he answers, or it goes by itself.
  dismissible: false,
  builder: (_) => RideStartSheet(
    key: sheetKey,
    picture: picture,
    small: small,
    title: title,
    line: line,
    second: second,
    onSecond: onSecond,
  ),
);

/// Another sheet that slides up over the start sheet (its reasons).
Future<T?> showOverRideStart<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => _push<T>(
  context,
  // The ride is dark already.
  barrierColor: const Color(0x00000000),
  dismissible: true,
  builder: builder,
);

Future<T?> _push<T>(
  BuildContext context, {
  required Color barrierColor,
  required bool dismissible,
  required WidgetBuilder builder,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push<T>(
    _SlideUpRoute<T>(
      top: DriverPageTop.heightOf(context),
      color: barrierColor,
      dismissible: dismissible,
      up: still ? Duration.zero : const Duration(milliseconds: 500),
      down: still ? Duration.zero : const Duration(milliseconds: 450),
      builder: builder,
    ),
  );
}

class _SlideUpRoute<T> extends RawDialogRoute<T> {
  _SlideUpRoute({
    required double top,
    required Color color,
    required bool dismissible,
    required Duration up,
    required this.down,
    required WidgetBuilder builder,
  }) : super(
         barrierColor: color,
         barrierDismissible: dismissible,
         barrierLabel: dismissible ? tr.dismiss : null,
         transitionDuration: up,
         pageBuilder: (context, _, _) => DriverPageTop.keepFree(
           top,
           Align(
             alignment: Alignment.bottomCenter,
             child: PointerInterceptor(child: Builder(builder: builder)),
           ),
         ),
         transitionBuilder: (_, animation, _, child) => SlideTransition(
           position: animation
               .drive(CurveTween(curve: const _UpAndDown()))
               .drive(Tween(begin: const Offset(0, 1), end: Offset.zero)),
           child: child,
         ),
       );

  final Duration down;

  @override
  Duration get reverseTransitionDuration => down;
}

/// The films' way: fast at first and soft at the end, up; run back it
/// starts slowly.
class _UpAndDown extends Curve {
  const _UpAndDown();

  @override
  double transformInternal(double t) => 1 - math.pow(1 - t, 3).toDouble();
}

class RideStartSheet extends StatefulWidget {
  const RideStartSheet({
    super.key,
    required this.picture,
    required this.small,
    required this.title,
    required this.line,
    this.second,
    this.onSecond,
  });

  final String picture, small, title, line;
  final String? second;
  final Future<void> Function()? onSecond;

  /// How long it stays when he does nothing.
  static const stays = Duration(seconds: 5);

  static const okKey = ValueKey<String>('ride-start-ok');
  static const runKey = ValueKey<String>('ride-start-run');
  static const secondKey = ValueKey<String>('ride-start-second');

  @override
  State<RideStartSheet> createState() => _RideStartSheetState();
}

class _RideStartSheetState extends State<RideStartSheet>
    with SingleTickerProviderStateMixin {
  // Five seconds also with the phone's animations off: it is a time.
  late final AnimationController _run =
      AnimationController(
        vsync: this,
        duration: RideStartSheet.stays,
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _timeIsUp();
      });
  ModalRoute<void>? _route;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route != null || route == null) return;
    _route = route as ModalRoute<void>;
    // The blue starts when the sheet is up.
    final up = route.animation;
    if (up == null || up.isCompleted) {
      _start();
      return;
    }
    void arrived(AnimationStatus status) {
      if (status != AnimationStatus.completed) return;
      up.removeStatusListener(arrived);
      _start();
    }

    up.addStatusListener(arrived);
  }

  void _start() {
    if (!mounted || _asked) return;
    // Read aloud, it waits for him.
    if (MediaQuery.accessibleNavigationOf(context)) return;
    unawaited(_run.forward().orCancel.catchError((Object _) {}));
  }

  void _timeIsUp() {
    if (!mounted) return;
    final route = _route;
    if (route == null || !route.isActive || popOwned(context)) return;
    // Something else is over it (a call): it goes from under that.
    Navigator.of(context).removeRoute(route);
  }

  Future<void> _second() async {
    if (_asked) return;
    _asked = true;
    _run.stop();
    await widget.onSecond?.call();
    if (mounted) popOwned(context);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final picture = Container(
      width: 77,
      height: 77,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4F5F9), Color(0xFFE6E9F0)],
        ),
      ),
      child: RideSheet.picture(widget.picture, 60),
    );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WholeWordsText(
          widget.small,
          style: TextStyle(
            color: MoveraTokens.of(context).askQuiet,
            fontSize: 13.5,
            height: 17 / 13.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 3.5),
        Semantics(
          header: true,
          child: WholeWordsText(
            widget.title,
            style: TextStyle(
              color: MoveraTokens.of(context).text,
              fontSize: 19.7,
              height: 22.7 / 19.7,
              fontWeight: FontWeight.w700,
              letterSpacing: -.44,
            ),
          ),
        ),
        if (widget.line.isNotEmpty) ...[
          const SizedBox(height: 3.5),
          WholeWordsText(
            widget.line,
            style: TextStyle(
              color: MoveraTokens.of(context).askQuiet,
              fontSize: 14.4,
              height: 18 / 14.4,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
            ),
          ),
        ],
      ],
    );
    return RideLetters(
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: widget.title,
        child: Material(
          color: MoveraTokens.of(context).surfaceRaised,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                19,
                8.7,
                19,
                math.max(16, MediaQuery.viewPaddingOf(context).bottom),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RideQuestionGrip(
                    36.7,
                    3.5,
                    MoveraTokens.of(context).startGrip,
                  ),
                  const SizedBox(height: 21),
                  // A small phone or large text: the words scroll, the
                  // buttons stay.
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: large
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                picture,
                                const SizedBox(height: 14),
                                words,
                              ],
                            )
                          : Row(
                              children: [
                                picture,
                                const SizedBox(width: 15.7),
                                Expanded(child: words),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 21),
                  _RunningOk(run: _run, onTap: () => popOwned(context)),
                  if (widget.second case final second?) ...[
                    const SizedBox(height: 8.7),
                    _Pill(
                      key: RideStartSheet.secondKey,
                      label: second,
                      height: 49,
                      color: MoveraTokens.of(context).greyButton,
                      ink: MoveraTokens.of(context).text,
                      size: 15.7,
                      onTap: () => unawaited(_second()),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// OK, with the lighter blue that moves along it from left to right.
class _RunningOk extends StatelessWidget {
  const _RunningOk({required this.run, required this.onTap});

  final Animation<double> run;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Pill(
    key: RideStartSheet.okKey,
    label: tr.ok,
    height: 52.4,
    color: const Color(0xFF048BFF),
    ink: Colors.white,
    size: 16.6,
    onTap: onTap,
    under: AnimatedBuilder(
      animation: run,
      builder: (_, _) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          key: RideStartSheet.runKey,
          widthFactor: run.value,
          heightFactor: 1,
          child: const ColoredBox(color: Color(0xFF48ADFF)),
        ),
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.height,
    required this.color,
    required this.ink,
    required this.size,
    required this.onTap,
    this.under,
  });

  final String label;
  final double height, size;
  final Color color, ink;
  final VoidCallback onTap;
  final Widget? under;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(height / 2),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          if (under case final under?)
            Positioned.fill(child: ExcludeSemantics(child: under)),
          InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Center(
                  heightFactor: 1,
                  child: WholeWordsText(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ink,
                      fontSize: size,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
