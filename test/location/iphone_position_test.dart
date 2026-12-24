// Decision 274, iPhone: an old answer to "where am I", and a position
// stream that went silent while the app was away.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';

Position _position(double lat, {Duration age = Duration.zero}) => Position(
  latitude: lat,
  longitude: 18,
  timestamp: DateTime.now().subtract(age),
  accuracy: 8,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// As geolocator_apple: one native stream for every listener, started anew
/// only when no listener is left.
class _Phone extends GeolocatorPlatform {
  final answers = <Future<Position> Function()>[];
  final limits = <Duration?>[];

  /// The settings of every stream the phone was asked for.
  final asked = <LocationSettings?>[];
  int starts = 0;

  /// The phone's answer to closing a stream (null: at once).
  Future<void> Function()? closing;
  final heard = <StreamController<Position>>[];

  /// The phone never answers "is location allowed".
  Completer<LocationPermission>? permission;
  StreamController<Position>? native;
  Stream<Position>? _shared;

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() =>
      permission?.future ?? Future.value(LocationPermission.whileInUse);
  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async =>
      LocationAccuracyStatus.precise;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    limits.add(locationSettings?.timeLimit);
    return answers.removeAt(0)();
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    asked.add(locationSettings);
    if (closing case final answer?) {
      starts++;
      final mine = StreamController<Position>(onCancel: answer);
      heard.add(mine);
      return mine.stream;
    }
    if (_shared case final running?) return running;
    starts++;
    native = StreamController<Position>();
    return _shared = native!.stream.asBroadcastStream(
      onCancel: (sub) {
        sub.cancel();
        _shared = null;
      },
    );
  }
}

void main() {
  late _Phone phone;
  final before = GeolocatorPlatform.instance;
  setUp(() {
    DriverLocationService.resetForTesting();
    GeolocatorPlatform.instance = phone = _Phone();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    GeolocatorPlatform.instance = before;
    DriverLocationService.resetForTesting();
  });
  const service = DriverLocationService();

  Future<List<DriverLocation>> listen(int filter) async {
    final got = <DriverLocation>[];
    final sub = service
        .watchPosition(distanceFilterMeters: filter)
        .listen(got.add);
    addTearDown(sub.cancel);
    await pumpEventQueue();
    return got;
  }

  Future<void> never() => Completer<void>().future;

  LiveLocationReporter sender(
    DateTime Function() now, {
    Future<void> Function()? reopen,
  }) => LiveLocationReporter(
    api: ApiClient(
      client: MockClient((_) async => http.Response('{}', 200)),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
    location: service,
    every: const Duration(hours: 1),
    now: now,
    restampHeldFix: false,
    inFront: () => true,
    recoveryRead: () async => throw TimeoutException('nothing'),
    reopenStreams: reopen,
  );

  test('an old answer is asked again once, within the same 8 s', () async {
    phone.answers.addAll([
      () async => _position(1, age: const Duration(minutes: 20)),
      () async => _position(2),
    ]);
    expect((await service.getFreshPosition()).point.latitude, 2);
    expect(phone.limits, hasLength(2));
    expect(phone.limits.last, lessThan(DriverLocationService.oneShotLimit));
  });

  test('nothing newer comes: the first answer, before the 8 s end', () async {
    var asked = 0;
    phone.answers.addAll([
      () async => _position(1, age: const Duration(seconds: 12)),
      () {
        asked++;
        throw TimeoutException('nothing');
      },
    ]);
    expect((await service.getFreshPosition()).point.latitude, 1);
    expect(asked, 1);
  });

  test('a new answer is not asked again; Android never asks twice', () async {
    phone.answers.add(() async => _position(1));
    expect((await service.getFreshPosition()).point.latitude, 1);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    phone.answers.add(
      () async => _position(3, age: const Duration(minutes: 1)),
    );
    expect((await service.getFreshPosition()).point.latitude, 3);
    expect(phone.limits, hasLength(2));
  });

  // Owner 2026-12-24: offline we do not need his exact place.
  const online = (title: 'Movera is online', text: 'x');

  test('offline an old answer is taken as it is: one read, as before; online '
      'it is asked again', () async {
    phone.answers.add(() async => _position(1, age: const Duration(hours: 1)));
    expect((await service.getCurrentPosition()).point.latitude, 1);
    expect(phone.limits, hasLength(1));
    await DriverLocationService.setOnlineBackground(online);
    phone.answers.addAll([
      () async => _position(1, age: const Duration(hours: 1)),
      () async => _position(2),
    ]);
    expect((await service.getCurrentPosition()).point.latitude, 2);
    expect(phone.limits, hasLength(3));
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    test('$platform: offline asks for what main asks, online is exact, and '
        'back, both ways', () async {
      debugDefaultTargetPlatformOverride = platform;
      void offline(LocationSettings? s) {
        expect(s!.accuracy, LocationAccuracy.medium);
        expect(s.distanceFilter, 20);
        if (s is AndroidSettings) {
          expect(s.intervalDuration, const Duration(seconds: 20));
          expect(s.foregroundNotificationConfig, isNull);
        }
        if (s is AppleSettings) {
          expect(s.showBackgroundLocationIndicator, isFalse);
        }
      }

      final home = await listen(8);
      expect(phone.asked, hasLength(1));
      offline(phone.asked.last);

      await DriverLocationService.setOnlineBackground(online);
      await pumpEventQueue();
      expect(phone.asked, hasLength(2));
      expect(phone.asked.last!.accuracy, LocationAccuracy.high);
      expect(phone.asked.last!.distanceFilter, 0);
      phone.native!.add(_position(4));
      await pumpEventQueue();
      expect(home.single.point.latitude, 4);

      await DriverLocationService.setOnlineBackground(null);
      await pumpEventQueue();
      expect(phone.asked, hasLength(3));
      offline(phone.asked.last);
    });
  }

  test(
    'going online reads a fresh place although he is still offline',
    () async {
      phone.answers.addAll([
        () async => _position(1, age: const Duration(minutes: 20)),
        () async => _position(2),
      ]);
      final fix = await sender(DateTime.now).freshFix();
      expect(fix!['lat'], 2);
      expect(phone.limits, hasLength(2));
    },
  );

  test('a restart starts the phone\'s stream anew although Home and the '
      'sender both listen, and both get the next fix', () async {
    final home = await listen(8), sender = await listen(0);
    expect(phone.starts, 1);
    await Future.wait([
      DriverLocationService.reopenStreams(),
      DriverLocationService.reopenStreams(),
    ]);
    expect(phone.starts, 3, reason: 'one after the other, each a real start');
    phone.native!.add(_position(5));
    await pumpEventQueue();
    expect(home.single.point.latitude, 5);
    expect(sender.single.point.latitude, 5);
  });

  test('the sender finds the stream quiet while Home or the trip screen '
      'listens too: the phone really starts again', () async {
    var now = DateTime.utc(2026, 12, 23, 12);
    final screen = await listen(8);
    final reporter = sender(() => now);
    phone.answers.addAll(
      List.filled(9, () async => throw TimeoutException('nothing')),
    );
    reporter.start();
    addTearDown(reporter.stop);
    await pumpEventQueue();
    expect(phone.starts, 1, reason: 'one stream for both');
    now = now.add(const Duration(seconds: 30));
    await reporter.sendNow();
    await pumpEventQueue();
    expect(phone.starts, 2);
    phone.native!.add(_position(7));
    await pumpEventQueue();
    expect(screen.single.point.latitude, 7);
  });

  for (final (what, answer) in [
    ('never says that a stream is closed', never),
    ('fails to close a stream', () async => throw StateError('close')),
  ]) {
    testWidgets('the phone $what: this reopening and the next one open them '
        'again, and only the new ones are heard', (tester) async {
      phone.closing = answer;
      final home = <DriverLocation>[], trip = <DriverLocation>[];
      service.watchPosition().listen(home.add);
      service.watchPosition(distanceFilterMeters: 0).listen(trip.add);
      await tester.pump();
      expect(phone.starts, 2);
      var ended = 0;
      // The second one is asked meanwhile and waits its turn.
      for (var i = 0; i < 2; i++) {
        unawaited(DriverLocationService.reopenStreams().then((_) => ended++));
      }
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(ended, 2);
      expect(phone.starts, 6);
      for (final stream in phone.heard) {
        stream.add(_position(5));
      }
      await tester.pump();
      expect(home, hasLength(1), reason: 'never two streams at once');
      expect(trip, hasLength(1));
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final own in [true, false]) {
    testWidgets('the sender opens its stream again although '
        '${own ? 'its old one' : 'the others'} never close', (tester) async {
      var now = DateTime.utc(2026, 12, 23, 12);
      if (own) phone.closing = never;
      phone.answers.addAll(
        List.filled(9, () async => throw TimeoutException('nothing')),
      );
      final reporter = sender(() => now, reopen: own ? null : never)..start();
      await tester.pump();
      expect(phone.starts, 1);
      now = now.add(const Duration(seconds: 30));
      unawaited(reporter.sendNow());
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(phone.starts, 2);
      reporter.stop();
      await tester.pump(const Duration(seconds: 6));
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('closed before the phone said that location is allowed: the '
      'late answer opens nothing', (tester) async {
    final asked = phone.permission = Completer<LocationPermission>();
    final sub = service.watchPosition().listen((_) {});
    await tester.pump();
    var closed = false;
    unawaited(sub.cancel().then((_) => closed = true));
    await tester.pump(const Duration(seconds: 3));
    expect(closed, isTrue);
    asked.complete(LocationPermission.whileInUse);
    await tester.pump(const Duration(seconds: 1));
    expect(phone.starts, 0, reason: 'a stream nobody hears');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('back in front with a silent stream: it is started again; a '
      'talking one is left alone', (tester) async {
    var now = DateTime.now();
    DriverLocationService.clock = () => now;
    await tester.runAsync(() => listen(0));
    Future<void> away(Duration time) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = now.add(time);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.runAsync(pumpEventQueue);
    }

    await away(const Duration(seconds: 2));
    expect(phone.starts, 1);
    await away(const Duration(minutes: 5));
    expect(phone.starts, 2);
    debugDefaultTargetPlatformOverride = null;
  });
}
