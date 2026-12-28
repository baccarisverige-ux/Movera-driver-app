import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/safety/safety_audio_option.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner 2026-12-25: a choice that is not built yet is not shown (nothing is
/// deleted): the driver's own trip link, automatic trip sharing and telling
/// riders about his hearing.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Safety during a trip: SOS and Ride check, no Share trip', (
    tester,
  ) async {
    await pump(tester, const Scaffold(body: SafetyToolKits(duringTrip: true)));
    expect(find.byKey(const ValueKey('safety-sos')), findsOneWidget);
    expect(find.byKey(const ValueKey('ride-check-info')), findsOneWidget);
    expect(find.text(tr.safetyShareTrip), findsNothing);
  });

  testWidgets('Safety preferences: no automatic trip sharing', (tester) async {
    await pump(tester, const Scaffold(body: SafetyToolKits()));
    await tester.tap(find.byKey(const ValueKey('safety-preferences')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ride-check-preference')), findsOneWidget);
    expect(find.text(tr.safetyAutoTripSharing), findsNothing);
  });

  testWidgets('Accessibility: the two switches, no Hearing', (tester) async {
    await pump(tester, const Accessibility());
    expect(find.text(tr.flashForRequests), findsOneWidget);
    expect(find.text(tr.vibrationForRequests), findsOneWidget);
    expect(find.text(tr.hearing), findsNothing);
  });

  test('the Safety row on the ride does not promise to share the trip', () {
    for (final (language, text) in [
      ('en', 'Get help'),
      ('sv', 'Få hjälp'),
      ('fr', 'Obtenir de l’aide'),
    ]) {
      DriverAppTexts.language = language;
      expect(SafetyAudioOption.toolkitSubtitle, text, reason: language);
    }
  });
}
