// My fleet, driver new design (P3): the picture test at 393 x 852, English,
// put beside the approved picture wfle1.png in the report. Example data only
// (the picture's company, code, one invitation, two drivers, one car).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../vehicle/vehicles_fixtures.dart';
import 'my_fleet_fixtures.dart';

void main() {
  setUpAll(loadPictureFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('My fleet 393 x 852 en, beside wfle1.png', (tester) async {
    DriverAppTexts.language = 'en';
    tester.view.physicalSize = const Size(393 * 3, 1100 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MyFleetScreen(account: fleetPictureSession()),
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
      find.byType(MyFleetScreen),
      matchesGoldenFile('goldens/my_fleet_393_en.png'),
    );
  });
}
