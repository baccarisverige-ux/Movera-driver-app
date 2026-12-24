// Vehicles, driver new design (P3): the picture test at 393 x 852, English,
// put beside the approved picture wveh3.png in the report. Example data only
// (the picture's three cars: the driver's car, a free car, a car in use).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/vehicles/live_vehicles_screen.dart';

import 'vehicles_fixtures.dart';

void main() {
  setUpAll(loadPictureFonts);
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('Vehicles 393 x 852 en, beside wveh3.png', (tester) async {
    DriverAppTexts.language = 'en';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: LiveVehiclesScreen(account: pictureSession()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LiveVehiclesScreen),
      matchesGoldenFile('goldens/vehicles_393x852_en.png'),
    );
  });
}
