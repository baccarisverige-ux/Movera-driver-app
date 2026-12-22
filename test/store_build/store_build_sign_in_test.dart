import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/session/driver_composition_guard.dart';
import 'package:movera/core/session/driver_runtime_config.dart';

/// The store build (.github/workflows/store-build-*.yml) runs this with
/// exactly the build values of the real app: the driver app has no production
/// flavour, so its own settings must say "sign-in required, no demo part".
/// A normal test run has no build values and skips it.
const _storeBuild = bool.fromEnvironment('STORE_BUILD_CHECK');

void main() {
  test('the store build signs in at a server and has no demo part', () {
    final build = DriverRuntimeConfig.build;
    expect(build.authRequired, isTrue, reason: 'sign-in is required');
    expect(build.apiBaseUrl, startsWith('https://'));
    expect(build.skipAccountActivation, isFalse);
    expect(build.adminDemoOffers, isFalse);
    expect(build.externalRouting, isTrue);
    expect(driverProductionRequested, isFalse, reason: 'it stops the app');
    // Without this value a release build keeps the 100 m arrival check.
    expect(const bool.hasEnvironment('MOVERA_DEMO_ARRIVAL'), isFalse);
    DriverRuntimeConfig.current = build;
    expect(driverDemoFeatures, isFalse);
  }, skip: _storeBuild ? false : 'only in the store build');
}
