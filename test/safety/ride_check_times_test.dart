// Ride Check times, false alarms, lost questions and texts, driver app
// (contract 0.18.233 `contract.json#onTrip.rideCheck`).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/driver_config_parts.dart';
import 'package:movera/core/contracts/server_clock.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/safety/demo_safety_alert_repository.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_controller.dart';
import 'package:movera/core/safety/ride_check_detector.dart';
import 'package:movera/core/safety/ride_check_gate.dart';
import 'package:movera/core/safety/ride_check_log.dart';
import 'package:movera/core/safety/ride_check_services.dart';
import 'package:movera/core/safety/safety_alert_repository.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/route_change_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

final _t0 = DateTime.utc(2026, 12, 22, 10);
const _pickup = GeoPoint(59.3326, 18.0649);

GeoPoint _at({double north = 0, double east = 0}) => GeoPoint(
  _pickup.latitude + north / 111195,
  _pickup.longitude + east / (111195 * 0.51),
);

DateTime _s(int seconds) => _t0.add(Duration(seconds: seconds));

RideCheckAdminConfig _zone(Map<String, Object?> rideCheck) {
  DriverConfigParts.fromJson({'rideCheck': rideCheck}, 'SEK').apply();
  return RideCheckAdminConfig.current;
}

RideCheckDetector _detector([RideCheckRules rules = const RideCheckRules()]) =>
    RideCheckDetector(rules: rules)..startTrip(_t0);

final _contract =
    jsonDecode(File('contracts/contract.json').readAsStringSync())
        as Map<String, dynamic>;
Map<String, dynamic> get _rideCheck =>
    (_contract['onTrip'] as Map<String, dynamic>)['rideCheck']
        as Map<String, dynamic>;

/// Never answers: this phone has no GPS now.
class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async =>
      throw StateError('no gps');

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

RideCheckServices _services({Stream<DateTime>? hardStops}) => RideCheckServices(
  alerts: DemoSafetyAlertRepository(),
  log: MemoryRideCheckLog(),
  hardStops: hardStops,
  launch: (_) async => true,
);

const _trip = SafetyAlertTrip(
  tripId: 't1',
  riderName: 'Rider',
  riderRating: 5,
  pickup: 'A',
  dropoff: 'B',
  fare: '1 kr',
  category: 'Movera',
  driverName: 'Driver',
  vehicle: 'Car',
  plate: 'ABC 123',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    RideCheckAdminConfig.current = const RideCheckAdminConfig();
  });
  tearDown(() {
    RideCheckAdminConfig.current = const RideCheckAdminConfig();
    ServerClock.reset();
  });

  group('the zone decides', () {
    test('no numbers from the server: the contract defaults', () {
      const config = RideCheckAdminConfig();
      expect(config.longStopMinutes, 15);
      expect(config.finishFarFromDropoffMeters, 5000);
      expect(config.offRouteKm, 2);
      final rules = RideCheckRules.fromAdmin(config);
      expect(rules.longer, isFalse);
      expect(rules.longStop && rules.offRoute && rules.droppedFar, isTrue);
      expect(rules.possibleCrash, isTrue);
    });

    test('a number outside the contract range reads as the default', () {
      final low = _zone({
        'stopMinutes': 0,
        'offRouteKm': 0.4,
        'endFarMeters': 99,
      });
      expect(low.longStopMinutes, 15);
      expect(low.offRouteKm, 2);
      expect(low.finishFarFromDropoffMeters, 5000);
      final high = _zone({
        'stopMinutes': 31,
        'offRouteKm': 21,
        'endFarMeters': 20001,
      });
      expect(high.longStopMinutes, 15);
      expect(high.offRouteKm, 2);
      expect(high.finishFarFromDropoffMeters, 5000);
      expect(_zone({'endFarMeters': 20000}).finishFarFromDropoffMeters, 20000);
    });

    test('each switch stops its own reason; the old names are not read', () {
      RideCheckRules rules(Map<String, Object?> zone) =>
          RideCheckRules.fromAdmin(_zone(zone));
      expect(rules({'farCheckOn': false}).droppedFar, isFalse);
      expect(rules({'farCheckOn': false}).longStop, isTrue);
      expect(rules({'stopCheckOn': false}).longStop, isFalse);
      expect(rules({'routeCheckOn': false}).offRoute, isFalse);
      expect(rules({'crashCheckOn': false}).possibleCrash, isFalse);
      expect(rules({'longerCheckOn': true}).longer, isTrue);
      final old = rules({
        'farOn': false,
        'stopOn': false,
        'routeOn': false,
        'crashOn': false,
        'longerOn': true,
      });
      expect(old.droppedFar && old.longStop && old.offRoute, isTrue);
      expect(old.possibleCrash, isTrue);
      expect(old.longer, isFalse);
    });

    test('"on: false" stops every reason', () {
      final rules = RideCheckRules.fromAdmin(
        _zone({'on': false, 'longerCheckOn': true, 'crashCheckOn': true}),
      );
      expect(
        rules.droppedFar ||
            rules.longStop ||
            rules.offRoute ||
            rules.longer ||
            rules.possibleCrash,
        isFalse,
      );
    });
  });

  group('false alarms', () {
    test('standing time ends at the newest position: it never grows on the '
        'clock alone', () {
      // A red light, then the GPS stops and the car drives on.
      final detector = RideCheckDetector()..startTrip(_t0);
      final car = _at();
      detector.observe(car, _t0);
      detector.observe(car, _t0.add(const Duration(seconds: 30)));
      for (var minute = 1; minute <= 30; minute++) {
        final now = _t0.add(Duration(minutes: minute));
        // The same position with the same time comes again.
        expect(
          detector.observe(car, _t0.add(const Duration(seconds: 30))),
          isNull,
        );
        expect(detector.tick(now), isNull, reason: '$minute min');
      }
      // A new position at the same place: it did stand there.
      expect(
        detector.observe(car, _t0.add(const Duration(minutes: 31)))?.trigger,
        RideCheckTrigger.longStop,
      );
    });

    test('off route needs two positions in a row, 10 s apart', () {
      final detector = _detector()
        ..planLeg('0', [_at(), _at(north: 9000)], 3000, wholeTrip: true);
      final away = _at(north: 1000, east: 4000);
      expect(detector.observe(_at(north: 1000), _s(0)), isNull);
      expect(detector.observe(away, _s(1)), isNull);
      expect(detector.observe(_at(north: 1100), _s(2)), isNull);
      expect(detector.observe(away, _s(12)), isNull, reason: 'in a row');
      expect(detector.observe(away, _s(21)), isNull, reason: '9 s apart');
      expect(
        detector.observe(away, _s(22))?.trigger,
        RideCheckTrigger.offRoute,
      );
    });

    // Job 36 (L-OFFROUTE-SIDEWAYS), owner choice (a) 2026-12-22 22:09: the
    // app stays as it is. With no road line only the server asks (D14), so
    // the driver gets one question, never two. This pins the app's side.
    test('job 36: with no road line the app itself never asks, also with '
        'the car 3 km to the side for long', () {
      final detector = _detector(); // no road line came: no planLeg
      final aside = _at(north: 4000, east: 3000);
      expect(detector.observe(_at(north: 500), _s(0)), isNull);
      for (var t = 60; t <= 1800; t += 15) {
        expect(
          detector.observe(aside, _s(t))?.trigger,
          isNot(RideCheckTrigger.offRoute),
          reason: 'only the server asks without a road line',
        );
      }
    });

    test('a new route after a change replaces the plan', () {
      final detector = _detector()
        ..planLeg('0', [_at(), _at(north: 9000)], 3000, wholeTrip: true)
        ..planLeg('0-chg_1', [_at(), _at(east: 9000)], 3000, wholeTrip: true);
      expect(detector.observe(_at(east: 4000), _s(300)), isNull);
      expect(detector.observe(_at(east: 4100), _s(320)), isNull);
    });

    test('a traffic jam makes the trip longer: asked only when Movera '
        'turned that check on', () {
      RideCheckEvent? jam(RideCheckRules rules) {
        final detector = _detector(rules)
          ..planLeg('0', [_at(), _at(north: 10000)], 600, wholeTrip: true);
        RideCheckEvent? event;
        for (var s = 0; s <= 960; s += 10) {
          event ??= detector.observe(_at(north: s * 5), _s(s));
        }
        return event;
      }

      expect(jam(const RideCheckRules()), isNull);
      expect(
        jam(const RideCheckRules(longer: true))?.trigger,
        RideCheckTrigger.offRoute,
      );
    });

    test('the end of the ride: 1 km more for each minute the position is '
        'old', () {
      RideCheckEvent? end(double meters, Duration age) => _detector().finish(
        driver: _at(north: meters),
        dropoff: _at(),
        dropoffAddress: 'B',
        at: _s(600),
        age: age,
      );
      expect(end(5100, Duration.zero)?.trigger, RideCheckTrigger.droppedFar);
      expect(end(4900, Duration.zero), isNull);
      expect(end(6900, const Duration(minutes: 2)), isNull);
      expect(end(7100, const Duration(minutes: 2)), isNotNull);
    });

    test('job 31 (L-FAR-FINISH-OLD-POSITION): an old position gets at most '
        '5 km more in all', () {
      RideCheckEvent? end(double meters, int minutes) => _detector().finish(
        driver: _at(north: meters),
        dropoff: _at(),
        dropoffAddress: 'B',
        at: _s(600),
        age: Duration(minutes: minutes),
      );
      // The zone gives 5 km; 1 km per minute of age, never past 5 km more.
      expect(end(6900, 2), isNull);
      expect(end(7100, 2)?.trigger, RideCheckTrigger.droppedFar);
      expect(end(9900, 5), isNull);
      expect(end(10100, 5)?.trigger, RideCheckTrigger.droppedFar);
      expect(end(9900, 6), isNull);
      expect(end(10100, 6)?.trigger, RideCheckTrigger.droppedFar);
      expect(end(10100, 30)?.trigger, RideCheckTrigger.droppedFar);
      expect(end(34000, 30)?.trigger, RideCheckTrigger.droppedFar);
    });

    test('a car waiting up to 300 m from a stop or the drop-off is at a '
        'planned stop', () {
      expect(RideCheckRules.plannedStopRadiusMeters, 300);
    });
  });

  group('a server question behind an open card', () {
    late RideCheckController controller;
    RideCheckEvent event(RideCheckTrigger trigger) =>
        RideCheckDetector().demo(trigger, _t0, destination: 'B');
    setUp(
      () => controller = RideCheckController(
        services: _services(),
        tripId: 't1',
        tripDetails: () => _trip,
      ),
    );
    tearDown(() => controller.dispose());

    testWidgets('opens when that card is answered, and no offer comes '
        'between', (tester) async {
      var brought = 0;
      final own = controller.open(event(RideCheckTrigger.longStop));
      await tester.pump(const Duration(seconds: 2));
      controller.serverAsked(
        event(RideCheckTrigger.offRoute),
        checkId: 'srv_1',
        stillOpen: () => true,
        onOpen: () => brought++,
      );
      expect(controller.event!.trigger, RideCheckTrigger.longStop);
      var closedGate = false;
      void watch() => closedGate |= !RideCheckGate.open;
      RideCheckGate.listenable.addListener(watch);
      unawaited(controller.imOk());
      await tester.pump();
      await own;
      var answered = false;
      unawaited(controller.waitingAnswered.then((_) => answered = true));
      await tester.pump(const Duration(seconds: 2));
      expect(controller.record!.id, 'srv_1');
      expect(controller.phase, RideCheckPhase.card);
      expect(brought, 1);
      expect(closedGate, isFalse);
      expect(answered, isFalse, reason: 'Finish waits for both answers');
      RideCheckGate.listenable.removeListener(watch);
      unawaited(controller.imOk());
      await tester.pump(const Duration(seconds: 1));
      expect(answered, isTrue);
      expect(controller.active, isFalse);
      expect(RideCheckGate.open, isFalse);
    });

    testWidgets('job 36: the server\'s off-route question opens once', (
      tester,
    ) async {
      var brought = 0;
      controller.serverAsked(
        event(RideCheckTrigger.offRoute),
        checkId: 'srv_side',
        stillOpen: () => true,
        onOpen: () => brought++,
      );
      await tester.pump(const Duration(seconds: 2));
      expect(controller.record!.id, 'srv_side');
      expect(brought, 1);
      unawaited(controller.imOk());
      await tester.pump(const Duration(seconds: 2));
      expect(controller.active, isFalse, reason: 'no second question');
      expect(brought, 1);
    });

    testWidgets('never holds Finish for ever: its answer time passes on the '
        'open card, nobody answers', (tester) async {
      var open = true;
      final own = controller.open(event(RideCheckTrigger.droppedFar));
      await tester.pump(const Duration(seconds: 2));
      controller.serverAsked(
        event(RideCheckTrigger.longStop),
        checkId: 'srv_1',
        stillOpen: () => open,
      );
      unawaited(controller.imOk());
      await tester.pump();
      await own;
      // What Finish does after its own question.
      var finished = false;
      unawaited(controller.waitingAnswered.then((_) => finished = true));
      await tester.pump(const Duration(seconds: 60));
      expect(controller.record!.id, 'srv_1');
      expect(finished, isFalse, reason: 'there is still time to answer');
      open = false;
      await tester.pump(const Duration(seconds: 2));
      expect(finished, isTrue);
      expect(controller.active, isTrue, reason: 'the card can be answered');
    });

    testWidgets('never holds Finish for ever: its answer time passed behind '
        'the other card', (tester) async {
      var open = true;
      final own = controller.open(event(RideCheckTrigger.droppedFar));
      await tester.pump(const Duration(seconds: 2));
      controller.serverAsked(
        event(RideCheckTrigger.longStop),
        checkId: 'srv_1',
        stillOpen: () => open,
      );
      await tester.pump(const Duration(seconds: 60));
      open = false;
      unawaited(controller.imOk());
      await tester.pump();
      await own;
      var finished = false;
      unawaited(controller.waitingAnswered.then((_) => finished = true));
      await tester.pump(const Duration(seconds: 1));
      expect(finished, isTrue);
      expect(controller.active, isFalse);
    });

    testWidgets('is not shown when it is over meanwhile', (tester) async {
      var open = true;
      unawaited(controller.open(event(RideCheckTrigger.longStop)));
      await tester.pump(const Duration(seconds: 2));
      controller.serverAsked(
        event(RideCheckTrigger.offRoute),
        checkId: 'srv_1',
        stillOpen: () => open,
      );
      open = false;
      unawaited(controller.imOk());
      await tester.pump(const Duration(seconds: 1));
      await controller.waitingAnswered;
      expect(controller.active, isFalse);
      expect(RideCheckGate.open, isFalse);
    });
  });

  group('the trip screen', () {
    late StreamController<DateTime> hardStops;
    late MemoryDriverRealtime realtime;

    Future<void> frames(WidgetTester tester, [int count = 16]) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pumpTrip(WidgetTester tester) async {
      final maps = GoogleMapsFlutterPlatform.instance;
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
      addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      hardStops = StreamController<DateTime>.broadcast();
      addTearDown(hardStops.close);
      realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => MaterialApp(
            home: AcceptRide(
              tripId: 't1',
              initialStage: ActiveRideStage.onTrip,
              activeRideRepository: MemoryActiveRideRepository(),
              realtime: realtime,
              rideCheck: _services(hardStops: hardStops.stream),
            ),
          ),
        ),
      );
      await frames(tester);
    }

    void ask(String id, DateTime serverNow, {String trigger = 'long_stop'}) =>
        realtime.emit(
          tripId: 't1',
          kind: DriverRealtimeKind.tripProjection,
          status: TripStatus.inTrip,
          projection: {
            'tripId': 't1',
            'version': 5,
            'status': 'in_trip',
            'dropoff': {'lat': 59.3326, 'lng': 18.0649, 'address': 'B'},
            'rideCheck': {
              'checkId': id,
              'trigger': trigger,
              'askedAt': serverNow.toIso8601String(),
              'answerBy': serverNow
                  .add(const Duration(minutes: 2))
                  .toIso8601String(),
              'answers': <String, Object?>{},
            },
          },
        );
    final line = find.byKey(const ValueKey('ride-check-reason'));
    Finder reason(String key) => find.descendant(
      of: line,
      matching: find.text(
        ((_rideCheck['texts'] as Map)[key] as Map)['en'] as String,
        findRichText: true,
      ),
    );

    testWidgets('the server asks while the own card is open: the driver '
        'answers both', (tester) async {
      await pumpTrip(tester);
      hardStops.add(DateTime.now());
      await frames(tester, 30);
      expect(line, findsOneWidget);
      ask('srv_1', DateTime.now().toUtc());
      await frames(tester, 30);
      await tester.tap(find.byKey(const ValueKey('ride-check-ok')));
      await frames(tester, 30);
      expect(reason('long_stop'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ride-check-ok')));
      await frames(tester, 30);
      expect(line, findsNothing);
      await tester.pumpWidget(const SizedBox());
      await frames(tester, 30);
    });

    for (final (name, off) in const [
      ('fast', Duration(minutes: -5)),
      ('slow', Duration(minutes: 5)),
    ]) {
      testWidgets('a phone clock 5 min $name: a new question opens, an old '
          'one does not', (tester) async {
        // Learned from an API answer, as a live build does.
        await tester.runAsync(() async {
          final api = ApiClient(
            client: MockClient(
              (_) async => http.Response(
                '{}',
                200,
                headers: {
                  'content-type': 'application/json',
                  'date': HttpDate.format(DateTime.now().add(off)),
                },
              ),
            ),
            baseUri: Uri.parse('https://api.test.movera.se'),
            tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
          );
          await api.get('/api/v1/driver/config');
        });
        await pumpTrip(tester);
        final serverNow = DateTime.now().toUtc().add(off);
        ask('srv_old', serverNow.subtract(const Duration(minutes: 3)));
        await frames(tester);
        expect(line, findsNothing);
        ask('srv_new', serverNow, trigger: 'off_route');
        await frames(tester);
        expect(reason('off_route'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await frames(tester);
      });
    }
  });

  test('a question already answered, over or alerted does not open', () {
    TripRideCheck check(Map<String, Object?> more) => TripRideCheck.tryParse({
      'checkId': 'srv_1',
      'trigger': 'long_stop',
      'askedAt': _t0.toIso8601String(),
      'answerBy': _s(120).toIso8601String(),
      ...more,
    })!;
    expect(check({}).openForDriver(_s(60)), isTrue);
    expect(check({}).openForDriver(_s(121)), isFalse);
    expect(
      check({
        'answers': {'driver': 'ok'},
      }).openForDriver(_s(60)),
      isFalse,
    );
    expect(
      check({
        'answers': {'rider': 'ok'},
      }).openForDriver(_s(60)),
      isTrue,
    );
    expect(
      check({'alertedAt': _s(120).toIso8601String()}).openForDriver(_s(60)),
      isFalse,
    );
  });

  group('a standing phone keeps sending its last position', () {
    late DateTime now;
    late List<List<Object?>> batches;
    late bool onBoard;

    LiveLocationReporter reporter() => LiveLocationReporter(
      api: ApiClient(
        client: MockClient((request) async {
          batches.add(
            (jsonDecode(request.body) as Map<String, dynamic>)['fixes'] as List,
          );
          return http.Response(
            '{"accepted": 0}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
      location: _NoGps(),
      every: const Duration(hours: 1),
      now: () => now,
      restampHeldFix: false,
      riderOnBoard: () => onBoard,
    );
    Map<String, Object?> fix({bool moving = false}) => {
      'lat': 59.33,
      'lng': 18.06,
      'accuracy': 5.0,
      'moving': moving,
      'measuredAt': _t0.toIso8601String(),
    };
    setUp(() {
      now = _t0;
      batches = [];
      onBoard = true;
    });

    test('with the rider on board also after 10 min, unchanged', () async {
      final r = reporter();
      await r.sendNow(first: fix());
      now = _s(16 * 60);
      expect(await r.sendNow(), isTrue);
      expect(batches.last, [fix()]);
    });

    test('not without a rider, and not a position of a moving car', () async {
      onBoard = false;
      final free = reporter();
      await free.sendNow(first: fix());
      now = _s(16 * 60);
      expect(await free.sendNow(), isFalse);
      now = _t0;
      onBoard = true;
      final driving = reporter();
      await driving.sendNow(first: fix(moving: true));
      now = _s(16 * 60);
      expect(await driving.sendNow(), isFalse);
      expect(batches, hasLength(2));
    });
  });

  group('texts', () {
    for (final code in const ['en', 'sv', 'fr']) {
      final l = lookupAppLocalizations(Locale(code));
      test('$code: the contract words, without a number', () {
        final texts = _rideCheck['texts'] as Map<String, dynamic>;
        // This app writes a French "?" after a space that does not break.
        String word(String key) =>
            ((texts[key] as Map)[code] as String).replaceAll(' ?', '\u00a0?');
        expect(l.isEverythingOkQuestion, word('title'));
        expect(l.iMOk, word('ok'));
        for (final (key, own) in [
          ('long_stop', const RideCheckReason.longStop(16, 'Main street')),
          ('dropped_far', RideCheckReason.droppedFar(5400, 'Main square')),
          ('off_route', RideCheckReason.offRoute(2400, 'Main square')),
        ]) {
          expect(own.textIn(l), word(key));
          final (_, server) = serverRideCheckReason(
            TripRideCheck(checkId: 'srv_1', trigger: key),
          );
          expect(server.textIn(l), word(key));
          expect(server.number, isNull, reason: 'a setting is not measured');
        }
        expect(
          const RideCheckReason.longer(60).textIn(l),
          isNot(contains(RegExp(r'\d|%'))),
        );
      });

      test('$code: the safety page promises no crash check', () {
        final text = l.safetyRideCheckExplained;
        expect(
          text.toLowerCase(),
          isNot(
            contains(
              RegExp('hard stop|crash|inbromsning|krock|freinage|accident'),
            ),
          ),
        );
        expect(text, isNot(contains(RegExp(r'\d'))));
        expect(text, contains(l.isEverythingOkQuestion));
      });
    }
  });
}
