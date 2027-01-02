// A push set-up that got no answer is done again when the driver goes
// online. A no stays a no.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/push/push_config.dart';

import '../s6/s6_harness.dart';
import 'push_again_fakes.dart';

void main() {
  late AgainPush h;

  setUp(() => h = AgainPush());

  Future<void> online() async {
    unawaited(h.registrar.wentOnline());
    await pumpEventQueue();
  }

  test(
    'P1 no network at the first set-up, then he goes online with network: the '
    'phone is registered',
    () async {
      h.api.configFails = noNetwork;
      expect(await h.registrar.signedIn(), isNull);
      h.api.configFails = null;
      await online();
      expect(h.api.registered, ['fcm-1']);
      expect(h.store.saved, 'fcm-1');
      // Done: neither asks again.
      await h.resume();
      await online();
      expect(h.api.registered, ['fcm-1']);
      expect(h.api.reads, 2);
    },
  );

  test('the settings came but the registration did not arrive, then '
      'he goes online: registered, no second sheet', () async {
    h.store.told = false;
    h.platform.state = 'default';
    h.api.registerFails = noNetwork;
    expect(await h.registrar.signedIn(), isNull);
    expect(h.sheets, 1);
    h.api.registerFails = null;
    await online();
    expect(h.api.registered, ['fcm-1']);
    expect(h.sheets, 1);
    expect(h.platform.asked, 1);
  });

  test('the phone said no: he goes online asks nothing', () async {
    h.platform.state = 'denied';
    expect(await h.registrar.signedIn(), isNull);
    await online();
    expect(h.api.reads, 1);
    expect(h.sheets, 0);
  });

  test('push is off on the server: he goes online asks nothing', () async {
    h.api.answer = PushConfig.off;
    expect(await h.registrar.signedIn(), isNull);
    await online();
    expect(h.api.reads, 1);
  });

  test('the server refused the phone: he goes online asks nothing', () async {
    h.api.registerFails = refusedByServer;
    expect(await h.registrar.signedIn(), isNull);
    await online();
    expect(h.api.reads, 1);
  });

  test('signed out before he goes online: nothing is registered', () async {
    h.api.configFails = noNetwork;
    await h.registrar.signedIn();
    h.api.configFails = null;
    await h.registrar.signingOut(server: false);
    await online();
    expect(h.api.reads, 1);
    expect(h.api.registered, isEmpty);
  });

  test('back to the front and online at the same moment: one '
      'registration', () async {
    h.api.configFails = noNetwork;
    await h.registrar.signedIn();
    h.api.configFails = null;
    unawaited(h.registrar.wentOnline());
    await h.resume();
    expect(h.api.registered, ['fcm-1']);
    expect(h.api.reads, 2);
  });

  test('he goes online while the first set-up still waits for an answer '
      'that never comes: done after it', () async {
    final hold = h.api.hold = Completer<void>();
    h.api.configFails = noNetwork;
    unawaited(h.registrar.signedIn());
    unawaited(h.registrar.wentOnline());
    await pumpEventQueue();
    h.api
      ..configFails = null
      ..hold = null;
    hold.complete();
    await pumpEventQueue();
    expect(h.api.registered, ['fcm-1']);
  });

  testWidgets('going online on the server tells it; a refused one does '
      'not', (t) async {
    final home = Harness(t);
    await home.openHome();
    var online = 0;
    home.live.presence.onOnline = () => online++;
    final done = home.live.presence.goOnline();
    await home.frames(const Duration(seconds: 3));
    final refused = await done;
    await home.leave();
    expect(online, refused == null ? 1 : 0);
    expect(refused, isNull);
  });
}
