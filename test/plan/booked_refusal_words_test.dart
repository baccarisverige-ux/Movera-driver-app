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
import 'package:movera/core/live/live_error_message.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/presentation/driver/home/booked_start_refusal.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

import '../../integration_test/headless_map_platform.dart';
import '../audit/phase5/live_fixture.dart';

/// Rows L-BOOKED-START-WHY and L-BOOKED-IS-OFFER (contract.json
/// #bookLater.driver.start / accept): the server says why a booked ride does
/// not start or cannot be taken, and the driver reads that reason.
const _start = {
  'reservation_too_early': {
    'en': 'It is too early to start this ride.',
    'sv': 'Det är för tidigt att starta den här resan.',
    'fr': 'Il est trop tôt pour commencer cette course.',
  },
  'driver_on_trip': {
    'en': 'Finish your current trip first.',
    'sv': 'Avsluta din pågående resa först.',
    'fr': "Terminez d'abord votre course en cours.",
  },
  'driver_not_available': {
    'en': 'Go online to start the ride.',
    'sv': 'Gå online för att starta resan.',
    'fr': 'Passez en ligne pour commencer la course.',
  },
};
const _from = {
  'en': 'You can start from {}.',
  'sv': 'Du kan starta från {}.',
  'fr': 'Vous pourrez la commencer à partir de {}.',
};
const _take = {
  'reservation_in_dispatch':
      'This ride is being sent to drivers now. It may come to you as an offer.',
  'reservations_off': 'Booked rides are switched off in your area.',
};

LiveDriverServices _serverRefuses(String command, String reason, int status) {
  final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
  final at = DateTime.now().toUtc().add(const Duration(hours: 5));
  final client = MockClient((request) async {
    http.Response json(int code, Object body) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json'},
    );
    if (request.url.path.endsWith('/$command')) {
      return json(status, {
        'code': 'conflict',
        'reason': reason,
        'message': 'English words of the server',
      });
    }
    if (request.url.path.endsWith('/driver/reservations')) {
      final open = request.url.queryParameters['scope'] == 'open';
      return json(200, {
        'items': [
          if (open)
            {
              'tripId': 'trp_1',
              'version': 4,
              'scheduledAt': at.toIso8601String(),
              'categoryId': 'economy',
              'rideType': 'normal',
              'pickup': {'address': 'Sergels torg', 'lat': 59.33, 'lng': 18.06},
              'dropoff': {'address': 'Slussen', 'lat': 59.31, 'lng': 18.07},
              'stops': 0,
              'distanceMeters': 8000,
              'durationSeconds': 1080,
              'earnings': {'amountMinor': 19950, 'currency': 'SEK'},
              'status': 'requested',
              'mustBeOnlineAt': at
                  .subtract(const Duration(hours: 1))
                  .toIso8601String(),
            },
        ],
        'nextCursor': null,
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

void main() {
  tearDown(() {
    DriverAppTexts.reset();
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
  });

  Future<String> startSays(String reason) async {
    final live = _serverRefuses('start', reason, 409);
    return bookedStartRefusalMessage((await live.reservations.start('trp_1'))!);
  }

  group('start a booked ride', () {
    for (final language in ['en', 'sv', 'fr']) {
      for (final MapEntry(key: reason, value: words) in _start.entries) {
        test('$reason ($language)', () async {
          DriverAppTexts.language = language;
          expect(await startSays(reason), words[language]);
        });
      }

      test('too early, with the start time of the server ($language)', () {
        DriverAppTexts.language = language;
        final from = DateTime.utc(2026, 12, 22, 9);
        String says(DateTime now) => bookedStartRefusalMessage(
          ReservationRefusal.tooEarly,
          startFrom: from,
          now: now,
        );
        final early = _start['reservation_too_early']![language]!;
        expect(
          says(DateTime.utc(2026, 12, 22, 8)),
          '$early '
          '${_from[language]!.replaceAll('{}', ServerReservation.clockOf(from))}',
        );
        // A time that has passed on this phone is not said.
        expect(says(DateTime.utc(2026, 12, 22, 10)), early);
      });
    }

    test('another refusal keeps the general text', () async {
      expect(await startSays('something_else'), liveTripErrorMessage(null));
    });
  });

  group('take a booked ride', () {
    test('the words in Swedish and French', () {
      DriverAppTexts.language = 'sv';
      expect(
        tr.schedTakeInDispatch,
        'Den här resan skickas ut till förare nu. '
        'Den kan komma till dig som ett erbjudande.',
      );
      expect(tr.schedTakeOff, 'Bokade resor är avstängda i ditt område.');
      DriverAppTexts.language = 'fr';
      expect(
        tr.schedTakeInDispatch,
        "Cette course est en cours d'envoi aux chauffeurs. "
        'Elle peut vous arriver comme une offre.',
      );
      expect(
        tr.schedTakeOff,
        'Les courses réservées sont désactivées dans votre zone.',
      );
    });

    Future<void> take(WidgetTester t, String reason, int status) async {
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
      final live = _serverRefuses('accept', reason, status);
      ScheduledRideStore.reset();
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.runAsync(
        () => ScheduledRideStore.syncFromServer(live.reservations),
      );
      await t.pumpWidget(const MaterialApp(home: ScheduledRidesScreen()));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.textContaining('Sergels torg').first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.byType(FilledButton).last);
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump(const Duration(milliseconds: 600));
    }

    testWidgets('it is being sent out as an offer', (t) async {
      await take(t, 'reservation_in_dispatch', 409);
      expect(find.text(_take['reservation_in_dispatch']!), findsOneWidget);
      expect(find.text(tr.islandNoLongerAvailable), findsNothing);
    });

    testWidgets('booked rides are off here', (t) async {
      await take(t, 'reservations_off', 403);
      expect(find.text(_take['reservations_off']!), findsOneWidget);
      expect(find.text(tr.islandNoLongerAvailable), findsNothing);
    });

    testWidgets('another driver took it: no longer available', (t) async {
      await take(t, 'reservation_taken', 409);
      expect(find.text(tr.islandNoLongerAvailable), findsOneWidget);
    });
  });
}
