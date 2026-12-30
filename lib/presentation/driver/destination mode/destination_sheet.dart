import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_head.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_icons.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// The sizes and colours of the approved picture (owner 2026-12-25, Rules
/// plan/pictures/driver-home/driver-destination-3.png): its px x 402 / 920.
final class DestinationLook {
  DestinationLook._(MoveraTokens k)
    : ink = k.text,
      quiet = k.destQuiet,
      hint = k.destHint,
      clear = k.destClear,
      line = k.destLine,
      chevron = k.destChevron,
      title = MoveraPageText.style(
        20.1,
        color: k.text,
        weight: FontWeight.w700,
        line: 24.4,
        spacing: -.26,
      ),
      underTitle = MoveraPageText.style(12.7, color: k.destQuiet, line: 15.4),
      field = MoveraPageText.style(15.3, color: k.text, line: 20),
      name = MoveraPageText.style(
        15.3,
        color: k.text,
        weight: FontWeight.w500,
        line: 18.6,
        spacing: -.09,
      ),
      address = MoveraPageText.style(12.2, color: k.destQuiet, line: 14.8),
      lead = MoveraPageText.style(
        13.5,
        color: k.text,
        weight: FontWeight.w500,
        line: 16.4,
      ),
      leadText = MoveraPageText.style(11.8, color: k.destQuiet, line: 16.2);

  static final _light = DestinationLook._(MoveraTokens.light);
  static final _dark = DestinationLook._(MoveraTokens.dark);

  /// Dark mode G7: the look of the mode [context] shows (light = today).
  static DestinationLook of(BuildContext context) {
    final k = MoveraTokens.of(context);
    if (identical(k, MoveraTokens.light)) return _light;
    if (identical(k, MoveraTokens.dark)) return _dark;
    return DestinationLook._(k);
  }

  final Color ink, quiet, hint, clear, line, chevron;
  final TextStyle title, underTitle, field, name, address, lead, leadText;

  /// The text cursor: the picture's blue in both modes.
  static const cursor = Color(0xFF048BFF);

  /// From the sheet's edge to the field and the card, and inside them.
  static const side = 16.2, inside = 16.6;

  static const shadow = [
    BoxShadow(color: Color(0x0D1B1C20), offset: Offset(0, 3.5), blurRadius: 11),
  ];
}

/// Opens the page Destination as a sheet: the page behind stays, dimmed as
/// under the on trip sheet. It comes up from the bottom; the handle pulled
/// down, the back button and the phone's back close it.
///
/// It covers the page behind as a full screen does ([CoversScreen]): Home and
/// the ride pause under it, and a new Exclusive offer still closes it.
class DestinationSheetRoute<T> extends PageRoute<T> implements CoversScreen {
  DestinationSheetRoute({required this.builder, required BuildContext context})
    : _top = DriverPageTop.heightOf(context),
      _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  final WidgetBuilder builder;

  /// What the page behind keeps free at its top (the time, "Your position is
  /// old").
  final double _top;
  final bool _still;

  /// The sheet follows the finger, or what the finger left.
  bool _pulled = false;

  static const _quick = 700.0;

  @override
  bool get opaque => false;
  @override
  bool get maintainState => true;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;
  @override
  Color? get barrierColor => Colors.black.withValues(alpha: RideSheet.mapDim);
  @override
  Duration get transitionDuration =>
      _still ? Duration.zero : const Duration(milliseconds: 320);

  void _pull(double share) {
    final motion = controller;
    if (motion == null || !isCurrent) return;
    _pulled = true;
    motion.value -= share;
  }

  /// [speed]: points a second, down is positive.
  void _letGo(BuildContext context, double speed) {
    final motion = controller;
    if (motion == null || !isCurrent) return;
    final down = speed > _quick || (speed > -_quick && motion.value < .6);
    if (down) {
      popOwned(context);
    } else if (_still) {
      motion.value = 1;
      _pulled = false;
    } else {
      motion
          .animateTo(
            1,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
          )
          .whenCompleteOrCancel(() => _pulled = !motion.isCompleted);
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => AnnotatedRegion<SystemUiOverlayStyle>(
    // Light words over the dark part above the sheet.
    value: SystemUiOverlayStyle.light,
    // On the web the map behind would take the touches.
    child: PointerInterceptor(
      child: DriverPageTop.keepFree(
        _top,
        Builder(
          builder: (context) {
            final time = MediaQuery.paddingOf(context).top;
            // 6.5 under the time; on a screen without one the dark part shows.
            final air = _top + time > 13.5 ? 6.5 : 20 - _top - time;
            return Padding(
              padding: EdgeInsets.only(top: time + air),
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: Builder(builder: builder),
              ),
            );
          },
        ),
      ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final open = animation.value;
      final eased = animation.status == AnimationStatus.reverse
          ? Curves.easeInCubic.transform(open)
          : Curves.easeOutCubic.transform(open);
      return FractionalTranslation(
        translation: Offset(0, 1 - (_pulled ? open : eased)),
        child: child,
      );
    },
    child: child,
  );
}

/// The sheet: round top corners, the white head that stays, [child] on the
/// grey under it.
class DestinationSheet extends StatefulWidget {
  const DestinationSheet({
    super.key,
    required this.title,
    required this.underTitle,
    required this.onBack,
    required this.child,
  });

  final String title;
  final String underTitle;
  final VoidCallback onBack;

  /// It scrolls, and ends above the keyboard.
  final Widget child;

  @override
  State<DestinationSheet> createState() => _DestinationSheetState();
}

class _DestinationSheetState extends State<DestinationSheet> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Material(
      key: const ValueKey<String>('destination-sheet'),
      color: MoveraTokens.of(context).destGround,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(15.7)),
      child: RideLetters(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(context),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: keyboard),
                    child: SingleChildScrollView(
                      key: const ValueKey<String>('destination-scroll'),
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(
                        bottom:
                            18 +
                            (keyboard > 0
                                ? 0
                                : MediaQuery.paddingOf(context).bottom),
                      ),
                      child: widget.child,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: RideHeadEdge(scroll: _scroll),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final route = ModalRoute.of(context);
    final sheet = route is DestinationSheetRoute ? route : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: sheet == null
          ? null
          : (drag) => sheet._pull(
              drag.primaryDelta! / math.max(1, this.context.size!.height),
            ),
      onVerticalDragEnd: sheet == null
          ? null
          : (drag) => sheet._letGo(context, drag.primaryVelocity ?? 0),
      onVerticalDragCancel: sheet == null
          ? null
          : () => sheet._letGo(context, 0),
      child: ColoredBox(
        color: MoveraTokens.of(context).surfaceRaised,
        // The head's words stop growing at 1.3, as on the on trip sheet.
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: RideSheetSizes.scalerOf(context)),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  64,
                  26.2,
                  64,
                  17.4,
                ).add(EdgeInsets.only(top: MediaQuery.paddingOf(context).top)),
                child: Center(
                  child: Column(
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: DestinationLook.of(context).title,
                        ),
                      ),
                      const SizedBox(height: 1.8),
                      Text(
                        widget.underTitle,
                        textAlign: TextAlign.center,
                        style: DestinationLook.of(context).underTitle,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 8.7 + MediaQuery.paddingOf(context).top,
                child: Center(
                  child: DecoratedBox(
                    key: const ValueKey<String>('destination-sheet-handle'),
                    decoration: BoxDecoration(
                      color: MoveraTokens.of(context).askGrip,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(2.2),
                      ),
                    ),
                    child: SizedBox(width: 40.2, height: 3.5),
                  ),
                ),
              ),
              // 40 to see, 48 to touch.
              PositionedDirectional(
                start: DestinationLook.side - 3.9,
                top: 21.5 + MediaQuery.paddingOf(context).top,
                child: IconButton(
                  key: const ValueKey<String>('destination-picker-back'),
                  tooltip: tr.back,
                  onPressed: widget.onBack,
                  style: IconButton.styleFrom(
                    backgroundColor: MoveraTokens.of(context).greyButton,
                    fixedSize: const Size.square(40.2),
                    minimumSize: const Size.square(40.2),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                  ),
                  icon: DestinationIcon.back.draw(18.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
