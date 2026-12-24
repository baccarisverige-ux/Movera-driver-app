// Join your fleet, driver new design (P3): the picture test at 393 x 852,
// English, put beside the approved picture wadd1.png (right screen) in the
// report. Example data only: the picture's code, name and e-mail.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../vehicle/vehicles_fixtures.dart';
import 'my_fleet_fixtures.dart';

void main() {
  setUpAll(loadPictureFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('Join your fleet 393 x 852 en, beside wadd1.png', (tester) async {
    DriverAppTexts.language = 'en';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: JoinFleetScreen(account: fleetPictureSession()),
      ),
    );
    await tester.pumpAndSettle();
    for (final (k, v) in [
      ('join-code', 'MV-4K7P2'),
      ('join-owner', 'Eva Exempel'),
      ('join-email', 'name@example.com'),
    ]) {
      await tester.enterText(find.byKey(ValueKey(k)), v);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(JoinFleetScreen),
      matchesGoldenFile('goldens/join_fleet_393x852_en.png'),
    );
  });
}
