import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';

enum RidePin { pickup, stop, dropoff }

/// The way left: the car, a dotted line and every point still to come, in
/// order, with the number of stops over it. Mirrored right-to-left.
class RideSheetLine extends StatelessWidget {
  const RideSheetLine({super.key, required this.pins});

  final List<RidePin> pins;

  @override
  Widget build(BuildContext context) {
    final stops = pins.where((p) => p == RidePin.stop).length;
    final words = tr.rideSheetStops(stops);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    // A pin in the middle of the line needs its room under the words.
    final gap = pins.length > 1 ? 13.0 : 0.0;
    final top = 18 * scale + gap - 4;
    return Semantics(
      label: words,
      excludeSemantics: true,
      child: SizedBox(
        height: top + 29,
        child: LayoutBuilder(
          builder: (context, box) {
            final last = box.maxWidth - 42;
            final step = (last - 20) / math.max(1, pins.length);
            final places = [
              for (var i = 0; i < pins.length; i++)
                last - (pins.length - 1 - i) * step,
            ];
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: Text(
                    words,
                    key: const ValueKey<String>('ride-sheet-stops'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: MoveraTokens.of(context).rideText,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 18 / 13,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: 24,
                  top: top + 4,
                  child: Transform.flip(
                    flipX: rtl,
                    child: RideSheet.picture(RideSheet.car, 22),
                  ),
                ),
                for (final (i, pin) in pins.indexed) ...[
                  PositionedDirectional(
                    start: i == 0 ? 54 : places[i - 1] + 30,
                    width: math.max(
                      0,
                      places[i] - 6 - (i == 0 ? 54 : places[i - 1] + 30),
                    ),
                    top: top + 13,
                    height: 4,
                    child: CustomPaint(
                      painter: _Dots(MoveraTokens.of(context).rideRoute),
                    ),
                  ),
                  PositionedDirectional(
                    start: places[i] + 2,
                    top: top,
                    child: KeyedSubtree(
                      key: ValueKey<String>('ride-pin-$i-${pin.name}'),
                      child: RideSheet.picture(switch (pin) {
                        RidePin.pickup => RideSheet.pinPickup,
                        RidePin.stop => RideSheet.pinStop,
                        RidePin.dropoff => RideSheet.pinDropoff,
                      }, 29),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Dots extends CustomPainter {
  const _Dots(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = colour;
    for (var x = 2.0; x <= size.width - 2; x += 7.4) {
      canvas.drawCircle(Offset(x, size.height / 2), 1.7, ink);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.colour != colour;
}
