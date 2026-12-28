import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'web_map_bitmap.dart';

/// How the own position arrow goes to the map for one camera: its picture
/// (rotation on screen and tilt, both rounded to a bucket), whether it is a
/// flat marker, and the marker rotation.
@immutable
class PositionArrowView {
  const PositionArrowView._({
    required this.flat,
    required this.rotation,
    required this.tilt,
    required this.markerRotation,
  });

  /// True on a map seen from above: one picture pointing up, laid flat on
  /// the map and turned to the compass heading, so Maps turns it with the
  /// map's bearing on the same frame.
  final bool flat;

  /// The picture's rotation on the screen (degrees, clockwise), baked in.
  final double rotation;

  /// The camera tilt the picture is drawn for (degrees).
  final double tilt;

  /// The marker's own rotation: the heading when [flat], else 0.
  final double markerRotation;

  /// The cache key of the picture.
  String get key => '${rotation.round()}/${tilt.round()}';

  @override
  bool operator ==(Object other) =>
      other is PositionArrowView &&
      other.flat == flat &&
      other.rotation == rotation &&
      other.tilt == tilt &&
      other.markerRotation == markerRotation;

  @override
  int get hashCode => Object.hash(flat, rotation, tilt, markerRotation);
}

/// The driver's own position on every driver map (Home, going to pickup,
/// on trip): the owner's own navigation arrow (2026-12-24, Rules
/// plan/pictures/driver-waze-style/nav-arrow-clean.png), traced from his
/// picture; before it the arrow of plan/driver-pin/SPEC.md.
///
/// - A rounded arrowhead with a notch at its back, all corners rounded,
///   light blue from [fillTip] to [fillBack], a white edge, one thin light
///   grey side under it and a soft dark shadow (owner 26 Dec, Rules
///   plan/pictures/driver-home-top/APPROVED-driver-home.png).
/// - About 17 x 20 pt on a map seen from above, drawn at the device pixel
///   ratio. Owner (2026-10-31, "same in all zoom steps"): ONE screen size
///   at every zoom and every tilt.
/// - On a tilted map it lies on the road in perspective, scaled so its
///   longest extent on screen stays [longSide] ([footprintScale]).
/// - It points along the driver's heading, and keeps pointing there when
///   the map turns ([view]).
/// - Under it, a flat see-through grey halo of [haloRadius] points on
///   screen at every zoom ([haloRadiusMeters]); no border, no pulse.
///
/// Phones get a bitmap per (rotation, tilt) bucket; web/driver_map_camera.js
/// draws the same geometry as native Maps symbols ([webCameraTag]); keep the
/// numbers in step.
class MoveraVehicleMarker {
  const MoveraVehicleMarker._();

  /// Web: the marker title by which web/driver_map_camera.js knows the own
  /// car (and draws its arrow and halo); it strips the title and the raster
  /// icon, so neither is ever shown.
  static const String webCameraTag = 'Driver camera vehicle';

  /// The own car's marker title: [webCameraTag] on the web (driver group
  /// 3: a translated title made the web map show the car's raster picture
  /// in a broken image box), "Your car" elsewhere.
  static String get ownTitle => kIsWeb ? webCameraTag : tr.mapYourCar;

  // ---- Colours (SPEC) ----

  /// The arrow's face, from its tip to its back (owner 26 Dec).
  static const Color fillTip = Color(0xFF70C8FA);
  static const Color fillBack = Color(0xFF4EB2F2);

  /// The white edge.
  static const Color outline = Color(0xFFFFFFFF);

  /// The thin side under it, from the arrow's top to its foot.
  static const Color sideTop = Color(0xFFCDD4DE);
  static const Color sideFoot = Color(0xFFB2BBC8);

  /// The soft dark shadow, 24 %.
  static const Color shadow = Color(0x3D1E2636);

  /// The accuracy halo: grey-blue at 35 % (reads #CBD6DC on a light map).
  static const Color halo = Color(0xFF7797A8);
  static const double haloOpacity = .35;

  // ---- Sizes (points) ----

  /// The white edge's width outside the face.
  static const double outlineWidth = 1.7;

  /// How far the thin grey side stands out under the arrow.
  static const double sideHeight = .9;

  /// The shadow: this far under the arrow, this soft.
  static const double shadowDrop = 1.1;
  static const double shadowSigma = 1.6;

  /// The picture's square box; the arrow's centre is the box's centre (the
  /// marker's anchor), with room for the largest tilted arrow and shadow.
  static const double box = 64;

  /// The marker anchor: the arrow's centre.
  static const Offset anchor = Offset(.5, .5);

  /// The halo's radius on screen (points), the same at every zoom (owner
  /// 2026-10-31: "same in all zoom steps").
  static const double haloRadius = 60;

  /// The steepest driver map tilt (DriverCameraPolicy.maxTilt).
  static const double maxTilt = 67.5;

  /// A map tilted less than this is drawn as seen from above.
  static const double flatTilt = 1;

  /// Rotation and tilt buckets of the phone bitmaps (degrees).
  static const double rotationStep = 2;
  static const double tiltStep = 3;

  // The arrowhead pointing up, centred on (0, 0), before rounding: tip,
  // right wing, back notch, left wing (points): the owner's own arrow of
  // 24 Dec at 0.72 of its size. With the white edge about 17 x 20 pt.
  static const double _size = .72;
  static const List<Offset> _raw = [
    Offset(0, -12.93 * _size),
    Offset(10.73 * _size, 12.16 * _size),
    Offset(0, 7.5 * _size),
    Offset(-10.73 * _size, 12.16 * _size),
  ];
  static const List<bool> _convex = [true, true, false, true];
  static const double _cornerRadius = 1.21 * _size;
  static const double _notchRadius = 4.1 * _size;

  /// The face's colour runs over the arrow's length, this far each way.
  static const double faceReach = 11 * _size;

  /// The arrow's longest extent on screen (points, outline included): the
  /// same at every zoom, tilt and rotation (owner: "same in all zoom
  /// steps").
  static final double longSide = _diameter(outlinePoints(outlineWidth));

  /// How much the arrow is scaled on the road so that, seen at [tilt] and
  /// turned [rotation] degrees, its longest extent on screen is
  /// [longSide]: a tilted arrow lies in perspective but never grows or
  /// shrinks.
  static double footprintScale({
    required double rotation,
    required double tilt,
  }) {
    if (tilt < flatTilt) return 1;
    final seen = _diameter([
      for (final p in outlinePoints(outlineWidth))
        project(p, rotation: rotation, tilt: tilt),
    ]);
    return seen > 0 ? longSide / seen : 1;
  }

  static double _diameter(List<Offset> points) {
    var most = 0.0;
    for (var i = 0; i < points.length; i++) {
      for (var j = i + 1; j < points.length; j++) {
        most = math.max(most, (points[i] - points[j]).distance);
      }
    }
    return most;
  }

  /// The arrow's outline, pointing up and centred on (0, 0), grown by
  /// [offset] points (negative: shrunk), its corners rounded.
  static List<Offset> outlinePoints(double offset, {int arcSteps = 6}) {
    final grown = _offsetPolygon(_raw, offset);
    final points = <Offset>[];
    for (var i = 0; i < grown.length; i++) {
      final radius = _convex[i]
          ? _cornerRadius + offset
          : math.max(_notchRadius - offset, .05);
      points.addAll(
        _fillet(
          grown[(i - 1 + grown.length) % grown.length],
          grown[i],
          grown[(i + 1) % grown.length],
          math.max(radius, .05),
          arcSteps,
        ),
      );
    }
    return points;
  }

  /// [point] of the arrow (pointing up, centred on (0, 0)) on screen, with
  /// the arrow turned [rotation] degrees clockwise and scaled by [scale],
  /// lying on a map tilted [tilt] degrees.
  static Offset project(
    Offset point, {
    required double rotation,
    required double tilt,
    double scale = 1,
  }) {
    final s = scale;
    final r = rotation * math.pi / 180;
    final t = tilt.clamp(0, 89) * math.pi / 180;
    final x = point.dx * s, y = point.dy * s;
    final sx = x * math.cos(r) - y * math.sin(r);
    final sy = x * math.sin(r) + y * math.cos(r);
    return Offset(sx, sy * math.cos(t));
  }

  /// The arrow's layers on screen, around the marker's anchor.
  static PositionArrowLayers layers({
    required double rotation,
    required double tilt,
  }) {
    final scale = footprintScale(rotation: rotation, tilt: tilt);
    List<Offset> at(double offset) => [
      for (final p in outlinePoints(offset))
        project(p, rotation: rotation, tilt: tilt, scale: scale),
    ];
    Offset axis(double y) =>
        project(Offset(0, y), rotation: rotation, tilt: tilt, scale: scale);
    // Straight down on a tilted map. Seen from above the map turns the
    // whole picture, so there it is the arrow's own back.
    final down = tilt >= flatTilt
        ? const Offset(0, 1)
        : project(const Offset(0, 1), rotation: rotation, tilt: 0);
    final rim = at(outlineWidth);
    return PositionArrowLayers(
      shadow: [for (final p in rim) p + down * shadowDrop],
      side: [for (final p in rim) p + down * sideHeight],
      outline: rim,
      face: at(0),
      tip: axis(-faceReach),
      back: axis(faceReach),
    );
  }

  /// Paints the arrow for [rotation] (degrees clockwise on screen) and
  /// [tilt] with its centre at [centre].
  static void paint(
    Canvas canvas,
    Offset centre, {
    double rotation = 0,
    double tilt = 0,
  }) {
    final l = layers(rotation: rotation, tilt: tilt);
    final top = l.outline.map((p) => p.dy).reduce(math.min) + centre.dy;
    final foot = l.side.map((p) => p.dy).reduce(math.max) + centre.dy;
    canvas
      ..drawPath(_path(l.shadow, centre), _soft(shadow, shadowSigma))
      ..drawPath(
        _path(l.side, centre),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(centre.dx, top),
            Offset(centre.dx, foot),
            const [sideTop, sideFoot],
          ),
      )
      ..drawPath(_path(l.outline, centre), Paint()..color = outline)
      ..drawPath(_path(l.face, centre), _blue(l.tip + centre, l.back + centre));
  }

  /// The hair of white round the position button's arrow (of [_buttonAt]).
  static const double _buttonEdge = .5;
  static const double _buttonAt =
      (12.93 + 12.16 - 1.7 + 2 * _buttonEdge) * _size;

  /// The same arrow on the white position button, [height] high in all: its
  /// blue, a hair of white and a soft shadow; no side (approved picture).
  static void paintOnButton(Canvas canvas, Offset centre, double height) {
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(height / _buttonAt);
    final rim = _path(outlinePoints(_buttonEdge * _size), Offset.zero);
    canvas
      ..drawPath(
        _path(outlinePoints(2 * _buttonEdge * _size), Offset.zero),
        _soft(const Color(0x40000000), 1.5 * _size),
      )
      ..drawPath(rim, Paint()..color = outline)
      ..drawPath(
        _path(outlinePoints(0), Offset.zero),
        _blue(const Offset(0, -faceReach), const Offset(0, faceReach)),
      )
      ..restore();
  }

  static Path _path(List<Offset> points, Offset centre) =>
      Path()..addPolygon([for (final p in points) p + centre], true);

  static Paint _soft(Color color, double sigma) => Paint()
    ..color = color
    ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, sigma);

  static Paint _blue(Offset tip, Offset back) =>
      Paint()
        ..shader = ui.Gradient.linear(tip, back, const [fillTip, fillBack]);

  /// The arrow's picture for [heading] (compass degrees) on a map turned to
  /// [bearing] and tilted [tilt] degrees.
  static PositionArrowView view({
    required double heading,
    required double bearing,
    required double tilt,
  }) {
    if (tilt < flatTilt) {
      return PositionArrowView._(
        flat: true,
        rotation: 0,
        tilt: 0,
        markerRotation: _normal(heading),
      );
    }
    final rotation = _normal(
      (screenRotation(heading, bearing) / rotationStep).round() * rotationStep,
    );
    final t = math.min(
      maxTilt,
      math.max(tiltStep, (tilt / tiltStep).round() * tiltStep),
    );
    return PositionArrowView._(
      flat: false,
      rotation: rotation,
      tilt: t,
      markerRotation: 0,
    );
  }

  /// The rotation the arrow needs on screen to point along [heading]
  /// (compass degrees, 0 north, clockwise) on a map turned to [bearing].
  static double screenRotation(double heading, double bearing) =>
      _normal(heading - bearing);

  static double _normal(double degrees) => (degrees % 360 + 360) % 360;

  /// The halo's picture box (points): its diameter.
  static const double haloBox = haloRadius * 2;

  /// The halo's marker id on phones (a screen-facing marker under the
  /// arrow: a [haloRadius] pt circle on screen even on a tilted map).
  static const String haloId = 'own-position-halo';

  static BitmapDescriptor? _halo;

  /// The halo's icon, ready once [createHaloIcon] has completed.
  static BitmapDescriptor? get haloIcon => _halo;

  /// The halo as a marker icon: a flat see-through grey disc, no border,
  /// made once at the device pixel ratio.
  static Future<BitmapDescriptor?> createHaloIcon() async {
    if (_halo != null) return _halo;
    final png = await haloPng();
    if (png == null) return null;
    return _halo ??=
        WebMapBitmaps.of(png, width: haloBox, height: haloBox) ??
        BitmapDescriptor.bytes(png, width: haloBox, height: haloBox);
  }

  /// The halo drawn in its [haloBox] square at [density] pixels per point.
  static Future<Uint8List?> haloPng({double? density}) async {
    final ratio = density ?? devicePixelRatio;
    final pixels = (haloBox * ratio).round();
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..scale(ratio)
      ..drawCircle(
        const Offset(haloRadius, haloRadius),
        haloRadius,
        Paint()..color = halo.withValues(alpha: haloOpacity),
      );
    final image = await recorder.endRecording().toImage(pixels, pixels);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  // A fully transparent 1 x 1 PNG.
  static final Uint8List _clearPixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUAAXpeqz8AAAAASUVORK5CYII=',
  );

  static BitmapDescriptor? _placeholder;

  /// What the own marker shows until its picture is drawn: one transparent
  /// pixel, never a Google pin.
  static BitmapDescriptor get placeholder => _placeholder ??=
      WebMapBitmaps.of(_clearPixel, width: 1, height: 1) ??
      BitmapDescriptor.bytes(_clearPixel, width: 1, height: 1);

  /// The pixel density the pictures are drawn at: the device's.
  static double get devicePixelRatio {
    final views = ui.PlatformDispatcher.instance.views;
    final ratio = views.isEmpty ? 3.0 : views.first.devicePixelRatio;
    return ratio.isFinite && ratio > 0 ? ratio.clamp(1.0, 4.0) : 3.0;
  }

  static BitmapDescriptor? _icon;

  /// The flat arrow's icon, ready once [createIcon] has completed.
  static BitmapDescriptor? get icon => _icon;

  /// The flat arrow (pointing up, seen from above) as a marker icon, made
  /// once. Phones: CustomGoogleMap swaps in the tilted pictures; web: the
  /// map adapter draws the arrow itself and never shows this picture.
  static Future<BitmapDescriptor> createIcon() async {
    if (_icon != null) return _icon!;
    final png = await _png(rotation: 0, tilt: 0);
    if (png == null) return placeholder;
    // Web: one URL for the picture, not a new Blob URL per push
    // (driver-u174).
    return _icon ??=
        WebMapBitmaps.of(png, width: box, height: box) ??
        BitmapDescriptor.bytes(png, width: box, height: box);
  }

  /// The most tilted pictures kept (least recently used go first): about
  /// 2 MB of PNGs at 3x.
  static const int keptPictures = 64;

  // Insertion order is use order: the first is the least recently used.
  static final LinkedHashMap<String, BitmapDescriptor> _views =
      LinkedHashMap<String, BitmapDescriptor>();
  static final Map<String, Future<BitmapDescriptor?>> _making = {};

  /// Tests: how many tilted pictures are kept.
  @visibleForTesting
  static int get debugKeptPictures => _views.length;

  /// The picture for [view], if it was made already.
  static BitmapDescriptor? iconFor(PositionArrowView view) {
    if (view.flat) return _icon;
    final icon = _views.remove(view.key);
    if (icon != null) _views[view.key] = icon;
    return icon;
  }

  /// The pictures next to [view] (rotation and tilt buckets around it),
  /// so a twisting or tilting camera finds its next picture ready.
  static List<PositionArrowView> neighbours(PositionArrowView view) {
    if (view.flat) return const [];
    return [
      for (final dt in const [0.0, -tiltStep, tiltStep])
        for (final dr in const [0, -1, 1, -2, 2, -3, 3])
          if (dt != 0 || dr != 0)
            if (view.tilt + dt >= tiltStep && view.tilt + dt <= maxTilt)
              PositionArrowView._(
                flat: false,
                rotation: _normal(view.rotation + dr * rotationStep),
                tilt: view.tilt + dt,
                markerRotation: 0,
              ),
    ];
  }

  /// Starts drawing the pictures around [view] (see [neighbours]).
  static void prefetchAround(PositionArrowView view) {
    for (final next in neighbours(view)) {
      if (!_views.containsKey(next.key)) unawaited(makeIcon(next));
    }
  }

  /// Makes the picture for [view] (once).
  static Future<BitmapDescriptor?> makeIcon(PositionArrowView view) {
    if (view.flat) return createIcon();
    final ready = _views[view.key];
    if (ready != null) return SynchronousFuture(ready);
    return _making[view.key] ??= _png(rotation: view.rotation, tilt: view.tilt)
        .then((png) {
          _making.remove(view.key);
          if (png == null) return null;
          final icon = BitmapDescriptor.bytes(png, width: box, height: box);
          _views[view.key] = icon;
          while (_views.length > keptPictures) {
            _views.remove(_views.keys.first);
          }
          return icon;
        });
  }

  /// Tests: forgets every picture made.
  @visibleForTesting
  static void debugReset() {
    _icon = null;
    _halo = null;
    _views.clear();
    _making.clear();
  }

  /// The arrow drawn in the [box] square at [density] pixels per point.
  static Future<Uint8List?> png({
    double rotation = 0,
    double tilt = 0,
    double? density,
  }) => _png(rotation: rotation, tilt: tilt, density: density);

  static Future<Uint8List?> _png({
    required double rotation,
    required double tilt,
    double? density,
  }) async {
    final ratio = density ?? devicePixelRatio;
    final pixels = (box * ratio).round();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    paint(
      canvas,
      const Offset(box / 2, box / 2),
      rotation: rotation,
      tilt: tilt,
    );
    final image = await recorder.endRecording().toImage(pixels, pixels);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  // Twice the signed area of [points].
  static double _area(List<Offset> points) {
    var area = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    return area;
  }

  // Each edge moved [d] outwards; the new corners where they meet.
  static List<Offset> _offsetPolygon(List<Offset> points, double d) {
    final n = points.length;
    final sign = _area(points) > 0 ? 1.0 : -1.0;
    final lines = <(Offset, Offset)>[];
    for (var i = 0; i < n; i++) {
      final a = points[i], b = points[(i + 1) % n];
      final dir = b - a;
      final normal = Offset(sign * dir.dy, -sign * dir.dx) / dir.distance;
      lines.add((a + normal * d, dir));
    }
    return [
      for (var i = 0; i < n; i++) _meet(lines[(i - 1 + n) % n], lines[i]),
    ];
  }

  static Offset _meet((Offset, Offset) l1, (Offset, Offset) l2) {
    final (p1, d1) = l1;
    final (p2, d2) = l2;
    final den = d1.dx * d2.dy - d1.dy * d2.dx;
    final t = ((p2.dx - p1.dx) * d2.dy - (p2.dy - p1.dy) * d2.dx) / den;
    return p1 + d1 * t;
  }

  // The corner [v] (between [p] and [q]) rounded with [radius].
  static List<Offset> _fillet(
    Offset p,
    Offset v,
    Offset q,
    double radius,
    int steps,
  ) {
    final a = (p - v) / (p - v).distance;
    final b = (q - v) / (q - v).distance;
    final cos = (a.dx * b.dx + a.dy * b.dy).clamp(-1.0, 1.0);
    final half = math.acos(cos) / 2;
    final along = radius / math.tan(half);
    final t1 = v + a * along, t2 = v + b * along;
    final mid = (a + b) / (a + b).distance;
    final c = v + mid * (radius / math.sin(half));
    final a1 = math.atan2(t1.dy - c.dy, t1.dx - c.dx);
    final a2 = math.atan2(t2.dy - c.dy, t2.dx - c.dx);
    final sweep = (a2 - a1 + math.pi) % (2 * math.pi) - math.pi;
    return [
      for (var k = 0; k <= steps; k++)
        c +
            Offset(
                  math.cos(a1 + sweep * k / steps),
                  math.sin(a1 + sweep * k / steps),
                ) *
                radius,
    ];
  }
}

/// The arrow's layers on screen (points around the marker's anchor), from
/// bottom to top.
@immutable
class PositionArrowLayers {
  const PositionArrowLayers({
    required this.shadow,
    required this.side,
    required this.outline,
    required this.face,
    required this.tip,
    required this.back,
  });

  /// The soft shadow on the road.
  final List<Offset> shadow;

  /// The thin grey side, under the outline.
  final List<Offset> side;

  /// Where the face's colour starts and ends.
  final Offset tip;
  final Offset back;

  /// The white edge and the blue face.
  final List<Offset> outline;
  final List<Offset> face;

  /// The box around the arrow itself (white edge and side, no shadow).
  Rect get bounds {
    final all = [...outline, ...side];
    var r = Rect.fromPoints(all.first, all.first);
    for (final p in all) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    return r;
  }
}

/// The same arrow as a picture beside the map: the position button's.
class PositionArrowIcon extends StatelessWidget {
  const PositionArrowIcon({super.key, this.height = 18.6});

  /// The arrow's height, its white edge included.
  final double height;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(height), painter: _ArrowPainter(height));
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.height);

  final double height;

  @override
  void paint(Canvas canvas, Size size) => MoveraVehicleMarker.paintOnButton(
    canvas,
    size.center(Offset.zero),
    height,
  );

  @override
  bool shouldRepaint(_ArrowPainter old) => old.height != height;
}
