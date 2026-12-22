import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

import '../../integration_test/headless_map_platform.dart';

/// A stand-in map that keeps the padding the app asks for, frame by frame
/// (from a rebuild or a message), and marks the padded part of the map.
/// Google draws its logo in the lower left corner of that part, always in
/// the same size. How fast Google does it is NOT measured here.
class LogoMapPlatform extends HeadlessMapPlatform {
  final Map<int, ValueNotifier<EdgeInsets>> _padding = {};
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
      cameraMoves++;
  @override
  Future<void> animateCamera(CameraUpdate u, {required int mapId}) async =>
      cameraMoves++;
}

LogoMapPlatform useLogoMap() {
  final before = GoogleMapsFlutterPlatform.instance;
  final map = LogoMapPlatform();
  GoogleMapsFlutterPlatform.instance = map;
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
