import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_hold_button.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_head.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';

/// One button that rolls up and down like a wheel: cancel (red, only the
/// word), the menu and the destination, with three dots under it. A touch
/// opens the one that shows. It starts at cancel; a new key starts it
/// again. Screen readers get the three as actions; a keyboard rolls it with
/// the arrows.
class RideRollButton extends StatefulWidget {
  const RideRollButton({
    super.key,
    required this.cancelLabel,
    required this.onCancel,
    required this.onMenu,
    required this.onDestination,
  });

  final String cancelLabel;
  final VoidCallback onCancel, onMenu, onDestination;

  static const width = 101.0;

  @override
  State<RideRollButton> createState() => _RideRollButtonState();
}

class _RideRollButtonState extends State<RideRollButton>
    with SingleTickerProviderStateMixin {
  /// How far it is rolled, in faces; it goes on past the last one.
  late final AnimationController _roll = AnimationController.unbounded(
    vsync: this,
  );

  double _from = 0;

  int get _face => _roll.value.round() % 3;

  void _open() => switch (_face) {
    0 => widget.onCancel(),
    1 => widget.onMenu(),
    _ => widget.onDestination(),
  };

  void _rollTo(double face) {
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _roll.value = face);
    } else {
      _roll.animateTo(
        face,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
    HapticFeedback.selectionClick();
  }

  void _end(DragEndDetails details) {
    final speed = -(details.primaryVelocity ?? 0) / RideSheet.buttonHeight;
    final now = _roll.value;
    // A quick push, or a third of the way, rolls on.
    final on = speed.abs() > 3 ? speed : now - _from;
    _rollTo(
      speed.abs() <= 3 && (now - _from).abs() < .3
          ? _from
          : on > 0
          ? now.ceilToDouble()
          : now.floorToDouble(),
    );
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _roll,
    builder: (context, _) {
      final names = [widget.cancelLabel, tr.menu, tr.destination];
      return Semantics(
        button: true,
        label: names[_face],
        excludeSemantics: true,
        onTap: _open,
        customSemanticsActions: {
          CustomSemanticsAction(label: names[0]): widget.onCancel,
          CustomSemanticsAction(label: names[1]): widget.onMenu,
          CustomSemanticsAction(label: names[2]): widget.onDestination,
        },
        child: FocusableActionDetector(
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
              TraversalDirection.up,
            ),
            SingleActivator(LogicalKeyboardKey.arrowDown):
                DirectionalFocusIntent(TraversalDirection.down),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _open();
                return null;
              },
            ),
            DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
              onInvoke: (intent) {
                final up = intent.direction == TraversalDirection.up;
                _rollTo(_roll.value.roundToDouble() + (up ? 1 : -1));
                return null;
              },
            ),
          },
          child: SizedBox(
            width: RideRollButton.width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTap: _open,
                  dragStartBehavior: DragStartBehavior.down,
                  onVerticalDragStart: (_) {
                    _roll.stop();
                    _from = _roll.value.roundToDouble();
                  },
                  onVerticalDragUpdate: (d) =>
                      _roll.value -= d.primaryDelta! / RideSheet.buttonHeight,
                  onVerticalDragEnd: _end,
                  onVerticalDragCancel: () =>
                      _rollTo(_roll.value.roundToDouble()),
                  child: SizedBox(
                    key: const ValueKey<String>('ride-roll-button'),
                    height: RideSheet.buttonHeight,
                    width: RideRollButton.width,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(25),
                      child: ColoredBox(
                        color: const Color(0xFF39434F),
                        child: Stack(
                          fit: StackFit.expand,
                          children: _faces(names),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(
                          color: i == _face
                              ? MoveraTokens.of(context).rideMessageIcon
                              : MoveraTokens.of(context).rollDotOff,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _faces(List<String> names) {
    final shown = <(double, Widget)>[];
    for (var i = 0; i < 3; i++) {
      // -1.5 to 1.5: how many faces away this one is.
      final away = (i - _roll.value + 1.5) % 3 - 1.5;
      if (away.abs() >= .999) continue;
      final turn = -away * math.pi / 2;
      shown.add((
        away.abs(),
        Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, -1 / 260)
            ..translateByDouble(0, 0, -25, 1)
            ..rotateX(turn)
            ..translateByDouble(0, 0, 25, 1),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withValues(alpha: .35 * away.abs()),
              BlendMode.srcATop,
            ),
            child: _paint(i, names[i]),
          ),
        ),
      ));
    }
    shown.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, face) in shown) face];
  }

  Widget _paint(int face, String name) => ColoredBox(
    color: const [RideSheet.red, RideSheet.slate, RideSheet.teal][face],
    child: Center(
      child: face == 0
          ? RideButtonLabel(name)
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    face == 1
                        ? const RideMenuLines(color: Colors.white, size: 18)
                        : const Icon(
                            Icons.search_rounded,
                            size: 19,
                            color: Colors.white,
                          ),
                    const SizedBox(height: 1),
                    Text(
                      name,
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.4),
                      style: RideSheet.label.copyWith(
                        fontSize: 12,
                        height: 14 / 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}

/// The red button alone, where there is no wheel: over an on-trip offer.
class RideRedButton extends StatelessWidget {
  const RideRedButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: RideSheet.red,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: RideRollButton.width,
          height: RideSheet.buttonHeight,
          child: Center(child: RideButtonLabel(label)),
        ),
      ),
    ),
  );
}
