import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/widgets/driver_route_style.dart';

/// route-eta-2026-12-01 (owner 2026-12-01: never a straight line): every
/// driver map screen draws through DriverRouteStyle; a road line is drawn,
/// a straight 2-point line never. The map tiles do not draw in a test, so a
/// plain background stands in. Opt-in: `ROUTE_SHOTS=<dir> flutter test`.
final String? _dir = Platform.environment['ROUTE_SHOTS'];

const _pickup = LatLng(59.3326, 18.0649);
const _dropoff = LatLng(59.3143, 18.0735);
const _road = <LatLng>[
  _pickup,
  LatLng(59.3312, 18.0662),
  LatLng(59.3293, 18.0671),
  LatLng(59.3270, 18.0705),
  LatLng(59.3246, 18.0739),
  LatLng(59.3217, 18.0746),
  LatLng(59.3197, 18.0724),
  LatLng(59.3181, 18.0716),
  LatLng(59.3161, 18.0722),
  _dropoff,
];

class _Lines extends CustomPainter {
  _Lines(this.lines);
  final List<Polyline> lines;
  @override
  void paint(Canvas canvas, Size size) {
    Offset at(LatLng p) => Offset(
      (p.longitude - 18.0560) / (18.0830 - 18.0560) * size.width,
      (59.3350 - p.latitude) / (59.3350 - 59.3120) * size.height,
    );
    for (final line in [...lines]..sort((a, b) => a.zIndex - b.zIndex)) {
      if (line.points.length < 2) continue;
      final path = Path()
        ..moveTo(at(line.points.first).dx, at(line.points.first).dy);
      for (final p in line.points.skip(1)) {
        path.lineTo(at(p).dx, at(p).dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line.color
          ..strokeWidth = line.width.toDouble()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      at(_pickup),
      9,
      Paint()..color = DriverRouteStyle.pickupColor,
    );
    canvas.drawCircle(
      at(_dropoff),
      9,
      Paint()..color = DriverRouteStyle.destinationColor,
    );
  }

  @override
  bool shouldRepaint(_Lines old) => old.lines != lines;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (_dir == null) return;
    final font = FontLoader('Roboto');
    font.addFont(
      Future.value(
        ByteData.sublistView(
          File(
            '/usr/share/fonts/opentype/inter/Inter-Regular.otf',
          ).readAsBytesSync(),
        ),
      ),
    );
    await font.load();
  });
  const screens = {
    'offer-card': 'Erbjudande',
    'radar': 'Radar',
    'navigate-to-pickup': 'Kör till upphämtning',
    'on-trip': 'På resan',
    'destination-mode': 'Destinationsläge',
    'reservation': 'Bokad resa',
    'history': 'Resehistorik',
  };
  for (final entry in screens.entries) {
    for (final kind in ['road', 'straight']) {
      testWidgets('${entry.key} $kind (sv)', (tester) async {
        final lines = DriverRouteStyle.polylines(
          id: 'route',
          points: kind == 'road' ? _road : const [_pickup, _dropoff],
        ).toList();
        if (kind == 'road') {
          expect(lines, isNotEmpty);
        } else {
          expect(lines, isEmpty);
        }
        if (_dir == null) return;
        tester.view.physicalSize = const Size(390, 560);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(fontFamily: 'Roboto'),
              home: Scaffold(
                body: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Color(0xFFEEF1EC)),
                    ),
                    Positioned.fill(child: CustomPaint(painter: _Lines(lines))),
                    Positioned(
                      left: 12,
                      right: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        color: Colors.white,
                        child: Text(
                          '${entry.value}\n${kind == 'road' ? 'Vägrutt från servern (${_road.length} punkter)' : 'Rak linje (2 punkter): ritas inte'}',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final render =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_dir/driver-${entry.key}-$kind-sv.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      });
    }
  }
}
