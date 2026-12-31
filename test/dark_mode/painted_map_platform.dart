import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

import '../../integration_test/headless_map_platform.dart';

/// Dark mode G3: a map stand-in that PAINTS what the app sends to Google
/// (no Google tiles in a test): the land, roads, water, parks and labels in
/// the colours of the map style it was given, the route lines and the
/// markers' own pictures. For the owner's pictures and for the tests that
/// the style changes without a new map. It does not certify the native map.
class PaintedMapPlatform extends HeadlessMapPlatform {
  /// Every map view built, by creation id (a new id = a new map).
  final List<int> created = [];

  /// The style each map has now, and every style it was sent, in order.
  final Map<int, String?> style = {};
  final Map<int, List<String?>> styles = {};

  final Map<int, Map<MarkerId, Marker>> markers = {};
  final Map<int, Map<PolylineId, Polyline>> polylines = {};

  /// How many times the markers or the lines were all taken away.
  int cleared = 0;

  /// TestFlight 123 (light = cloud Map ID, dark = own night style): each
  /// map's Map ID and opening camera, the maps taken down, the camera calls
  /// per map, and every call that reached a map already taken down.
  final Map<int, String?> mapIdOf = {};
  final Map<int, CameraPosition> openedAt = {};
  final Set<int> disposed = {};
  final Map<int, int> cameraCalls = {};
  final List<String> callsAfterDispose = [];

  void _camera(String what, int mapId) {
    if (disposed.contains(mapId)) callsAfterDispose.add('$what on map $mapId');
    cameraCalls[mapId] = (cameraCalls[mapId] ?? 0) + 1;
  }

  @override
  void dispose({required int mapId}) => disposed.add(mapId);

  @override
  Future<void> animateCamera(
    CameraUpdate cameraUpdate, {
    required int mapId,
  }) async => _camera('animateCamera', mapId);

  @override
  Future<void> animateCameraWithConfiguration(
    CameraUpdate cameraUpdate,
    CameraUpdateAnimationConfiguration configuration, {
    required int mapId,
  }) async => _camera('animateCamera', mapId);

  @override
  Future<void> moveCamera(
    CameraUpdate cameraUpdate, {
    required int mapId,
  }) async => _camera('moveCamera', mapId);

  final _repaint = ChangeNotifier();
  final Map<Uint8List, ui.Image> _images = {};

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    if (!created.contains(creationId)) {
      created.add(creationId);
      mapIdOf[creationId] = mapConfiguration.mapId;
      openedAt[creationId] = widgetConfiguration.initialCameraPosition;
      style[creationId] = mapConfiguration.style;
      styles[creationId] = [mapConfiguration.style];
      markers[creationId] = {for (final m in mapObjects.markers) m.markerId: m};
      polylines[creationId] = {
        for (final l in mapObjects.polylines) l.polylineId: l,
      };
      onPlatformViewCreated(creationId);
    }
    return CustomPaint(
      key: const ValueKey<String>('painted-map'),
      size: Size.infinite,
      painter: _MapPainter(this, creationId),
    );
  }

  @override
  Future<void> updateMapConfiguration(
    MapConfiguration configuration, {
    required int mapId,
  }) async {
    final next = configuration.style;
    if (next != null) {
      style[mapId] = next;
      styles[mapId]!.add(next);
      _repaint.notifyListeners();
    }
  }

  @override
  Future<void> updateMarkers(
    MarkerUpdates markerUpdates, {
    required int mapId,
  }) async {
    final now = markers[mapId]!;
    if (now.isNotEmpty &&
        markerUpdates.markerIdsToRemove.length == now.length) {
      cleared++;
    }
    for (final id in markerUpdates.markerIdsToRemove) {
      now.remove(id);
    }
    for (final m in [
      ...markerUpdates.markersToAdd,
      ...markerUpdates.markersToChange,
    ]) {
      now[m.markerId] = m;
    }
    _repaint.notifyListeners();
  }

  @override
  Future<void> updatePolylines(
    PolylineUpdates polylineUpdates, {
    required int mapId,
  }) async {
    final now = polylines[mapId]!;
    if (now.isNotEmpty &&
        polylineUpdates.polylineIdsToRemove.length == now.length) {
      cleared++;
    }
    for (final id in polylineUpdates.polylineIdsToRemove) {
      now.remove(id);
    }
    for (final l in [
      ...polylineUpdates.polylinesToAdd,
      ...polylineUpdates.polylinesToChange,
    ]) {
      now[l.polylineId] = l;
    }
    _repaint.notifyListeners();
  }

  /// Decodes the markers' pictures (the app draws them as PNG bytes), so
  /// the next frame paints them.
  Future<void> decode(WidgetTester t) async {
    final pending = <Uint8List>{
      for (final map in markers.values)
        for (final m in map.values)
          if (m.icon case final BytesMapBitmap b)
            if (!_images.containsKey(b.byteData)) b.byteData,
    };
    if (pending.isEmpty) return;
    await t.runAsync(() async {
      for (final bytes in pending) {
        final codec = await ui.instantiateImageCodec(bytes);
        _images[bytes] = (await codec.getNextFrame()).image;
      }
    });
    _repaint.notifyListeners();
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.maps, this.id) : super(repaint: maps._repaint);

  final PaintedMapPlatform maps;
  final int id;

  /// The style's colour for [feature] / [element], or null.
  static Color? _colour(List<dynamic> rules, String? feature, String element) {
    for (final r in rules.cast<Map<String, dynamic>>()) {
      if (r['featureType'] != feature || r['elementType'] != element) continue;
      for (final s in (r['stylers'] as List).cast<Map<String, dynamic>>()) {
        final c = s['color'] as String?;
        if (c != null) {
          return Color(0xFF000000 | int.parse(c.substring(1), radix: 16));
        }
      }
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sent = maps.style[id] ?? '';
    // No style (a cloud Map ID): Google's own look, painted as the default.
    final rules = jsonDecode(sent.isEmpty ? '[]' : sent) as List<dynamic>;
    final land = _colour(rules, null, 'geometry') ?? const Color(0xFFE5E3DF);
    final built = _colour(rules, 'landscape.man_made', 'geometry') ?? land;
    final road = _colour(rules, 'road', 'geometry') ?? Colors.white;
    final main = _colour(rules, 'road.arterial', 'geometry') ?? road;
    final water = _colour(rules, 'water', 'geometry') ?? Colors.blue;
    final park = _colour(rules, 'poi.park', 'geometry') ?? Colors.green;
    final label = _colour(rules, null, 'labels.text.fill') ?? Colors.black;
    final halo = _colour(rules, null, 'labels.text.stroke') ?? Colors.white;
    final city =
        _colour(rules, 'administrative.locality', 'labels.text.fill') ?? label;
    final parkLabel = _colour(rules, 'poi.park', 'labels.text.fill') ?? label;

    canvas.drawRect(Offset.zero & size, Paint()..color = land);
    // Blocks of houses between the streets.
    const step = 46.0;
    for (var x = 0.0; x < size.width; x += step) {
      for (var y = 0.0; y < size.height; y += step) {
        if (((x / step).round() + (y / step).round()) % 3 == 0) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 7, y + 7, step - 14, step - 14),
            const Radius.circular(2),
          ),
          Paint()..color = built,
        );
      }
    }
    final parkRect = Rect.fromLTWH(
      size.width * .58,
      size.height * .16,
      size.width * .34,
      size.height * .14,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(parkRect, const Radius.circular(8)),
      Paint()..color = park,
    );
    final river = Path()
      ..moveTo(0, size.height * .62)
      ..cubicTo(
        size.width * .3,
        size.height * .55,
        size.width * .6,
        size.height * .72,
        size.width,
        size.height * .64,
      );
    canvas.drawPath(
      river,
      Paint()
        ..color = water
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34,
    );
    final local = Paint()
      ..color = road
      ..strokeWidth = 5;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), local);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), local);
    }
    final arterial = Paint()
      ..color = main
      ..strokeWidth = 9;
    canvas.drawLine(
      Offset(size.width * .25, 0),
      Offset(size.width * .45, size.height),
      arterial,
    );
    canvas.drawLine(
      Offset(0, size.height * .38),
      Offset(size.width, size.height * .30),
      arterial,
    );
    void text(String words, Offset at, Color colour, double fontSize) {
      for (final stroke in [true, false]) {
        final painter = TextPainter(
          text: TextSpan(
            text: words,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              foreground: stroke
                  ? (Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 3
                      ..color = halo)
                  : (Paint()..color = colour),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, at);
        painter.dispose();
      }
    }

    text('Sveavägen', Offset(size.width * .30, size.height * .45), label, 11);
    text('Kungsgatan', Offset(size.width * .06, size.height * .33), label, 11);
    text('Norrmalm', Offset(size.width * .08, size.height * .12), city, 14);
    text('Park', parkRect.center - const Offset(12, 6), parkLabel, 11);

    // Lines and markers, fitted into the screen.
    final lines = maps.polylines[id]!.values.toList()
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    final marks = maps.markers[id]!.values.where((m) => m.visible).toList();
    final points = [
      for (final l in lines) ...l.points,
      for (final m in marks) m.position,
    ];
    if (points.isEmpty) return;
    Offset world(LatLng p) {
      final s = math.sin(p.latitude * math.pi / 180);
      return Offset(
        (p.longitude + 180) / 360,
        .5 - math.log((1 + s) / (1 - s)) / (4 * math.pi),
      );
    }

    final ws = points.map(world).toList();
    var left = ws.map((w) => w.dx).reduce(math.min);
    var right = ws.map((w) => w.dx).reduce(math.max);
    var top = ws.map((w) => w.dy).reduce(math.min);
    var bottom = ws.map((w) => w.dy).reduce(math.max);
    if (right - left < 1e-6) {
      left -= 1e-5;
      right += 1e-5;
    }
    if (bottom - top < 1e-6) {
      top -= 1e-5;
      bottom += 1e-5;
    }
    final room = Rect.fromLTRB(
      60,
      size.height * .22,
      size.width - 60,
      size.height * .55,
    );
    final scale = math.min(
      room.width / (right - left),
      room.height / (bottom - top),
    );
    final centre = Offset((left + right) / 2, (top + bottom) / 2);
    Offset screen(LatLng p) => room.center + (world(p) - centre) * scale;

    for (final l in lines.where((l) => l.visible && l.points.length > 1)) {
      final path = Path()
        ..moveTo(screen(l.points.first).dx, screen(l.points.first).dy);
      for (final p in l.points.skip(1)) {
        final o = screen(p);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = l.color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = l.width.toDouble(),
      );
    }
    for (final m in marks..sort((a, b) => a.zIndexInt.compareTo(b.zIndexInt))) {
      final icon = m.icon;
      if (icon is! BytesMapBitmap) continue;
      final image = maps._images[icon.byteData];
      if (image == null) continue;
      final ratio = icon.imagePixelRatio;
      final w = icon.width ?? image.width / ratio;
      final h = icon.height ?? image.height / ratio;
      final at = screen(m.position) - Offset(w * m.anchor.dx, h * m.anchor.dy);
      canvas.drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        at & Size(w, h),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => true;
}
