// A push set-up that got no answer is done again when the app comes back to
// the front. A no stays a no.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/push/push_config.dart';

import 'push_again_fakes.dart';

void main() {
  late AgainPush h;

  setUp(() => h = AgainPush());

  test(
    'P1 no network at the first set-up, then the app comes back with network: the '
    'phone is registered',
    () async {
      h.api.configFails = noNetwork;
      expect(await h.registrar.signedIn(), isNull);
      h.api.configFails = null;
      await h.resume();
      expect(h.api.registered, ['fcm-1']);
      expect(h.store.saved, 'fcm-1');
      // Done: neither asks again.
      await h.resume();
      expect(h.api.registered, ['fcm-1']);
      expect(h.api.reads, 2);
    },
  );

  test('the settings came but the registration did not arrive, then '
      'the app comes back: registered, no second sheet', () async {
    h.store.told = false;
    h.platform.state = 'default';
    h.api.registerFails = noNetwork;
    expect(await h.registrar.signedIn(), isNull);
    expect(h.sheets, 1);
    h.api.registerFails = null;
    await h.resume();
    expect(h.api.registered, ['fcm-1']);
    expect(h.sheets, 1);
    expect(h.platform.asked, 1);
  });

  test('the phone said no: the app comes back asks nothing', () async {
    h.platform.state = 'denied';
    expect(await h.registrar.signedIn(), isNull);
    await h.resume();
    expect(h.api.reads, 1);
    expect(h.sheets, 0);
  });

  test('push is off on the server: the app comes back asks nothing', () async {
    h.api.answer = PushConfig.off;
    expect(await h.registrar.signedIn(), isNull);
    await h.resume();
    expect(h.api.reads, 1);
  });

  test(
    'the server refused the phone: the app comes back asks nothing',
    () async {
      h.api.registerFails = refusedByServer;
      expect(await h.registrar.signedIn(), isNull);
      await h.resume();
      expect(h.api.reads, 1);
    },
  );

  test('signed out before the app comes back: nothing is registered', () async {
    h.api.configFails = noNetwork;
    await h.registrar.signedIn();
    h.api.configFails = null;
    await h.registrar.signingOut(server: false);
    await h.resume();
    expect(h.api.reads, 1);
    expect(h.api.registered, isEmpty);
  });

  test('still no network at the retry: once more the next time', () async {
    h.api.configFails = noNetwork;
    await h.registrar.signedIn();
    await h.resume();
    expect(h.api.reads, 2);
    h.api.configFails = null;
    await h.resume();
    expect(h.api.registered, ['fcm-1']);
  });

  test('signed out while the set-up runs again: nothing is '
      'registered', () async {
    h.api.configFails = noNetwork;
    await h.registrar.signedIn();
    h.api.configFails = null;
    final hold = h.api.hold = Completer<void>();
    await h.resume();
    await h.registrar.signingOut(server: false);
    hold.complete();
    await pumpEventQueue();
    expect(h.api.registered, isEmpty);
    expect(h.store.saved, isNull);
  });

  test('the phone gets a new token during the wait: that token is '
      'registered, as before', () async {
    h.store.saved = 'fcm-0';
    h.api.configFails = noNetwork;
    await h.registrar.signedIn();
    h.platform.refreshed!('fcm-1');
    await pumpEventQueue();
    expect(h.api.registered, ['fcm-1']);
    expect(h.store.saved, 'fcm-1');
  });
}
