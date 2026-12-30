import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// Owner 2026-12-23 (decision 319): the ride sheet. Sizes and colours as in
/// the approved pictures (402 wide, the phone's bottom edge 34 high).
abstract final class RideSheet {
  // Dark mode G2: ink, text, quiet, the grey of the upper part and the
  // round buttons, the pale blue pill and its words are MoveraTokens
  // (rideInk, rideText, rideQuiet, greyButton, ridePale, rideBlueText).
  // The blue, red, slate, teal and green buttons with white words and the
  // dots are the same in both modes. These four consts are the light
  // values, for sheets not yet on the tokens.
  static const ink = Color(0xFF1B1D21);
  static const text = Color(0xFF4A4D53);
  static const quiet = Color(0xFF6A7079);
  static const grey = Color(0xFFEFF0F5);
  static const blue = Color(0xFF058CFF);
  static const red = Color(0xFFFF4848);
  static const slate = Color(0xFF465F78);
  static const teal = Color(0xFF0F86A8);
  static const green = Color(0xFF2FB35C);
  static const dotOn = Color(0xFF35A86B);
  static const dotOff = Color(0xFFE8402A);

  static const corner = 12.0;

  /// How dark the map and the words of the black top are behind the sheet.
  static const mapDim = .64, topDim = .58;

  /// The buttons of the lower part.
  static const buttonHeight = 50.0;

  static const _icons = 'assets/icons/ride_sheet';
  static const call = '$_icons/call.png',
      message = '$_icons/message.png',
      shield = '$_icons/shield.png',
      radar = '$_icons/radar.png',
      car = '$_icons/car.png',
      pinPickup = '$_icons/pin_pickup.png',
      pinStop = '$_icons/pin_stop.png',
      pinDropoff = '$_icons/pin_dropoff.png';
  static const cash = 'assets/icons/ride_top/cash.png',
      paidInApp = 'assets/icons/ride_top/card_paid.png';

  /// One step bolder than drawn: white on this blue and red is only then
  /// readable enough for the app's own contrast check.
  static const label = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.25,
    letterSpacing: 0,
  );

  static Widget picture(String asset, double height, {double opacity = 1}) =>
      Image.asset(
        asset,
        height: height,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        opacity: opacity == 1 ? null : AlwaysStoppedAnimation(opacity),
      );
}

/// The letters of the approved pictures (Inter, as on the driver's other
/// new pages) for everything in [child]. The ride's black top keeps its own.
class RideLetters extends StatelessWidget {
  const RideLetters({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: MoveraPageText.family),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontFamily: MoveraPageText.family),
        child: child,
      ),
    );
  }
}

/// The sheet's heights. The head keeps its size with large text up to 1.3
/// (as the black top); the rest of the sheet grows with the text.
@immutable
class RideSheetSizes {
  RideSheetSizes(BuildContext context)
    : safeBottom = MediaQuery.paddingOf(context).bottom,
      textScale = scalerOf(context).scale(10) / 10;

  final double safeBottom;
  final double textScale;

  static TextScaler scalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  /// The small sheet: 130 with the phone's bottom edge.
  double get small => 20 + 84 * textScale - 8 + math.max(safeBottom, 16);

  /// The white head of the open sheet: 96.
  double get head => 34 + 62 * textScale;

  /// The lower part, with the buttons: 100 with the phone's bottom edge.
  double get foot => 66 + math.max(safeBottom, 10);

  /// Until the content is laid out once.
  double get openGuess => head + 287 + foot;
  double get pulledGuess => head + 360 + foot;

  /// How far the sheet is open: 0 small, 1 a little (29) before it is
  /// open. The dark map, the lower part and the words follow this.
  double openness(double height, double open) {
    final way = open - 29 - small;
    return way <= 0 ? (height > small ? 1 : 0) : (height - small) / way;
  }
}

/// Where the sheet goes when the finger lets go.
abstract final class RideSheetRest {
  static const flick = 240.0;

  /// [open]: the position where it is open; 1 is pulled higher.
  static double target({
    required double start,
    required double position,
    required double velocity,
    required double open,
  }) {
    if (velocity < -flick) return position < open - .03 ? open : 1;
    if (velocity > flick) {
      return start > open + .03 && position > open * .8 ? open : 0;
    }
    if (position >= open) return position > (open + 1) / 2 ? 1 : open;
    // From below a small push opens it; from above it comes back until it
    // is far down.
    final edge = start < .03 ? .12 : .6;
    return position > open * edge ? open : 0;
  }

  /// The soft way back at both ends, measured in the approved film.
  static const spring = SpringDescription(
    mass: 1,
    stiffness: 123.25,
    damping: 13,
  );

  /// How far the sheet follows a finger past its highest place.
  static double stretch(double over) =>
      over <= 0 ? 0 : 44 * (1 - math.exp(-over / 44));
}

/// A postal address in one short line: "Klockarvägen 37, Södertälje".
String shortRideAddress(String address) {
  final parts = [
    for (final p in address.split(','))
      if (p.trim().isNotEmpty) p.trim(),
  ];
  if (parts.length < 2) return address.trim();
  final area = parts[1].replaceFirst(RegExp(r'^\d[\d ]*(?=\D)'), '').trim();
  return area.isEmpty ? parts.first : '${parts.first}, $area';
}
