// L-TRIP-BAR-ADDRESS (screens reader of driver train E, 2026-12-22): at
// text 3.12 the address in the closed trip sheet lay half under the edge.
// In sv, fr and en, on the real trip screen with the real font: both lines
// of the closed sheet's bar are whole and inside the bar's own room (above
// the gap at the bottom), and at text 1.0 and 1.5 nothing changes.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/widgets/movera_sheet_metrics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

const _dock = ValueKey<String>('active-ride-compact-dock');

Future<void> _open(WidgetTester t, Size size, double text, String lang) async {
  await DriverLanguage.choose(lang);
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final realtime = MemoryDriverRealtime();
  addTearDown(realtime.dispose);
  await t.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: AcceptRide(
          tripId: 'bar-large-text',
          riderName: 'Camille',
          initialStage: ActiveRideStage.onTrip,
          activeRideRepository: MemoryActiveRideRepository(),
          realtime: realtime,
        ),
      ),
    ),
  );
  for (var i = 0; i < 16; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(find.byKey(_dock), findsOneWidget);
}

Finder _inDock(String key) => find.descendant(
  of: find.byKey(_dock),
  matching: find.byKey(ValueKey<String>(key)),
);

void main() {
  setUpAll(_fonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await DriverLanguage.choose('en');
  });

  // The bar at text 1.0 and 1.5 before this job (driver train E 06949023,
  // 320 x 568, the same in sv, fr and en): instruction top and bottom,
  // address top and bottom. Nothing may move there.
  final before = <double, List<double>>{
    1.0: [472.0, 498.0, 501.0, 520.0],
    1.5: [461.0, 500.0, 503.0, 531.0],
  };

  for (final lang in const ['sv', 'fr', 'en']) {
    for (final text in const [1.0, 1.5, 1.95, 2.0, 3.12]) {
      testWidgets('$lang 320x568 text $text: the closed bar is whole', (
        t,
      ) async {
        const size = Size(320, 568);
        await _open(t, size, text, lang);
        // The bar's own room ends where the gap at the bottom starts.
        final floor = size.height - MoveraSheetMetrics.activeBottomGap;
        final instruction = _inDock('trip-bar-instruction');
        final address = _inDock('trip-bar-next-address');
        for (final (name, f) in [
          ('instruction', instruction),
          ('address', address),
        ]) {
          final r = t.getRect(f);
          expect(r.top, greaterThanOrEqualTo(0), reason: name);
          expect(
            r.bottom,
            lessThanOrEqualTo(floor + 0.5),
            reason: '$name under the edge ($lang, text $text)',
          );
        }
        if (before[text] case final was?) {
          expect(
            [
              t.getRect(instruction).top,
              t.getRect(instruction).bottom,
              t.getRect(address).top,
              t.getRect(address).bottom,
            ],
            was,
            reason: 'unchanged at text $text ($lang)',
          );
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
