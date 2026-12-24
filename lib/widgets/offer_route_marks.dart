import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/widgets/route_mark_pins.dart';

/// The marks of an offer's route on the Home map (owner 24 Dec, wres3,
/// wexc-final and wrad12): a green dot with a white ring at the pickup with
/// a small green pill right of it, a black rounded square with a white edge
/// at the drop-off under a small black pill, and a small white dot with a
/// black ring on the road for each stop, without a pill.
///
/// The pills say only the value ("4 min": the drive there, "19 min": the
/// trip itself; clock times for a reservation). The words "Pickup" and
/// "Drop-off" are in each marker's spoken title.
class OfferRouteMarks {
  const OfferRouteMarks._();

  static String get pickupTitle => tr.pickup;
  static String get dropoffTitle => tr.dropOff;

  /// Movera green of the offer sheets (the orb's ring and glow).
  static const Color green = Color(0xFF5FB87D);

  // The approved drawing has 3 pixels a point.
  static const Color pickupColor = Color(0xFF2F8F55);
  static const Color dropoffColor = Color(0xFF1B1C20);

  /// The pickup dot's radius, its white ring included.
  static const double _dot = 30.5 / 3;

  /// Half the drop-off square, its white edge included.
  static const double _square = 28.5 / 3;
  static const double _edge = 3;
  static const double _pillHeight = 80 / 3;
  static const double _pillSide = 10;

  /// From the pickup's centre to its pill, and how much lower it hangs.
  static const double _pillRight = 40 / 3;
  static const double _pillLower = 5 / 3;

  /// From the drop-off's centre up to its pill.
  static const double _pillAbove = 38 / 3;

  /// Room for the pill's shadow: aside, above and below.
  static const double _aside = 6;
  static const double _over = 4;
  static const double _under = 8;

  /// The stop dot's diameter and ring, in logical pixels: smaller than
  /// the pickup and drop-off marks.
  static const double stopSize = 38 / 3;
  static const double _stopRing = 3;
  static const double _stopMargin = 2; // room for the shadow
  static const Color stopRing = dropoffColor;
  static const double _ratio = 3;

  /// "7 min": never "0 min".
  static String minutes(int value) => '${math.max(1, value)} min';

  static String titleOf(RouteMarkKind kind) =>
      kind == RouteMarkKind.pickup ? pickupTitle : dropoffTitle;

  /// What a screen reader says of a pin: "Pickup 4 min".
  static String spoken(RouteMarkKind kind, String value) =>
      '${titleOf(kind)} $value';

  static TextPainter _words(String value) => TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        color: Colors.white,
        fontSize: 40 / 3,
        height: 1.2,
        fontWeight: FontWeight.w600,
        // ignore: invalid_use_of_visible_for_testing_member
        fontFamily: RouteMarkPins.debugFontFamily,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// The mark's centre inside its picture, and the pill's place there.
  static ({Size size, Offset centre, Rect pill}) _place(
    RouteMarkKind kind,
    TextPainter words,
  ) {
    final width = math.max(_pillHeight, words.width + _pillSide * 2);
    if (kind == RouteMarkKind.pickup) {
      const centre = Offset(_dot + 2, _over + _pillHeight / 2 - _pillLower);
      final pill = Rect.fromLTWH(
        centre.dx + _pillRight,
        _over,
        width,
        _pillHeight,
      );
      return (
        size: Size(pill.right + _aside, pill.bottom + _under),
        centre: centre,
        pill: pill,
      );
    }
    final pill = Rect.fromLTWH(_aside, _over, width, _pillHeight);
    final centre = Offset(pill.center.dx, pill.bottom + _pillAbove);
    return (
      size: Size(width + _aside * 2, centre.dy + _square + 2),
      centre: centre,
      pill: pill,
    );
  }

  /// Logical size of the pickup or drop-off pin showing [value].
  static Size pinSize(RouteMarkKind kind, String value) {
    final words = _words(value);
    final size = _place(kind, words).size;
    words.dispose();
    return size;
  }

  /// The mark's centre inside the pin, as a marker anchor.
  static Offset pinAnchor(RouteMarkKind kind, String value) {
    final words = _words(value);
    final (:size, :centre, pill: _) = _place(kind, words);
    words.dispose();
    return Offset(centre.dx / size.width, centre.dy / size.height);
  }

  /// The mark of [kind] with its pill saying [value], from the corner.
  static void paintPin(Canvas canvas, RouteMarkKind kind, String value) {
    final words = _words(value);
    final (size: _, :centre, :pill) = _place(kind, words);
    final colour = kind == RouteMarkKind.pickup ? pickupColor : dropoffColor;
    final shape = RRect.fromRectAndRadius(
      pill,
      const Radius.circular(_pillHeight / 2),
    );
    canvas
      ..drawRRect(
        shape.shift(const Offset(0, 2)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.2)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
      )
      ..drawRRect(shape, Paint()..color = colour);
    words
      ..paint(canvas, pill.center - Offset(words.width / 2, words.height / 2))
      ..dispose();
    final white = Paint()..color = Colors.white;
    final fill = Paint()..color = colour;
    if (kind == RouteMarkKind.pickup) {
      canvas
        ..drawCircle(centre, _dot, white)
        ..drawCircle(centre, _dot - _edge, fill);
      return;
    }
    RRect square(double half, double corner) => RRect.fromRectAndRadius(
      Rect.fromCircle(center: centre, radius: half),
      Radius.circular(corner),
    );
    canvas
      ..drawRRect(square(_square, 14.5 / 3), white)
      ..drawRRect(square(_square - _edge, 5.5 / 3), fill);
  }

  /// Logical size of the stop bitmap (the circle plus its shadow room).
  static const Size stopBitmapSize = Size(
    stopSize + _stopMargin * 2,
    stopSize + _stopMargin * 2,
  );

  /// The stop circle centred on [center].
  static void paintStop(Canvas canvas, Offset center) {
    const r = stopSize / 2;
    canvas
      ..drawCircle(
        center.translate(0, 0.6),
        r,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.25)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 1.2),
      )
      ..drawCircle(center, r, Paint()..color = stopRing)
      ..drawCircle(center, r - _stopRing, Paint()..color = Colors.white);
  }

  static final Map<String, BitmapDescriptor> _cache = {};

  /// Clears the bitmap cache (tests painting with another font).
  @visibleForTesting
  static void debugClearCache() {
    _cache.clear();
    RouteMarkPins.debugClearCache();
  }

  /// The pickup or drop-off pin with [value]; cached once painted. A
  /// painting still under way is never shared: if its owner goes away
  /// first (a test ending, a closed zone) a shared future could never
  /// complete, and every later pin would wait on it forever.
  static Future<BitmapDescriptor> pin(RouteMarkKind kind, String value) async {
    final key = '${kind.name}|$value';
    final painted = _cache[key];
    if (painted != null) return painted;
    return _cache[key] = await _bitmap(
      pinSize(kind, value),
      (canvas) => paintPin(canvas, kind, value),
    );
  }

  /// The stop circle's bitmap; cached once painted, like [pin].
  static Future<BitmapDescriptor> stop() async {
    const key = 'stop';
    final painted = _cache[key];
    if (painted != null) return painted;
    return _cache[key] = await _bitmap(
      stopBitmapSize,
      (canvas) => paintStop(canvas, stopBitmapSize.center(Offset.zero)),
    );
  }

  static Future<BitmapDescriptor> _bitmap(
    Size size,
    void Function(Canvas canvas) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder)..scale(_ratio));
    final image = await recorder.endRecording().toImage(
      (size.width * _ratio).ceil(),
      (size.height * _ratio).ceil(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      return BitmapDescriptor.defaultMarker;
    }
    return RouteMarkPins.bitmapOf(data.buffer.asUint8List(), size);
  }

  /// The markers: `radar_pickup` and `radar_dropoff` with their values
  /// (in words as each marker's title), and `radar_stop_<i>` on each stop.
  static Future<Set<Marker>> markers({
    required LatLng pickup,
    required LatLng dropoff,
    required String pickupValue,
    required String dropoffValue,
    List<LatLng> stops = const <LatLng>[],
  }) async {
    final icons = await Future.wait([
      pin(RouteMarkKind.pickup, pickupValue),
      pin(RouteMarkKind.dropoff, dropoffValue),
      if (stops.isNotEmpty) stop(),
    ]);
    return {
      for (var i = 0; i < stops.length; i++)
        Marker(
          markerId: MarkerId('radar_stop_$i'),
          position: stops[i],
          infoWindow: InfoWindow(title: tr.stopNumber(i + 1)),
          icon: icons[2],
          anchor: const Offset(0.5, 0.5),
          consumeTapEvents: true,
          zIndexInt: 13,
        ),
      Marker(
        markerId: const MarkerId('radar_pickup'),
        position: pickup,
        infoWindow: InfoWindow(
          title: spoken(RouteMarkKind.pickup, pickupValue),
        ),
        icon: icons[0],
        anchor: pinAnchor(RouteMarkKind.pickup, pickupValue),
        consumeTapEvents: true,
        zIndexInt: 14,
      ),
      Marker(
        markerId: const MarkerId('radar_dropoff'),
        position: dropoff,
        infoWindow: InfoWindow(
          title: spoken(RouteMarkKind.dropoff, dropoffValue),
        ),
        icon: icons[1],
        anchor: pinAnchor(RouteMarkKind.dropoff, dropoffValue),
        consumeTapEvents: true,
        zIndexInt: 14,
      ),
    };
  }
}
