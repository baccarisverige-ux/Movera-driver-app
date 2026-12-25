import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/movera_page.dart';

import '../../integration_test/headless_map_platform.dart';
import '../audit/phase5/live_fixture.dart';

/// v0.18.292 (contract.json#bookLater.driver.latePause; job W1-11): the
/// pause after too many late give-backs is the server's. Before, the app
/// counted in its own memory: a restart emptied it, and the driver saw a
/// pause the server did not know.
class _Server {
  /// His late cancels in the period; null: the setting is off.
  int? lateCancels;
  DateTime? pausedUntil;

  /// The answer to an Accept while paused.
  DateTime? refuseUntil;

  /// What a give-back changes on the server.
  void Function(_Server server)? onRelease;
  bool holdsRide = false;
  int accepts = 0;

  Map<String, Object?> _ride(String id, DateTime at, String status) => {
    'tripId': id,
    'version': 4,
    'scheduledAt': at.toIso8601String(),
    'categoryId': 'economy',
    'rideType': 'normal',
    'pickup': {
      'address': status == 'accepted' ? 'Odenplan' : 'Sergels torg',
      'lat': 59.33,
      'lng': 18.06,
    },
    'dropoff': {'address': 'Slussen', 'lat': 59.31, 'lng': 18.07},
    'stops': 0,
    'distanceMeters': 8000,
    'durationSeconds': 1080,
    'earnings': {'amountMinor': 19950, 'currency': 'SEK'},
    'status': status,
    'mustBeOnlineAt': at.subtract(const Duration(hours: 1)).toIso8601String(),
  };

  LiveDriverServices start() {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final now = ScheduledClock.realNow().toUtc();
    final client = MockClient((request) async {
      http.Response json(int code, Object body) => http.Response(
        jsonEncode(body),
        code,
        headers: {'content-type': 'application/json'},
      );
      final path = request.url.path;
      if (path.endsWith('/accept')) {
        accepts++;
        pausedUntil = refuseUntil;
        return json(409, {
          'code': 'conflict',
          'reason': 'reservations_paused',
          'message': 'English words of the server',
          'details': ['pausedUntil:${refuseUntil!.toIso8601String()}'],
        });
      }
      if (path.endsWith('/release')) {
        holdsRide = false;
        onRelease?.call(this);
        return http.Response('', 204);
      }
      if (path.endsWith('/driver/reservations')) {
        final open = request.url.queryParameters['scope'] == 'open';
        return json(200, {
          'items': [
            if (open && pausedUntil == null)
              _ride('trp_1', now.add(const Duration(hours: 5)), 'requested'),
            if (!open && holdsRide)
              _ride('trp_2', now.add(const Duration(minutes: 40)), 'accepted'),
          ],
          'nextCursor': null,
          'lateCancels': ?lateCancels,
          'pausedUntil': ?pausedUntil?.toIso8601String(),
        });
      }
      return http.Response('', 503);
    });
    final origin = Uri.parse('https://api.test.movera.se');
    return LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: FixedGps(),
      locationEvery: const Duration(hours: 1),
    );
  }
}

const _notice = ValueKey<String>('scheduled-block-notice');

void main() {
  setUp(() {
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    ScheduledClock.instance = ScheduledClock(); // the live app's clock
    ScheduledRideStore.reset();
  });
  tearDown(() {
    ScheduledClock.instance = ScheduledClock.fastDay();
    DriverAppTexts.reset();
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
    ScheduledRideRules.current = const ScheduledRideRules();
  });

  // Noon in five days: the same calendar day in every time zone near ours.
  final day = ScheduledClock.realNow().add(const Duration(days: 5));
  final until = DateTime.utc(day.year, day.month, day.day, 12);

  Future<void> sync(WidgetTester t, LiveDriverServices live) =>
      t.runAsync(() => ScheduledRideStore.syncFromServer(live.reservations));

  Future<void> open(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: ScheduledRidesScreen()));
    await t.pump(const Duration(milliseconds: 400));
  }

  /// A tap whose answer comes from the server.
  Future<void> tap(WidgetTester t, Finder what) async {
    await t.ensureVisible(what);
    await t.tap(what);
    await t.pump();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
  }

  testWidgets('after a restart the pause is still shown, from the server', (
    t,
  ) async {
    final server = _Server()
      ..lateCancels = 2
      ..pausedUntil = until;
    await sync(t, server.start());
    ScheduledRideStore.reset(); // the app starts again
    await sync(t, LiveDriverServices.instance!);
    expect(ScheduledRideStore.block()?.until, until);
    expect(ScheduledRideStore.lateCancelsInPeriod(), 2);
    await open(t);
    expect(find.byKey(_notice), findsOneWidget);
    expect(
      find.text(tr.schedRidesPausedUntil(DriverDates.dayMonth(until))),
      findsOneWidget,
    );

    // The server ends it (the time passed, or the admin switched it off).
    server
      ..lateCancels = null
      ..pausedUntil = null;
    await sync(t, LiveDriverServices.instance!);
    expect(ScheduledRideStore.block(), isNull);
  });

  for (final language in ['en', 'sv', 'fr']) {
    testWidgets('Accept refused: paused, with the date ($language)', (t) async {
      DriverAppTexts.language = language;
      final server = _Server()..refuseUntil = until;
      final live = server.start();
      await sync(t, live);
      final answer = await t.runAsync(
        () => claimBookedRide(live.reservations, 'trp_1'),
      );
      expect(server.accepts, 1);
      expect(answer!.won, isFalse);
      expect(
        answer.words,
        tr.schedRidesPausedUntil(DriverDates.dayMonth(until)),
      );
      expect(answer.words, isNot(tr.islandNoLongerAvailable));
      expect(ScheduledRideStore.block()?.until, until);
    });
  }

  Future<void> giveBack(WidgetTester t, _Server server) async {
    await sync(t, server.start());
    await open(t);
    await tap(t, find.text(tr.schedAcceptedTab));
    await tap(t, find.text('Odenplan').first);
    await tap(t, find.widgetWithText(MoveraButton, tr.schedCancelReservation));
    await tap(t, find.text('Personal emergency'));
    await tap(t, find.text(tr.g8Continue));
  }

  Future<void> confirm(WidgetTester t) => tap(
    t,
    find.descendant(
      of: find.byType(MoveraSheet),
      matching: find.widgetWithText(MoveraButton, tr.schedCancelReservation),
    ),
  );

  testWidgets('the setting is off: the app says no pause and makes none', (
    t,
  ) async {
    // One is enough for the rule: the app's own count would pause him.
    ScheduledRideRules.current = const ScheduledRideRules(lateCancelLimit: 1);
    final server = _Server()..holdsRide = true;
    await giveBack(t, server);
    expect(find.text(tr.schedLateCancelCounts), findsOneWidget);
    await confirm(t);
    expect(server.holdsRide, isFalse);
    expect(ScheduledRideStore.block(), isNull);
    expect(ScheduledRideStore.lateCancelsInPeriod(), 0);
  });

  testWidgets('the give-back that makes the limit: the date of the server', (
    t,
  ) async {
    final server = _Server()
      ..holdsRide = true
      ..lateCancels = 1
      ..onRelease = (s) => s
        ..lateCancels = 2
        ..pausedUntil = until;
    await giveBack(t, server);
    expect(
      find.byKey(const ValueKey<String>('scheduled-late-cancel')),
      findsOneWidget,
    );
    expect(find.text(tr.schedLateCancelCounts), findsNothing);
    await confirm(t);
    expect(ScheduledRideStore.block()?.until, until);
    final notice = DriverNotificationFeed.instance.items.first;
    expect(
      notice.body,
      tr.noticeTooManyLateCancels(DriverDates.dayMonth(until)),
    );
  });
}
