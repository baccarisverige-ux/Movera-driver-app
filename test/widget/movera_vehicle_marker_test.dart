import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/movera_vehicle_marker.dart';

import '../../integration_test/headless_map_platform.dart';

/// Owner 2026-12-26 (approved picture of Home; the shape is his own arrow of
/// 2026-12-24) and 2026-10-31: the driver's own position is a light blue
/// arrowhead with a notch at its back, a white edge, one thin light grey
/// side under it and a soft shadow, 0.72 of the size before, lying in
/// perspective on a tilted map, ONE screen size at every zoom and tilt
/// ("same in all zoom steps"), pointing along the heading whatever the
/// map's bearing, over a grey halo of 60 pt on screen at every zoom.

/// The longest distance between two of [points].
double _diameter(List<Offset> points) {
  var most = 0.0;
  for (final a in points) {
    for (final b in points) {
      most = (a - b).distance > most ? (a - b).distance : most;
    }
  }
  return most;
}

Marker _own(double heading, {BitmapDescriptor? icon, String id = 'driver'}) =>
    Marker(
      markerId: MarkerId(id),
      position: const LatLng(59.33, 18.06),
      rotation: heading,
      flat: false,
      anchor: MoveraVehicleMarker.anchor,
      icon: icon ?? BitmapDescriptor.defaultMarker,
      zIndexInt: 12,
    );

/// The arrow for [rotation] and [tilt] drawn centred in a [size] square at
/// [density] pixels a point; its pixels by offset from the centre.
Future<Color Function(double dx, double dy)> _arrow({
  double rotation = 0,
  double tilt = 0,
  int size = 80,
  int density = 8,
}) async {
  final recorder = ui.PictureRecorder();
  MoveraVehicleMarker.paint(
    Canvas(recorder)..scale(density.toDouble()),
    Offset(size / 2, size / 2),
    rotation: rotation,
    tilt: tilt,
  );
  final image = await recorder.endRecording().toImage(
    size * density,
    size * density,
  );
  final data = (await image.toByteData())!;
  return (double dx, double dy) {
    final x = ((size / 2 + dx) * density).floor();
    final y = ((size / 2 + dy) * density).floor();
    final i = (y * size * density + x) * 4;
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  };
}

int _rgb(Color c) =>
    ((c.r * 255).round() << 16) |
    ((c.g * 255).round() << 8) |
    (c.b * 255).round();

/// Colour distance, 0..255 per channel.
double _off(Color a, Color b) =>
    [
      (a.r - b.r).abs(),
      (a.g - b.g).abs(),
      (a.b - b.b).abs(),
    ].reduce((x, y) => x > y ? x : y) *
    255;

void main() {
  tearDown(MoveraVehicleMarker.debugReset);

  group('the shape and colours', () {
    test('about 17 x 20 pt seen from above, centred on the position', () {
      final l = MoveraVehicleMarker.layers(rotation: 0, tilt: 0);
      Rect of(List<Offset> points) => points.fold(
        Rect.fromPoints(points.first, points.first),
        (r, p) => r.expandToInclude(Rect.fromPoints(p, p)),
      );
      // The approved picture, measured: white 50 x 60 px, blue 41 x 50 px.
      expect(of(l.outline).width, closeTo(50 / 3, .7));
      expect(of(l.outline).height, closeTo(60 / 3, .8));
      expect(of(l.face).width, closeTo(41 / 3, .5));
      expect(of(l.face).height, closeTo(50 / 3, .9));
      expect(of(l.outline).center.dx, closeTo(0, .1));
      expect(of(l.outline).center.dy, closeTo(0, .1));
      // 0.72 of the arrow before (19 x 22 pt of colour).
      expect(of(l.face).width, closeTo(19 * .72, .2));
    });

    test('a notch at its back, between two rounded wings', () {
      final outline = MoveraVehicleMarker.outlinePoints(0);
      double maxY(bool Function(Offset) where) =>
          outline.where(where).map((p) => p.dy).reduce((a, b) => a > b ? a : b);
      final back = maxY((p) => p.dx.abs() > 5 * .72);
      final middle = maxY((p) => p.dx.abs() < .2);
      expect(back - middle, greaterThan(1.5 * .72), reason: 'notched');
      // Rounded tip: no point at the raw corner (0, -9.31).
      final tip = outline.map((p) => p.dy).reduce((a, b) => a < b ? a : b);
      expect(tip, greaterThan(-12 * .72));
    });

    test('light blue face, white edge, thin grey side, soft shadow', () async {
      final at = await _arrow();
      expect(_rgb(MoveraVehicleMarker.fillTip), 0x70C8FA);
      expect(_rgb(MoveraVehicleMarker.fillBack), 0x4EB2F2);
      // Lighter at the tip, darker at the back.
      expect(_off(at(0, -7), MoveraVehicleMarker.fillTip), lessThan(5));
      expect(_off(at(-5.4, 7), MoveraVehicleMarker.fillBack), lessThan(5));
      // Walk left from the face across the left edge: blue, then white,
      // then the shadow, then nothing. No darker line between them.
      final row = [for (var x = 0.0; x > -16; x -= .125) at(x, 4)];
      final rim = row.indexWhere((c) => c.r > .98 && c.g > .98 && c.b > .98);
      expect(rim, greaterThan(0), reason: 'a white edge');
      for (final c in row.take(rim)) {
        expect(c.b, greaterThan(.93), reason: 'no dark line inside');
      }
      final end = row.indexWhere((c) => c.a < .6);
      expect((end - rim) * .125, inInclusiveRange(1.4, 2.3), reason: '~2 pt');
      final outside = row[end + 2];
      expect(outside.a, inExclusiveRange(0, .3), reason: 'soft shadow');
      expect(at(-39, -39).a, 0);
      // One thin light grey side under its back.
      final l = MoveraVehicleMarker.layers(rotation: 0, tilt: 0);
      double foot(List<Offset> points) => points
          .where((p) => (p.dx + 5.5).abs() < 1.5)
          .map((p) => p.dy)
          .reduce((a, b) => a > b ? a : b);
      expect(foot(l.side) - foot(l.outline), closeTo(.9, .01));
      final side = at(-5.5, foot(l.outline) + .45);
      expect(side.a, 1);
      expect(
        [side.r, side.g, side.b].map((v) => (v * 255).round()),
        everyElement(inInclusiveRange(0xB0, 0xE4)),
      );
      expect(side.b, greaterThan(side.r), reason: 'cool grey');
    });

    test('tilted: in perspective, the same thin side straight under it', () {
      final flatLong = _diameter(
        MoveraVehicleMarker.layers(rotation: 0, tilt: 0).outline,
      );
      // Pointing across a fully tilted map: no longer than from above.
      final across = MoveraVehicleMarker.layers(rotation: 90, tilt: 67.5);
      expect(_diameter(across.outline), closeTo(flatLong, .05));
      // Pointing up it: foreshortened, in perspective.
      expect(
        MoveraVehicleMarker.layers(
          rotation: 0,
          tilt: 67.5,
        ).outline.map((p) => p.dy).reduce((a, b) => a > b ? a : b),
        lessThan(9 * .72),
      );
      for (final tilt in [10.0, 45.0, 67.5]) {
        for (final rotation in [0.0, 90.0, 200.0]) {
          final l = MoveraVehicleMarker.layers(rotation: rotation, tilt: tilt);
          for (var i = 0; i < l.outline.length; i++) {
            final by = l.side[i] - l.outline[i];
            expect(by.dx, closeTo(0, 1e-9));
            expect(by.dy, closeTo(.9, 1e-9), reason: '$tilt $rotation');
          }
        }
      }
    });

    testWidgets('the position button: the same blue arrow, a hair of white, '
        'no side', (tester) async {
      await tester.pumpWidget(const Center(child: PositionArrowIcon()));
      // The approved picture: 45 x 51 px of blue.
      expect(
        tester.getSize(find.byType(PositionArrowIcon)),
        const Size(18.6, 18.6),
      );
      late Color Function(double, double) at;
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(8);
        MoveraVehicleMarker.paintOnButton(canvas, const Offset(20, 20), 18.6);
        final image = await recorder.endRecording().toImage(320, 320);
        final data = (await image.toByteData())!;
        at = (x, y) {
          final i = (((20 + y) * 8).floor() * 320 + ((20 + x) * 8).floor()) * 4;
          return Color.fromARGB(
            data.getUint8(i + 3),
            data.getUint8(i),
            data.getUint8(i + 1),
            data.getUint8(i + 2),
          );
        };
      });
      bool blue(Color c) => c.a == 1 && c.b - c.r > .4;
      final down = [for (var y = -12.0; y < 12; y += .125) at(0, y)];
      final across = [
        for (var x = -12.0; x < 12; x += .125)
          for (var y = -12.0; y < 12; y += .125)
            if (blue(at(x, y))) x,
      ];
      expect(blue(at(0, 0)), isTrue);
      expect(down.indexWhere(blue) * .125 - 12, closeTo(-8.3, .5));
      expect(across.last - across.first, closeTo(45 / 3, 1));
      expect(_off(at(0, -7), MoveraVehicleMarker.fillTip), lessThan(6));
    });

    test('one screen size at every tilt and rotation: the long side never '
        'changes', () {
      final flatLong = _diameter(
        MoveraVehicleMarker.layers(rotation: 0, tilt: 0).outline,
      );
      expect(flatLong, closeTo(MoveraVehicleMarker.longSide, 1e-9));
      // Tip to wing of the 17 x 20 pt arrow.
      expect(flatLong, closeTo(20.5, .5));
      for (final rotation in [0.0, 30.0, 90.0, 135.0, 270.0]) {
        for (final tilt in [0.0, 10.0, 28.9, 45.0, 57.9, 67.5]) {
          final layers = MoveraVehicleMarker.layers(
            rotation: rotation,
            tilt: tilt,
          );
          expect(
            _diameter(layers.outline),
            closeTo(flatLong, .05),
            reason: 'rotation $rotation, tilt $tilt',
          );
          // The whole picture (with its thickness) stays about that size.
          final box = layers.bounds;
          expect(
            box.longestSide,
            lessThan(flatLong + 4),
            reason: 'rotation $rotation, tilt $tilt',
          );
        }
      }
    });

    test('drawn at the device pixel ratio, centred', () async {
      for (final density in [1.0, 2.0, 3.0]) {
        final png = await MoveraVehicleMarker.png(density: density);
        final image = await decodeImageFromList(png!);
        expect(image.width, (MoveraVehicleMarker.box * density).round());
        expect(image.height, image.width);
      }
      expect(MoveraVehicleMarker.anchor, const Offset(.5, .5));
      final icon = await MoveraVehicleMarker.createIcon() as BytesMapBitmap;
      expect(icon.width, MoveraVehicleMarker.box);
      expect(icon.height, MoveraVehicleMarker.box);
      final image = await decodeImageFromList(icon.byteData);
      expect(
        image.width,
        (MoveraVehicleMarker.box * MoveraVehicleMarker.devicePixelRatio)
            .round(),
      );
    });
  });

  group('rotation', () {
    test('screen rotation is the heading minus the map bearing', () {
      double r(double h, double b) => MoveraVehicleMarker.screenRotation(h, b);
      expect(r(90, 90), closeTo(0, 1e-9));
      expect(r(135, 0), closeTo(135, 1e-9));
      expect(r(90, 30), closeTo(60, 1e-9));
      expect(r(10, 30), closeTo(340, 1e-9));
      expect(r(-10, 0), closeTo(350, 1e-9));
    });

    test('seen from above: one flat picture turned to the heading, so '
        'Maps turns it with the map bearing', () {
      for (final bearing in [0.0, 30.0, 200.0]) {
        final v = MoveraVehicleMarker.view(
          heading: 135,
          bearing: bearing,
          tilt: 0,
        );
        expect(v.flat, isTrue);
        expect(v.markerRotation, 135);
        expect(v.rotation, 0);
      }
    });

    test('tilted: the heading less the bearing drawn into the picture', () {
      final v = MoveraVehicleMarker.view(heading: 90, bearing: 30, tilt: 60);
      expect(v.flat, isFalse);
      expect(v.markerRotation, 0);
      expect(v.rotation, 60);
      expect(v.tilt, 60);
      // Heading-up: straight up.
      expect(
        MoveraVehicleMarker.view(heading: 45, bearing: 45, tilt: 58).rotation,
        0,
      );
      // A half-degree wobble is the same picture.
      expect(
        MoveraVehicleMarker.view(heading: 45, bearing: 45.5, tilt: 58.4),
        MoveraVehicleMarker.view(heading: 45, bearing: 45, tilt: 58),
      );
    });

    test('the tip points along the rotation', () async {
      for (final (rotation, tip, side) in [
        (0.0, const Offset(0, -5), const Offset(6, 0)),
        (90.0, const Offset(5, 0), const Offset(0, -6)),
        (180.0, const Offset(0, 5), const Offset(-6, 0)),
        (270.0, const Offset(-5, 0), const Offset(0, 6)),
      ]) {
        final at = await _arrow(rotation: rotation);
        expect(
          _off(at(tip.dx, tip.dy), const Color(0xFF6AC4F9)),
          lessThan(6),
          reason: 'blue at the tip, rotation $rotation',
        );
        expect(
          _off(at(side.dx, side.dy), const Color(0xFF5FBDF6)),
          greaterThan(20),
          reason: 'not blue beside the tip, rotation $rotation',
        );
      }
    });
  });

  group('halo', () {
    test('one 60 pt see-through grey disc, no border', () async {
      expect(MoveraVehicleMarker.haloRadius, 60);
      expect(MoveraVehicleMarker.haloBox, 120);
      final png = await MoveraVehicleMarker.haloPng(density: 1);
      final image = await decodeImageFromList(png!);
      expect(image.width, 120);
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      Color at(int x, int y) {
        final i = (y * 120 + x) * 4;
        return Color.fromARGB(
          data.getUint8(i + 3),
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
      }

      final middle = at(60, 60);
      expect(middle.a, closeTo(.35, .01));
      // Straight (not premultiplied) colour of the halo: #7797A8.
      expect(
        _off(middle.withValues(alpha: 1), MoveraVehicleMarker.halo),
        lessThan(4),
      );
      expect(at(60, 3).a, closeTo(.35, .01), reason: 'flat up to its edge');
      expect(at(2, 2).a, 0, reason: 'a circle: nothing in the corner');
    });
  });

  group('pictures', () {
    test(
      'never a Google pin: a transparent pixel until the arrow is drawn',
      () async {
        final placeholder = MoveraVehicleMarker.placeholder as BytesMapBitmap;
        expect(placeholder.width, 1);
        final image = await decodeImageFromList(placeholder.byteData);
        expect([image.width, image.height], [1, 1]);
        final data = (await image.toByteData())!;
        expect(data.getUint8(3), 0, reason: 'fully transparent');
      },
    );

    test(
      'at most 64 tilted pictures are kept, least recently used first',
      () async {
        PositionArrowView v(double heading) =>
            MoveraVehicleMarker.view(heading: heading, bearing: 0, tilt: 60);
        final first = v(0);
        await MoveraVehicleMarker.makeIcon(first);
        for (var h = 2.0; h < 2 * 80; h += 2) {
          await MoveraVehicleMarker.makeIcon(v(h));
          // Keep the first one in use.
          expect(MoveraVehicleMarker.iconFor(first), isNotNull);
        }
        expect(
          MoveraVehicleMarker.debugKeptPictures,
          MoveraVehicleMarker.keptPictures,
        );
        expect(MoveraVehicleMarker.iconFor(first), isNotNull, reason: 'in use');
        expect(MoveraVehicleMarker.iconFor(v(2)), isNull, reason: 'evicted');
      },
    );

    test('the pictures around the one shown are drawn ahead', () {
      final view = MoveraVehicleMarker.view(heading: 90, bearing: 0, tilt: 60);
      final around = MoveraVehicleMarker.neighbours(view);
      expect(
        around.map((n) => n.key),
        containsAll(['88/60', '92/60', '84/60', '96/60', '90/57', '90/63']),
      );
      expect(around.map((n) => n.key), isNot(contains(view.key)));
      expect(around.length, lessThan(MoveraVehicleMarker.keptPictures));
      expect(
        MoveraVehicleMarker.neighbours(
          MoveraVehicleMarker.view(heading: 0, bearing: 0, tilt: 0),
        ),
        isEmpty,
      );
    });
  });

  group('on the map (phones)', () {
    late GoogleMapsFlutterPlatform maps;
    setUp(() {
      maps = GoogleMapsFlutterPlatform.instance;
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    });
    tearDown(() => GoogleMapsFlutterPlatform.instance = maps);

    GoogleMap map(WidgetTester tester) =>
        tester.widget<GoogleMap>(find.byType(GoogleMap));
    Marker driver(WidgetTester tester) =>
        map(tester).markers.singleWhere((m) => m.markerId.value == 'driver');
    Marker? halo(WidgetTester tester) => map(tester).markers
        .where((m) => m.markerId.value == MoveraVehicleMarker.haloId)
        .firstOrNull;

    Future<void> move(
      WidgetTester tester,
      CameraPosition camera, {
      double heading = 0,
    }) async {
      map(tester).onCameraMove!(camera);
      await tester.pump();
      // Let a new picture finish drawing.
      final view = MoveraVehicleMarker.view(
        heading: heading,
        bearing: camera.bearing,
        tilt: camera.tilt,
      );
      await tester.runAsync(() async {
        await MoveraVehicleMarker.makeIcon(view);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
    }

    testWidgets('the same size at every zoom; flat and centred from above', (
      tester,
    ) async {
      final icon = await tester.runAsync(MoveraVehicleMarker.createIcon);
      const other = Marker(markerId: MarkerId('pickup'), rotation: 40);
      await tester.pumpWidget(
        MaterialApp(
          home: CustomGoogleMap(
            initialPosition: const CameraPosition(
              target: LatLng(59.33, 18.06),
              zoom: 11,
            ),
            markers: {
              _own(30, icon: icon),
              other,
            },
          ),
        ),
      );
      await tester.pump();
      expect(
        map(tester).markers.map((m) => m.markerId.value),
        unorderedEquals(['driver', 'pickup']),
      );
      expect(driver(tester).flat, isTrue);
      expect(driver(tester).rotation, 30);
      expect(driver(tester).anchor, const Offset(.5, .5));
      expect(identical(driver(tester).icon, icon), isTrue);
      for (final zoom in [5.0, 9.0, 11.9]) {
        await move(
          tester,
          CameraPosition(target: const LatLng(59.33, 18.06), zoom: zoom),
          heading: 30,
        );
        expect(identical(driver(tester).icon, icon), isTrue, reason: '$zoom');
      }
      // Tilted: a picture of the same box at every zoom.
      final sizes = <double>{};
      for (final zoom in [15.5, 17.0, 19.0]) {
        await move(
          tester,
          CameraPosition(
            target: const LatLng(59.33, 18.06),
            zoom: zoom,
            tilt: 67.5,
          ),
          heading: 30,
        );
        final tilted = driver(tester).icon as BytesMapBitmap;
        sizes
          ..add(tilted.width!)
          ..add(tilted.height!);
        expect(driver(tester).flat, isFalse);
      }
      expect(sizes, {MoveraVehicleMarker.box});
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('keeps pointing along the heading as the map turns', (
      tester,
    ) async {
      final icon = await tester.runAsync(MoveraVehicleMarker.createIcon);
      await tester.pumpWidget(
        MaterialApp(
          home: CustomGoogleMap(
            initialPosition: const CameraPosition(
              target: LatLng(59.33, 18.06),
              zoom: 11,
              bearing: 30,
            ),
            markers: {_own(90, icon: icon)},
          ),
        ),
      );
      await tester.pump();
      // From above: flat, turned by the compass heading; Maps turns a flat
      // marker with the map.
      expect(driver(tester).flat, isTrue);
      expect(driver(tester).rotation, 90);
      // Tilted, map turned 30: the picture is drawn turned 60 on screen.
      await move(
        tester,
        const CameraPosition(
          target: LatLng(59.33, 18.06),
          zoom: 16,
          bearing: 30,
          tilt: 60,
        ),
        heading: 90,
      );
      final at60 = MoveraVehicleMarker.iconFor(
        MoveraVehicleMarker.view(heading: 90, bearing: 30, tilt: 60),
      );
      expect(at60, isNotNull);
      expect(identical(driver(tester).icon, at60), isTrue);
      expect(driver(tester).rotation, 0);
      expect(driver(tester).flat, isFalse);
      // Heading-up: straight up.
      await move(
        tester,
        const CameraPosition(
          target: LatLng(59.33, 18.06),
          zoom: 16,
          bearing: 90,
          tilt: 60,
        ),
        heading: 90,
      );
      final up = MoveraVehicleMarker.iconFor(
        MoveraVehicleMarker.view(heading: 90, bearing: 90, tilt: 60),
      );
      expect(identical(driver(tester).icon, up), isTrue);
      // A half-degree camera wobble does not rebuild the markers.
      final before = map(tester).markers;
      map(tester).onCameraMove!(
        const CameraPosition(
          target: LatLng(59.33, 18.06),
          zoom: 16,
          bearing: 90.5,
          tilt: 60.3,
        ),
      );
      await tester.pump();
      expect(identical(map(tester).markers, before), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a grey halo under the position: one screen-facing 60 pt '
        'picture at every zoom and tilt, not tappable', (tester) async {
      final icon = await tester.runAsync(MoveraVehicleMarker.createIcon);
      final haloIcon = await tester.runAsync(
        MoveraVehicleMarker.createHaloIcon,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CustomGoogleMap(
            initialPosition: const CameraPosition(
              target: LatLng(59.33, 18.06),
              zoom: 18,
            ),
            markers: {_own(0, icon: icon)},
          ),
        ),
      );
      await tester.pump();
      final first = halo(tester)!;
      expect(identical(first.icon, haloIcon), isTrue);
      expect((first.icon as BytesMapBitmap).width, 120);
      expect(first.position, const LatLng(59.33, 18.06));
      expect(first.anchor, const Offset(.5, .5));
      expect(first.flat, isFalse, reason: 'faces the screen: a circle');
      expect(first.consumeTapEvents, isTrue, reason: 'taps do nothing');
      // Checker: 0 keeps it under the trip pins (pickup/drop-off 8,
      // destination 6) as well as under the arrow.
      expect(first.zIndexInt, 0);
      expect(first.zIndexInt, lessThan(6));
      expect(first.zIndexInt, lessThan(driver(tester).zIndexInt));
      expect(map(tester).circles, isEmpty, reason: 'no ground circle');
      for (final camera in const [
        CameraPosition(target: LatLng(59.33, 18.06), zoom: 14),
        CameraPosition(target: LatLng(59.33, 18.06), zoom: 17, tilt: 60),
        CameraPosition(target: LatLng(59.33, 18.06), zoom: 19, tilt: 67.5),
      ]) {
        await move(tester, camera);
        expect(halo(tester), first, reason: '$camera');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('while a tilted picture is drawn, the flat arrow stands in, '
        'turned by the heading: never the wrong way', (tester) async {
      final icon = await tester.runAsync(MoveraVehicleMarker.createIcon);
      await tester.pumpWidget(
        MaterialApp(
          home: CustomGoogleMap(
            initialPosition: const CameraPosition(
              target: LatLng(59.33, 18.06),
              zoom: 16,
              bearing: 10,
              tilt: 60,
            ),
            markers: {_own(130, icon: icon)},
          ),
        ),
      );
      await tester.pump();
      // No tilted picture yet for 130 - 10 = 120.
      expect(driver(tester).flat, isTrue);
      expect(driver(tester).rotation, 130);
      expect(identical(driver(tester).icon, icon), isTrue);
      await tester.runAsync(() async {
        await MoveraVehicleMarker.makeIcon(
          MoveraVehicleMarker.view(heading: 130, bearing: 10, tilt: 60),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      expect(driver(tester).flat, isFalse);
      expect(driver(tester).rotation, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
