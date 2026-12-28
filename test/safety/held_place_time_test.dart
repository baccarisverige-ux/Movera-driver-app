// The driver app in a browser: an SOS and a Ride Check report carry the time
// a held position was really measured, never the time it was sent again.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/live_safety_alert_repository.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A browser on a car that stands still: its stream gave one position, a
/// new read answers nothing, or [read].
class _StillBrowser implements DriverLocationRepository {
  final stream = StreamController<DriverLocation>.broadcast();
  DriverLocation? read;

  @override
  Future<DriverLocation> getCurrentPosition() async =>
      read ?? (throw TimeoutException('no new position'));

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      stream.stream;
}

void main() {
  late _StillBrowser gps;
  late LiveDriverServices live;
  late List<http.Request> sent;

  late MemoryTokenStore tokens;
  late http.Client client;

  /// The app in a browser ([restamp]) or on a phone.
  void useApp({required bool restamp}) {
    final origin = Uri.parse('https://api.test.movera.se');
    live = LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: gps,
      locationEvery: const Duration(hours: 1),
      restampHeldFix: restamp,
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    gps = _StillBrowser();
    sent = [];
    tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    client = MockClient((request) async {
      sent.add(request);
      final path = request.url.path;
      return http.Response(
        jsonEncode(
          path.endsWith('/driver/profile')
              ? {'activeTripId': 'trip_1'}
              : {'incidentId': 'inc_1', 'accepted': 1},
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    useApp(restamp: true);
  });

  tearDown(() async {
    live.reporter.stop();
    LiveDriverServices.instance = null;
    await gps.stream.close();
  });

  DriverLocation place(
    DateTime? measuredAt, {
    double lat = 59.3326,
    double accuracy = 35,
  }) => DriverLocation(
    point: GeoPoint(lat, 18.0649),
    accuracyMeters: accuracy,
    measuredAt: measuredAt,
  );

  Map<String, Object?> bodyOf(String end) =>
      (jsonDecode(sent.lastWhere((r) => r.url.path.endsWith(end)).body) as Map)
          .cast();

  Map<String, Object?> positionOf(String end) =>
      (bodyOf(end)['position']! as Map).cast();

  /// The position [ago] old is held. S1 (c), owner 26 Dec ("Yes, send the
  /// real time"): it goes to the server again with its own time as long as
  /// the server takes it ([LiveLocationReporter.maxResendAge] without the
  /// resent mark), and not at all when it is older; never stamped now.
  Future<DateTime> held(Duration ago) async {
    final at = DateTime.now().toUtc().subtract(ago);
    live.reporter.start();
    await pumpEventQueue();
    gps.stream.add(place(at));
    await pumpEventQueue();
    expect(
      await live.reporter.sendNow(),
      ago <= LiveLocationReporter.maxResendAge,
    );
    return at;
  }

  Future<void> rideCheck() =>
      LiveSafetyAlertRepository(
        api: live.api,
        fix: () => DriverSos.lastPlaceOf(live),
      ).shown(
        checkId: 'check_1',
        tripId: 'trip_1',
        trigger: RideCheckTrigger.values.first,
        at: DateTime.now(),
      );

  for (final minutes in [1, 12, 29]) {
    test('SOS: a position held for $minutes min says when it was '
        'measured', () async {
      final at = await held(Duration(minutes: minutes));
      await DriverSos.fromApp();
      expect(positionOf('/sos'), {
        'lat': 59.3326,
        'lng': 18.0649,
        'accuracyM': 35,
        'at': at.toIso8601String(),
      });
    });
  }

  test('Ride Check: a held position says when it was measured', () async {
    final at = await held(const Duration(minutes: 12));
    await rideCheck();
    expect(positionOf('/ride-check'), {
      'lat': 59.3326,
      'lng': 18.0649,
      'accuracyM': 35,
      'at': at.toIso8601String(),
    });
  });

  test('SOS before anything was sent: the held position keeps its '
      'time', () async {
    final at = DateTime.now().toUtc().subtract(const Duration(minutes: 8));
    gps.read = place(at);
    await live.reporter.freshFix();
    gps.read = null;
    expect(live.reporter.lastFix, isNull);
    await DriverSos.fromApp();
    expect(positionOf('/sos')['at'], at.toIso8601String());
  });

  test('SOS: a position the browser answers now with an older time keeps '
      'that time', () async {
    final at = DateTime.now().toUtc().subtract(const Duration(minutes: 3));
    gps.read = place(at);
    await DriverSos.fromApp();
    expect(positionOf('/sos')['at'], at.toIso8601String());
  });

  test('the position Go online sent (stamped now) keeps its real time in an '
      'SOS', () async {
    final at = DateTime.now().toUtc().subtract(const Duration(minutes: 4));
    gps.read = place(at);
    final first = await live.reporter.freshFix();
    gps.read = null;
    live.reporter.start(first: first);
    await pumpEventQueue();
    await DriverSos.fromApp();
    expect(positionOf('/sos')['at'], at.toIso8601String());
  });

  test('a position without a time of its own: when it came', () async {
    live.reporter.start();
    await pumpEventQueue();
    final before = DateTime.now().toUtc();
    gps.stream.add(place(null));
    await pumpEventQueue();
    final after = DateTime.now().toUtc();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(await live.reporter.sendNow(), isTrue);
    await DriverSos.fromApp();
    final at = DateTime.parse('${positionOf('/sos')['at']}');
    expect(at.isBefore(before), isFalse);
    expect(at.isAfter(after), isFalse);
  });

  test('a fresh position is sent as it is, in both', () async {
    final at = await held(const Duration(seconds: 2));
    await DriverSos.fromApp();
    await rideCheck();
    expect(positionOf('/sos')['at'], at.toIso8601String());
    expect(positionOf('/ride-check')['at'], at.toIso8601String());
  });

  // Before S1 (c) this case said "stamped now, so the driver stays online".
  // Owner 26 Dec ("Yes, send the real time"): the place goes again with the
  // time it was measured; the server counts the send, so he stays online.
  test('the position stream of a still browser goes again with the time it '
      'was measured, never stamped now', () async {
    final at = await held(const Duration(minutes: 5));
    final fix = (bodyOf('/driver/location')['fixes']! as List).last as Map;
    expect(fix['measuredAt'], at.toIso8601String());
    expect(fix.keys.toSet(), {
      'lat',
      'lng',
      'accuracy',
      'heading',
      'measuredAt',
    });
    // Older than the server takes: not sent again, and never with a new time.
    final before = sent.length;
    await held(const Duration(minutes: 12));
    expect(
      sent.skip(before).where((r) => r.url.path.endsWith('/driver/location')),
      isEmpty,
    );
  });

  // The newest place (LOC-4) and the really measured time, both at once.
  test('a newer position that came after a held one was sent: it is the one '
      'in both, with its own time', () async {
    await held(const Duration(minutes: 12));
    final at = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    gps.stream.add(place(at, lat: 59.34, accuracy: 120));
    await pumpEventQueue();
    await DriverSos.fromApp();
    await rideCheck();
    for (final end in ['/sos', '/ride-check']) {
      expect(positionOf(end), {
        'lat': 59.34,
        'lng': 18.0649,
        'accuracyM': 120,
        'at': at.toIso8601String(),
      });
    }
  });

  test('an older position that comes late is not taken', () async {
    final at = await held(const Duration(minutes: 2));
    gps.stream.add(place(at.subtract(const Duration(minutes: 5)), lat: 59.34));
    await pumpEventQueue();
    await DriverSos.fromApp();
    expect(positionOf('/sos')['lat'], 59.3326);
    expect(positionOf('/sos')['at'], at.toIso8601String());
  });

  test('the phone: a position not sent yet goes in both with its width and '
      'time', () async {
    useApp(restamp: false);
    await held(const Duration(seconds: 20));
    final at = DateTime.now().toUtc();
    gps.stream.add(place(at, lat: 59.34, accuracy: 120));
    await pumpEventQueue();
    await DriverSos.fromApp();
    await rideCheck();
    for (final end in ['/sos', '/ride-check']) {
      final position = positionOf(end);
      expect((position['lat'], position['accuracyM']), (59.34, 120));
      expect(position['at'], at.toIso8601String());
    }
  });

  test('the app gives Ride Check the same position as SOS', () {
    expect(
      File('lib/main.dart').readAsStringSync(),
      contains('fix: () => DriverSos.lastPlaceOf(liveServices)'),
    );
  });
}
