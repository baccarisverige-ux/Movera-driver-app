// ignore_for_file: depend_on_referenced_packages
// The Fable's red test for build 94 ("It's blocked when accept ride"), with
// the plugin's own iPhone class, not our double of it: Stack(alignment:
// center)[Positioned.fill(UiKitView), child], so its child gets LOOSE
// constraints and the new ride sheet was 0 x 0. The web's wrapper builds the
// same Stack; only Android's hands the child through.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:pointer_interceptor_ios/pointer_interceptor_ios.dart';
import 'package:pointer_interceptor_platform_interface/pointer_interceptor_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../harness/iphone_interceptor.dart';
import '../movera_credit/_credit_harness.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<void> _ride(WidgetTester tester, {required bool iphone}) async {
  final before = PointerInterceptorPlatform.instance;
  addTearDown(() => PointerInterceptorPlatform.instance = before);
  PointerInterceptorPlatform.instance = iphone
      ? PointerInterceptorIOS()
      : AndroidPointerInterceptor();
  // The native side of a UiKitView, answered here.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    (call) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      null,
    ),
  );
  // An iPhone 16 Pro: 402 x 874, safe areas 59 and 34.
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = const Size(402, 874) * 3
    ..padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3)
    ..viewPadding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  InMemoryWaybillRepository.instance.reset();
  final config = DriverRuntimeConfig.current;
  DriverRuntimeConfig.current = const DriverRuntimeConfig(
    simulatedArrival: true,
    externalRouting: false,
    skipAccountActivation: true,
    liveMapTicker: false,
  );
  addTearDown(() => DriverRuntimeConfig.current = config);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: AcceptRide(
          locationRepository: NoGps(),
          activeRideRepository: MemoryActiveRideRepository(),
          waybillRepository: InMemoryWaybillRepository.instance,
        ),
      ),
    ),
  );
  await CreditHarness.frames(tester, 10);
}

void main() {
  for (final iphone in [false, true]) {
    final phone = iphone ? 'iPhone wrapper' : 'plain wrapper';
    testWidgets('$phone: the closed sheet is drawn', (tester) async {
      await _ride(tester, iphone: iphone);
      final panel = tester.getRect(_key('active-ride-panel'));
      debugPrint('BLOCKED $phone closed panel=$panel');
      expect(panel.width, 402, reason: 'the sheet has no width: not drawn');
      expect(panel.bottom, greaterThanOrEqualTo(874));
      expect(874 - panel.top, greaterThanOrEqualTo(76));
      await CreditHarness.close(tester);
    });

    testWidgets('$phone: 1.5 s after the accept the open sheet is there, not '
        'only the dark map', (tester) async {
      await _ride(tester, iphone: iphone);
      await CreditHarness.frames(tester, 40);
      final panel = tester.getRect(_key('active-ride-panel'));
      final dim = _key('ride-sheet-dim').evaluate().isNotEmpty;
      final shield = _key('active-ride-safety-above-sheet').evaluate().isEmpty
          ? null
          : tester.getRect(_key('active-ride-safety-above-sheet'));
      debugPrint('BLOCKED $phone open panel=$panel dim=$dim shield=$shield');
      expect(panel.width, 402, reason: 'dark map, buttons, but no sheet');
      expect(874 - panel.top, greaterThan(200));
      await CreditHarness.close(tester);
    });
  }
}
