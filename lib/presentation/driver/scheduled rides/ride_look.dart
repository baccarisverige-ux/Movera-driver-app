import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/core/scheduled/smart_gap.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/route_mark_pins.dart';

// The small parts of Scheduled rides in the approved pictures wsch3 (list)
// and wsd1 (details): pins, the pickup / drop-off line, the airport pill,
// the car and the status pill. Sizes are the pictures' px / 3.069.

const rideGreen = Color(0xFF2FB45C);
const rideRed = Color(0xFFE8493F);
const rideLine = MoveraPageColors.blue;
const _pillGreen = Color(0xFFDDF1E5);
const _pillGreenText = Color(0xFF256B41);

/// Where a ride goes to or comes from, when it is an airport ride.
enum AirportWay { to, from }

/// Only what the ride's data already says: it is an airport ride and exactly
/// one of its two addresses names the airport. Both, or none by name: null
/// (nothing is guessed).
AirportWay? airportWayOf(ReservationRequestPreview? ride) {
  if (ride == null) return null;
  if (SmartGap.kindOf(ride, ScheduledRideRules.current) !=
      ScheduledRideKind.airport) {
    return null;
  }
  final airport = RegExp(
    r'airport|arlanda|flygplats|aéroport|aeroport',
    caseSensitive: false,
  );
  final from = airport.hasMatch(ride.pickupAddress);
  final to = airport.hasMatch(ride.dropoffAddress);
  if (from == to) return null;
  return to ? AirportWay.to : AirportWay.from;
}

/// The black "To airport" / "From airport" pill on the map.
class AirportPill extends StatelessWidget {
  const AirportPill(this.way, {super.key});

  final AirportWay way;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey<String>('scheduled-airport-${way.name}'),
    constraints: const BoxConstraints(minHeight: 23.5),
    padding: const EdgeInsets.fromLTRB(7.2, 2, 9.1, 2),
    decoration: BoxDecoration(
      color: MoveraPageColors.ink,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          'assets/icons/airport_plane.svg',
          width: 13,
          height: 13,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 3.9),
        Flexible(
          child: KeepWordsText(
            way == AirportWay.to ? tr.schedToAirport : tr.schedFromAirport,
            style: MoveraPageText.style(
              12.7,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The house of "Favourite areas".
class HouseIcon extends StatelessWidget {
  const HouseIcon({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/solar/linear/home-2.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: const ColorFilter.mode(
      MoveraPageColors.thinIcon,
      BlendMode.srcIn,
    ),
  );
}

/// The light green pill: "+40 kr", "Available", "Accepted".
class RidePill extends StatelessWidget {
  const RidePill(this.text, {super.key, this.icon, this.grey = false});

  final String text;
  final Widget? icon;
  final bool grey;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7.2),
    decoration: BoxDecoration(
      color: grey ? const Color(0xFFEEF0F4) : _pillGreen,
      borderRadius: BorderRadius.circular(9.1),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: 4)],
        Flexible(
          child: KeepWordsText(
            text,
            style: MoveraPageText.style(
              12.4,
              weight: FontWeight.w600,
              color: grey ? MoveraPageColors.ink : _pillGreenText,
              line: 17.6,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The green dot, the dotted line and the red square beside the two
/// addresses. [edge]: from the top to the dot and from the bottom to the
/// square, at text 1.0.
class RideRail extends StatelessWidget {
  const RideRail({
    super.key,
    required this.child,
    required this.edge,
    this.gap = 8.5,
    this.dot = 7.8,
  });

  final Widget child;
  final double edge;
  final double gap;
  final double dot;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RailPainter(
      edge: MediaQuery.textScalerOf(context).scale(edge),
      dot: dot,
      rtl: Directionality.of(context) == TextDirection.rtl,
    ),
    child: Padding(
      padding: EdgeInsetsDirectional.only(start: 8.5 + gap),
      child: child,
    ),
  );
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.edge,
    required this.dot,
    required this.rtl,
  });

  final double edge;
  final double dot;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final x = rtl ? size.width - 4.25 : 4.25;
    final top = Offset(x, edge);
    final bottom = Offset(x, size.height - edge);
    canvas
      ..drawCircle(top, dot / 2, Paint()..color = rideGreen)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: bottom, width: dot - .6, height: dot - .6),
          const Radius.circular(2),
        ),
        Paint()..color = rideRed,
      );
    final dots = Paint()..color = const Color(0xFFC4C8D0);
    for (var y = top.dy + dot / 2 + 3.3; y < bottom.dy - dot / 2 - 2; y += 4) {
      canvas.drawCircle(Offset(x, y), .85, dots);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.edge != edge || old.dot != dot || old.rtl != rtl;
}

/// Our own car beside the ride type: a van for the types that need one, else
/// the sedan (dark for Premium). The type is in the words beside it.
class RideCar extends StatelessWidget {
  const RideCar(this.category, {super.key, required this.width});

  final String category;
  final double width;

  @override
  Widget build(BuildContext context) {
    final type = category.trim().toLowerCase();
    final van = RegExp(
      r'\b(xl|van|wheelchair|transport|courier)\b',
    ).hasMatch(type);
    final dark = type == 'premium';
    return ExcludeSemantics(
      child: Image.asset(
        van
            ? 'assets/images/cars/car_van.webp'
            : 'assets/images/cars/car_sedan.webp',
        width: width,
        fit: BoxFit.contain,
        color: dark ? const Color(0xFF7C7E84) : null,
        colorBlendMode: dark ? BlendMode.modulate : null,
      ),
    );
  }
}

/// The map pins of the pictures: green pickup, red drop-off, white edge and
/// a white dot; the tip is on the point.
abstract final class RidePins {
  /// Of the pin at scale 1 (the list); the details map draws it 1.2 larger.
  static const Size size = Size(22, 30);
  static const Offset anchor = Offset(.5, .97);
  static const double mapScale = 1.2;

  static void paint(Canvas canvas, Offset tip, RouteMarkKind kind) {
    canvas
      ..save()
      ..translate(tip.dx, tip.dy)
      ..scale(1 / 3.069);
    final drop = Path()
      ..cubicTo(-22, -26, -30, -40, -30, -56)
      ..arcToPoint(const Offset(30, -56), radius: const Radius.circular(30))
      ..cubicTo(30, -40, 22, -26, 0, 0)
      ..close();
    canvas
      ..drawPath(
        drop,
        Paint()
          ..color = switch (kind) {
            RouteMarkKind.pickup => rideGreen,
            RouteMarkKind.dropoff => rideRed,
            RouteMarkKind.stop => MoveraPageColors.icon,
          },
      )
      ..drawPath(
        drop,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 5,
      )
      ..drawCircle(const Offset(0, -56), 11, Paint()..color = Colors.white)
      ..restore();
  }

  static final Map<RouteMarkKind, BitmapDescriptor> _pins = {};

  /// The pin as a marker of the real map (painted once).
  static Future<BitmapDescriptor> marker(RouteMarkKind kind) async {
    if (_pins[kind] case final kept?) return kept;
    const ratio = 3.0;
    final shown = size * mapScale;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio * mapScale);
    paint(
      canvas,
      Offset(size.width * anchor.dx, size.height * anchor.dy),
      kind,
    );
    final image = await recorder.endRecording().toImage(
      (shown.width * ratio).ceil(),
      (shown.height * ratio).ceil(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return BitmapDescriptor.defaultMarker;
    return _pins[kind] = RouteMarkPins.bitmapOf(
      data.buffer.asUint8List(),
      shown,
    );
  }

  /// The route on a drawn map: blue with a white edge.
  static void paintRoute(Canvas canvas, Path path) {
    for (final (color, width) in [(Colors.white, 5.5), (rideLine, 3.6)]) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width,
      );
    }
  }
}

/// The round white "open the map" button. Only drawn: the whole map opens.
class OpenMapMark extends StatelessWidget {
  const OpenMapMark({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Color(0x33283750),
          offset: Offset(0, 1.3),
          blurRadius: 5.2,
        ),
      ],
    ),
    child: SizedBox.square(
      dimension: 36.5,
      child: CustomPaint(painter: _OpenPainter()),
    ),
  );
}

class _OpenPainter extends CustomPainter {
  const _OpenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = MoveraPageColors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.75;
    for (final way in [1.0, -1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(1.4 * way, -1.4 * way)
          ..lineTo(6.4 * way, -6.4 * way)
          ..moveTo(1.8 * way, -6.4 * way)
          ..lineTo(6.4 * way, -6.4 * way)
          ..lineTo(6.4 * way, -1.8 * way),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_OpenPainter old) => false;
}
