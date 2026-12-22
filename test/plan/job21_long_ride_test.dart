import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// Plan job 21 (contract `longRide`, owner 2026-12-19: "if he accept, the
/// price need to be updated also on the driver side"; no answer = nothing
/// changes): what the driver sees on the ride.
const _trip = 'job21';

Map<String, dynamic> _sek(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> _ride({
  String? state,
  int fare = 30000,
  int version = 9,
}) => {
  'tripId': _trip,
  'version': version,
  'status': 'in_trip',
  'kind': 'live',
  'startedAt': '2026-12-22T09:50:00Z',
  'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Sergels torg'},
  'dropoff': {'lat': 59.3143, 'lng': 18.0735, 'address': 'Medborgarplatsen'},
  'rider': {'firstName': 'Camille'},
  'fare': _sek(fare),
  if (state != null)
    'longRide': {
      'askId': 'ask_1',
      'state': state,
      'agreedPrice': _sek(30000),
      'maxPrice': _sek(42000),
      'askedAt': '2026-12-22T10:20:00Z',
      'answeredAt': '2026-12-22T10:21:00Z',
    },
};

Future<void> _frames(WidgetTester t, [int count = 16]) async {
  for (var i = 0; i < count; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<MemoryDriverRealtime> _open(WidgetTester t) async {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final realtime = MemoryDriverRealtime();
  addTearDown(realtime.dispose);
  await t.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: AcceptRide(
          tripId: _trip,
          riderName: 'Camille',
          initialStage: ActiveRideStage.onTrip,
          activeRideRepository: MemoryActiveRideRepository(),
          realtime: realtime,
        ),
      ),
    ),
  );
  await _frames(t);
  return realtime;
}

Future<void> _send(
  WidgetTester t,
  MemoryDriverRealtime realtime,
  Map<String, dynamic> ride,
) async {
  realtime.emit(
    tripId: _trip,
    kind: DriverRealtimeKind.tripProjection,
    status: TripStatus.inTrip,
    projection: ride,
  );
  await _frames(t);
}

/// Every text on the screen, joined.
String _texts(WidgetTester t) => [
  for (final text in t.widgetList<RichText>(find.byType(RichText)))
    text.text.toPlainText(),
].join('\n');

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['JOB21_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await load('Roboto', [
    for (final w in ['Regular', 'Medium', 'Bold', 'Black'])
      '$dir/Roboto-$w.ttf',
  ]);
  await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _fonts();
  });

  testWidgets('the rider accepted a longer ride: the driver sees the '
      'highest price', (t) async {
    final realtime = await _open(t);
    await _send(t, realtime, _ride());
    await _send(t, realtime, _ride(state: 'accepted'));
    await _shot(t, 'accepted');
    expect(_texts(t), contains('420,00'));
    await t.pumpWidget(const SizedBox());
    await _frames(t, 40);
  });

  testWidgets('nothing without the server\'s word, nor for any other '
      'answer', (t) async {
    final realtime = await _open(t);
    await _send(t, realtime, _ride());
    for (final state in const [
      null,
      'open',
      'continued',
      'declined',
      'ended',
      'closed',
      'something_new',
    ]) {
      await _send(t, realtime, _ride(state: state));
      expect(_texts(t), isNot(contains('420')), reason: '$state');
    }
    await t.pumpWidget(const SizedBox());
    await _frames(t, 40);
  });

  // Today's own notice for a new price, for comparison.
  testWidgets('a changed fare shows "New price" today', (t) async {
    final realtime = await _open(t);
    await _send(t, realtime, _ride());
    await _send(t, realtime, _ride(fare: 42000, version: 10));
    await _shot(t, 'today_new_price');
    expect(_texts(t), contains('420,00'));
    await t.pumpWidget(const SizedBox());
    await _frames(t, 40);
  });
}
