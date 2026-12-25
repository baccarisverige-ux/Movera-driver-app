// LOC-4 (boss, 24 December 2026): the app sends every place with its width
// and holds nothing back; the server judges. The newest place is kept for
// Arrived, SOS and a ride check. Location switched off on the phone: the
// last place is not sent again and the notice shows at once.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart'
    show LocationServiceDisabledException;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/server_clock.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';

final _t0 = DateTime.utc(2026, 12, 24, 12);

class _Gps implements DriverLocationRepository {
  final stream = StreamController<DriverLocation>.broadcast(sync: true);

  /// The answers to a one-shot read, in order; the last one stays.
  List<Object> answers = [StateError('no fix')];
  int reads = 0;

  @override
  Future<DriverLocation> getCurrentPosition() async {
    final answer = answers[reads < answers.length ? reads : answers.length - 1];
    reads++;
    if (answer is DriverLocation) return answer;
    throw answer;
  }

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      stream.stream;
}

DriverLocation _fix(
  DateTime at, {
  double wide = 8,
  double lat = 59.33,
  double speed = 0,
}) => DriverLocation(
  point: GeoPoint(lat, 18.06),
  accuracyMeters: wide,
  measuredAt: at,
  speedMetersPerSecond: speed,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Gps gps;
  late DateTime phone;
  late List<List<Map<String, dynamic>>> batches;
  late Map<String, Object?> answer;
  late int status;
  late StalePositionWarning warning;
  LiveLocationReporter? running;

  LiveLocationReporter reporter({
    bool markResent = true,
    bool onBoard = false,
  }) => running = LiveLocationReporter(
    api: ApiClient(
      client: MockClient((request) async {
        batches.add([
          for (final f in (jsonDecode(request.body) as Map)['fixes'] as List)
            (f as Map).cast<String, dynamic>(),
        ]);
        return http.Response(
          jsonEncode(answer),
          status,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
    location: gps,
    every: const Duration(hours: 1),
    now: () => phone,
    restampHeldFix: false,
    markResent: markResent,
    warning: warning,
    inFront: () => true,
    recoveryRead: gps.getCurrentPosition,
    staleFixMaxMinutes: () => 20,
    riderOnBoard: () => onBoard,
  );

  /// Online with one exact fix sent.
  Future<LiveLocationReporter> online({
    bool onBoard = false,
    double speed = 0,
  }) async {
    final r = reporter(onBoard: onBoard)..start(first: null);
    await pumpEventQueue();
    gps.stream.add(_fix(phone, speed: speed));
    expect(await r.sendNow(), isTrue);
    batches.clear();
    return r;
  }

  DateTime at(Map<String, dynamic> fix, [String key = 'measuredAt']) =>
      DateTime.parse(fix[key] as String);

  setUp(() {
    ServerClock.reset();
    gps = _Gps();
    phone = _t0;
    batches = [];
    answer = {'accepted': 1};
    status = 200;
    warning = StalePositionWarning(
      channel: const MethodChannel('test'),
      notifies: () => false,
    );
  });
  tearDown(() {
    running?.stop();
    running = null;
    ServerClock.reset();
    debugDefaultTargetPlatformOverride = null;
  });

  group('every place goes out with its width; the server judges', () {
    test('a wide place from the stream is sent as it is', () async {
      final r = await online();
      phone = _t0.add(const Duration(minutes: 1));
      gps.stream.add(_fix(phone, wide: 400, lat: 59.34));
      expect(await r.sendNow(), isTrue);
      final sent = batches.single.single;
      expect((sent['lat'], sent['accuracy']), (59.34, 400));
      expect(at(sent), phone);
      expect(sent.containsKey('resentAt'), isFalse);
    });

    test('"accepted 0" never stops the sending', () async {
      answer = {'accepted': 0};
      final r = await online();
      for (var tick = 1; tick <= 3; tick++) {
        phone = _t0.add(Duration(minutes: tick));
        gps.stream.add(_fix(phone, lat: 59.33 + tick / 100));
        await r.sendNow();
      }
      expect(
        [for (final b in batches) b.last['lat']],
        [59.33 + 1 / 100, 59.33 + 2 / 100, 59.33 + 3 / 100],
      );
    });
  });

  group('the newest place', () {
    test('is the phone\'s newest one, not the last sent, with its own width '
        'and time', () async {
      final r = await online();
      expect(r.newestFix!['lat'], 59.33);
      phone = _t0.add(const Duration(seconds: 9));
      gps.stream.add(_fix(phone, wide: 400, lat: 59.34));
      expect(r.lastFix!['lat'], 59.33);
      final newest = r.newestFix!.cast<String, dynamic>();
      expect((newest['lat'], newest['accuracy']), (59.34, 400));
      expect(at(newest), phone);
    });

    test('is known also when the send failed', () async {
      final r = await online();
      status = 503;
      phone = _t0.add(const Duration(minutes: 1));
      gps.answers = [_fix(phone, lat: 59.36)];
      expect(await r.sendNow(), isFalse);
      expect(r.lastFix!['lat'], 59.33);
      expect(r.newestFix!['lat'], 59.36);
    });

    test('an old answer never replaces a newer one', () async {
      final r = await online();
      gps.stream.add(
        _fix(_t0.subtract(const Duration(minutes: 1)), lat: 59.30),
      );
      expect(r.newestFix!['lat'], 59.33);
    });
  });

  group('(d) location switched off in mid-shift', () {
    for (final (name, error) in [
      ('off (stream)', const LocationServiceDisabledException()),
      (
        'off (service)',
        const DriverLocationException('Location services are turned off.'),
      ),
      ('not allowed', const LocationPermissionDeniedException(forever: true)),
    ]) {
      for (final onBoard in [false, true]) {
        test('$name, rider on board $onBoard: told at once, nothing sent '
            'again', () async {
          final r = await online(onBoard: onBoard);
          expect(warning.stale.value, isFalse);
          gps.stream.addError(error);
          expect(warning.stale.value, isTrue, reason: 'at once');
          gps.answers = [error];
          phone = _t0.add(const Duration(seconds: 10));
          expect(await r.sendNow(), isFalse);
          expect(batches, isEmpty);
          expect(warning.stale.value, isTrue);
          // On again.
          phone = _t0.add(const Duration(seconds: 20));
          gps.stream.add(_fix(phone));
          expect(await r.sendNow(), isTrue);
          expect(warning.stale.value, isFalse);
        });
      }
    }

    test('found by the read, when the stream said nothing', () async {
      final r = await online();
      gps.answers = [const LocationServiceDisabledException()];
      phone = _t0.add(const Duration(seconds: 30));
      expect(await r.sendNow(), isFalse);
      expect(batches, isEmpty);
      expect(warning.stale.value, isTrue);
    });

    test(
      'no signal, or Precise off, is not "switched off": still heard',
      () async {
        for (final error in [
          TimeoutException('no signal'),
          const PreciseLocationRequiredException(),
        ]) {
          final r = await online();
          gps.stream.addError(error);
          gps.answers = [error];
          phone = phone.add(const Duration(seconds: 30));
          expect(await r.sendNow(), isTrue, reason: '$error');
          expect(warning.stale.value, isFalse);
          r.stop();
        }
      },
    );
  });
}
