import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

import '../../integration_test/headless_map_platform.dart';

/// A stand-in map that keeps the padding the app asks for, frame by frame
/// (from a rebuild or a message), and marks the padded part of the map.
/// Google draws its logo in the lower left corner of that part, always in
/// the same size. How fast Google does it is NOT measured here.
class LogoMapPlatform extends HeadlessMapPlatform {
  /// For pictures: draws streets and a logo of about Google's size. They are
  /// a stand-in, not Google's.
  static bool drawn = false;

  final Map<int, ValueNotifier<EdgeInsets>> _padding = {};
  double lastBearing = 0;

  void _seen(CameraUpdate u) {
    cameraMoves++;
    if (u is CameraUpdateNewCameraPosition) {
      lastBearing = u.cameraPosition.bearing;
    }
  }

  int cameraMoves = 0, paddingMessages = 0;

  ValueNotifier<EdgeInsets> paddingOf(int id) =>
      _padding[id] ??= ValueNotifier(EdgeInsets.zero);

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    if (!_padding.containsKey(creationId)) {
      paddingOf(creationId).value = mapConfiguration.padding ?? EdgeInsets.zero;
    }
    super.buildView(
      creationId,
      onPlatformViewCreated,
      initialCameraPosition: widgetConfiguration.initialCameraPosition,
    );
    return ValueListenableBuilder(
      valueListenable: paddingOf(creationId),
      builder: (_, pad, _) => Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFE9EEF1))),
          Positioned.fill(
            left: pad.left,
            top: pad.top,
            right: pad.right,
            bottom: pad.bottom,
            child: const SizedBox.expand(key: ValueKey('padded-map')),
          ),
          if (drawn) Positioned.fill(child: CustomPaint(painter: _Ground(pad))),
        ],
      ),
    );
  }

  @override
  Future<void> updateMapConfiguration(
    MapConfiguration configuration, {
    required int mapId,
  }) async {
    final pad = configuration.padding;
    if (pad == null) return;
    paddingMessages++;
    paddingOf(mapId).value = pad;
  }

  @override
  Future<void> moveCamera(CameraUpdate u, {required int mapId}) async =>
      _seen(u);
  @override
  Future<void> animateCamera(CameraUpdate u, {required int mapId}) async =>
      _seen(u);
}

LogoMapPlatform useLogoMap() {
  final before = GoogleMapsFlutterPlatform.instance;
  final map = LogoMapPlatform();
  GoogleMapsFlutterPlatform.instance = map;
  LogoMapPlatform.drawn = Platform.environment['JOB18_SHOTS'] != null;
  addTearDown(() => GoogleMapsFlutterPlatform.instance = before);
  return map;
}

/// The part of the last map on screen that the app asks Google to use.
Rect paddedMap(WidgetTester t) =>
    t.getRect(find.byKey(const ValueKey('padded-map')).last);

/// About the logo's place and size (Google's own, the same on every map).
Rect logo(WidgetTester t) {
  final map = paddedMap(t);
  return Rect.fromLTWH(map.left + 5, map.bottom - 28, 62, 23);
}

void phone(WidgetTester t, [Size size = const Size(390, 844)]) {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.view.padding = const FakeViewPadding(top: 47 * 2, bottom: 34 * 2);
  t.view.viewPadding = const FakeViewPadding(top: 47 * 2, bottom: 34 * 2);
  addTearDown(t.view.reset);
}

/// The real text sizes: the test's own font is wider and breaks lines that
/// fit on a phone.
Future<void> loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  Future<void> load(String family, Iterable<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(f);
      if (!file.existsSync()) continue;
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await loader.load();
  }

  final fonts = '$root/bin/cache/artifacts/material_fonts';
  await load('Roboto', [
    for (final w in ['Regular', 'Medium', 'Bold', 'Black'])
      '$fonts/Roboto-$w.ttf',
  ]);
  await load('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  await load('Urbanist', [
    for (final w in [500, 600, 800]) 'assets/fonts/urbanist/Urbanist-$w.ttf',
  ]);
}

class _Ground extends CustomPainter {
  _Ground(this.pad);
  final EdgeInsets pad;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final centre = pad.deflateRect(Offset.zero & size).center;
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 9;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(.25);
    for (var i = -14; i <= 14; i++) {
      canvas
        ..drawLine(Offset(i * 85, -1200), Offset(i * 85, 1200), road)
        ..drawLine(Offset(-1200, i * 110), Offset(1200, i * 110), road);
    }
    canvas
      ..drawRect(
        const Rect.fromLTWH(95, -200, 140, 180),
        Paint()..color = const Color(0xFFCFE3CB),
      )
      ..restore()
      ..drawCircle(centre, 13, Paint()..color = Colors.white)
      ..drawCircle(centre, 10, Paint()..color = const Color(0xFF111614));
    final text = TextPainter(
      text: const TextSpan(
        text: 'Google',
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 19,
          fontWeight: FontWeight.w500,
          color: Color(0xFF5F6368),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(pad.left + 5, size.height - pad.bottom - 28));
  }

  @override
  bool shouldRepaint(_Ground old) => old.pad != pad;
}

/// Writes the screen to JOB18_SHOTS/[name].png. Off without that folder.
Future<void> shot(WidgetTester t, String name) async {
  final dir = Platform.environment['JOB18_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}
