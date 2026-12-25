// Signing out also removes the rides he switched "Share my location" off
// for and the booked rides whose pop-up he closed, on the phone and in
// memory, and one driver's closed pop-up never hides it for another.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/live/driver_location_share.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/scheduled/hidden_booked_popups.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final legal = DriverLegal.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({localDataOwnerKey: 'd1'});
    HiddenBookedPopups.forget();
    await legal.signedOut();
  });
  tearDown(legal.signedOut);

  test('the two keys are in the inventory and go at sign-out', () async {
    const keys = [DriverLocationShare.offKey, HiddenBookedPopups.key];
    expect(localDataInventory.map((row) => row.key), containsAll(keys));
    final prefs = await SharedPreferences.getInstance();
    for (final key in keys) {
      await prefs.setStringList(key, ['d1/trp_1']);
    }
    await clearLocalUserData();
    for (final key in keys) {
      expect(prefs.get(key), isNull, reason: key);
    }
  });

  test('closed pop-ups: nothing of the last driver is written again', () async {
    await HiddenBookedPopups.load();
    legal.useAccount(driverId: 'd1');
    await HiddenBookedPopups.add('trp_1');
    await clearLocalUserData();
    legal.useAccount(driverId: 'd2');
    await HiddenBookedPopups.add('trp_2');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(HiddenBookedPopups.key), ['d2/trp_2']);
  });

  test('closed before the profile is read: hidden for the driver signed in '
      'on this phone, not for another one', () async {
    await HiddenBookedPopups.load();
    await HiddenBookedPopups.add('trp_1');
    expect(HiddenBookedPopups.contains('trp_1'), isTrue);
    legal.useAccount(driverId: 'd2');
    expect(HiddenBookedPopups.contains('trp_1'), isFalse);
    legal.useAccount(driverId: 'd1');
    expect(HiddenBookedPopups.contains('trp_1'), isTrue);
    // Also after the app was closed.
    HiddenBookedPopups.forget();
    await HiddenBookedPopups.load();
    expect(HiddenBookedPopups.contains('trp_1'), isTrue);
    legal.useAccount(driverId: 'd2');
    expect(HiddenBookedPopups.contains('trp_1'), isFalse);
  });

  test('one an older version kept without a driver is the driver\'s who is '
      'signed in', () async {
    SharedPreferences.setMockInitialValues({
      localDataOwnerKey: 'd1',
      HiddenBookedPopups.key: ['/trp_old'],
    });
    await HiddenBookedPopups.load();
    legal.useAccount(driverId: 'd1');
    expect(HiddenBookedPopups.contains('trp_old'), isTrue);
    legal.useAccount(driverId: 'd2');
    expect(HiddenBookedPopups.contains('trp_old'), isFalse);
  });
}
