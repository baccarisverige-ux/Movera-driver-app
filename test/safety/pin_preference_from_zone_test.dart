import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/contracts/driver_config_parts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract `DriverAppConfig.pickupPin` (Dispatch › Safety "Rider PIN before
/// Start") and `pinPerZone` (a rider can ask for a PIN on all his rides):
/// Safety preferences says what is true in the driver's zone.
void main() {
  final row = find.byKey(const ValueKey('pin-preference'));

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) =>
            const MaterialApp(home: Scaffold(body: SafetyToolKits())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('safety-preferences')));
    await tester.pumpAndSettle();
  }

  void zone(Map<String, dynamic> document) =>
      DriverConfigParts.fromJson(document, 'SEK').apply();

  Finder says(String text) =>
      find.descendant(of: row, matching: find.text(text));
  bool on(WidgetTester tester) => tester
      .widget<MoveraSwitch>(
        find.descendant(of: row, matching: find.byType(MoveraSwitch)),
      )
      .value;

  // First: before any settings were read (the value is kept for the app run).
  testWidgets(
    'settings not read yet: the general sentence, not "unavailable"',
    (tester) async {
      await open(tester);
      expect(find.text(tr.safetyUnavailableWithoutVerification), findsNothing);
      expect(says(tr.livePinSoon), findsOneWidget);
    },
  );

  testWidgets('the zone asks for a PIN: on', (tester) async {
    zone({
      'pickupPin': {'required': true, 'maxAttempts': 5, 'lockMinutes': 5},
    });
    await open(tester);
    expect(says('This area always asks for a PIN.'), findsOneWidget);
    expect(on(tester), isTrue);
  });

  testWidgets('the zone does not, or its document has no PIN setting: only '
      'when the rider asks', (tester) async {
    for (final document in <Map<String, dynamic>>[
      {
        'pickupPin': {'required': false},
      },
      {},
      {'pickupPin': 'broken'},
    ]) {
      zone({
        'pickupPin': {'required': true},
      });
      zone(document);
      await open(tester);
      expect(says('Only when the rider asks for it'), findsOneWidget);
      expect(on(tester), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  test('the whole driver document carries it', () {
    final config = DriverAppConfig.fromJson({
      'pickupPin': {'required': true},
    });
    expect(config.parts.zonePin?.required, isTrue);
  });
}
