// Owner 2026-12-23 20:57 (ANSWERS, 3A item 1): while the app is hidden and
// the driver is offline with no ride, no accepted or booked ride within 2
// hours and the Radar off, the settings stream closes; it opens again at
// once when the app comes back.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/live/hidden_stream_rule.dart';
import 'package:movera/core/live/live_driver_config.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

Future<void> hide(WidgetTester t) async {
  for (final s in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    t.binding.handleAppLifecycleStateChanged(s);
  }
  await t.pump();
}

Future<void> show(WidgetTester t) async {
  for (final s in const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    t.binding.handleAppLifecycleStateChanged(s);
  }
  await t.pump();
}

void main() {
  tearDown(() => HiddenStreamRule.nextBookedPickup = null);

  Future<void> run(
    WidgetTester t, {
    required bool idle,
    required void Function(int opened, int open) check,
  }) async {
    var opened = 0;
    var open = 0;
    final config = LiveDriverConfig(
      client: MockClient.streaming((request, _) async {
        if (request.url.path.endsWith('/config/stream')) {
          opened++;
          open++;
          final lines = StreamController<List<int>>(onCancel: () => open--);
          return http.StreamedResponse(lines.stream, 200);
        }
        return http.StreamedResponse(const Stream.empty(), 404);
      }),
      apiBase: Uri.parse('https://api.movera.invalid/api/v1'),
      accessToken: () async => 't',
      cache: MemoryDriverConfigCache(),
      mayCloseHidden: () => idle,
    );
    await config.watch();
    await t.pump();
    expect((opened, open), (1, 1));
    await hide(t);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(minutes: 1));
    }
    check(opened, open);
    await show(t);
    await t.pump(const Duration(milliseconds: 10));
    expect(open, 1, reason: 'on screen: one stream open');
    config.dispose();
    await t.pump();
  }

  testWidgets('offline, no ride: hidden it closes, back it opens at once', (
    t,
  ) async {
    await run(
      t,
      idle: true,
      check: (opened, open) {
        expect(open, 0, reason: 'hidden and idle: the stream is closed');
        expect(opened, 1, reason: 'hidden: not opened again');
      },
    );
  });

  testWidgets('online, on a ride or a booked ride soon: it stays open', (
    t,
  ) async {
    await run(t, idle: false, check: (opened, open) => expect(open, 1));
  });

  test('the rule: online, on a trip, a booked ride within 2 hours', () {
    final now = DateTime.utc(2026, 12, 23, 21);
    bool may({bool online = false, bool onTrip = false}) =>
        HiddenStreamRule.mayClose(online: online, onTrip: onTrip, now: now);
    expect(may(), isTrue);
    expect(may(online: true), isFalse);
    expect(may(onTrip: true), isFalse);
    HiddenStreamRule.nextBookedPickup = now.add(const Duration(minutes: 119));
    expect(may(), isFalse);
    HiddenStreamRule.nextBookedPickup = now.add(const Duration(minutes: 121));
    expect(may(), isTrue);
  });

  test('the booked rides store tells the rule its next accepted pickup', () {
    ScheduledRideStore.reset();
    ScheduledRideStore.refresh();
    final now = ScheduledClock.instance.now();
    final upcoming = ScheduledRideStore.upcoming;
    expect(
      HiddenStreamRule.nextBookedPickup,
      upcoming.isEmpty ? isNull : upcoming.first.pickupAt(now),
    );
    ScheduledRideStore.clearRides();
    expect(HiddenStreamRule.nextBookedPickup, isNull);
  });
}
