import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';

/// Plan job 21 (contract `longRide`, owner 2026-12-19: "if he accept, the
/// price need to be updated also on the driver side"; no answer = nothing
/// changes): what the driver sees on the ride.
const _trip = 'job21';

Map<String, dynamic> _sek(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> _ride({
  String? state,
  int fare = 30000,
  int version = 9,
  String askId = 'ask_1',
}) => {
  'tripId': _trip,
  'version': version,
  'status': 'in_trip',
  'kind': 'live',
  'startedAt': '2026-12-22T09:50:00Z',
  'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Sergels torg'},
  'dropoff': {'lat': 59.3143, 'lng': 18.0735, 'address': 'Medborgarplatsen'},
  'rider': {'firstName': 'Camille'},
  'fare': _sek(fare),
  if (state != null)
    'longRide': {
      'askId': askId,
      'state': state,
      'agreedPrice': _sek(30000),
      'maxPrice': _sek(42000),
      'askedAt': '2026-12-22T10:20:00Z',
      'answeredAt': '2026-12-22T10:21:00Z',
    },
};

Future<void> _frames(WidgetTester t, [int count = 16]) async {
  for (var i = 0; i < count; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<MemoryDriverRealtime> _open(WidgetTester t) async {
  // Not the demo's next offer, which would stand over the ride.
  final before = DriverRuntimeConfig.current;
  DriverRuntimeConfig.current = const DriverRuntimeConfig(
    simulatedArrival: false,
    externalRouting: false,
    skipAccountActivation: false,
    liveMapTicker: false,
    reservationPopup: false,
    islandHint: false,
  );
  addTearDown(() => DriverRuntimeConfig.current = before);
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final realtime = MemoryDriverRealtime();
  addTearDown(realtime.dispose);
  await t.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: AcceptRide(
          tripId: _trip,
          riderName: 'Camille',
          initialStage: ActiveRideStage.onTrip,
          activeRideRepository: MemoryActiveRideRepository(),
          realtime: realtime,
        ),
      ),
    ),
  );
  await _frames(t);
  return realtime;
}

Future<void> _send(
  WidgetTester t,
  MemoryDriverRealtime realtime,
  Map<String, dynamic> ride,
) async {
  realtime.emit(
    tripId: _trip,
    kind: DriverRealtimeKind.tripProjection,
    status: TripStatus.inTrip,
    projection: ride,
  );
  await _frames(t);
}

/// Every text on the screen, joined.
String _texts(WidgetTester t) => [
  for (final text in t.widgetList<RichText>(find.byType(RichText)))
    text.text.toPlainText(),
].join('\n');

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['JOB21_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await load('Roboto', [
    for (final w in ['Regular', 'Medium', 'Bold', 'Black'])
      '$dir/Roboto-$w.ttf',
  ]);
  await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
}

final _notice = find.byKey(const ValueKey('meter-change-notice'));

Future<void> _leave(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await _frames(t, 40);
}

const _words = {
  'en':
      'The rider accepted a price up to 420,00 kr. '
      'The final price shows at the end.',
  'sv':
      'Resenären har godkänt ett pris upp till 420,00 kr. '
      'Slutpriset visas i slutet.',
  'fr':
      "Le passager a accepté un prix jusqu'à 420,00 kr. "
      "Le prix final s'affiche à la fin.",
};

String _plain(String text) => text.replaceAll('\u00a0', ' ');

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => throw StateError('no');
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    await _fonts();
  });
  tearDown(() {
    InMemoryWaybillRepository.instance.reset();
    DriverAppTexts.reset();
  });

  for (final MapEntry(key: language, value: words) in _words.entries) {
    testWidgets('the rider accepted: the notice, 8 seconds, once '
        '($language)', (t) async {
      DriverAppTexts.language = language;
      final realtime = await _open(t);
      await _send(t, realtime, _ride());
      expect(_notice, findsNothing);
      // The demo's own next offer stands over the ride: put away.
      await t.pump(const Duration(seconds: 3));
      await _frames(t);
      final deny = find.text(
        {'en': 'Deny', 'sv': 'Neka', 'fr': 'Refuser'}[language]!,
      );
      if (deny.evaluate().isNotEmpty) await t.tap(deny.first);
      await _frames(t);
      await _shot(t, 'before-$language');
      await _send(t, realtime, _ride(state: 'accepted'));
      expect(_plain(_texts(t)), contains(words));
      await _shot(t, 'accepted-$language');
      await t.pump(const Duration(milliseconds: 6500));
      expect(_notice, findsOneWidget, reason: 'longer than 5 seconds');
      await t.pump(const Duration(seconds: 1));
      expect(_notice, findsNothing, reason: 'gone after 8 seconds');
      // The same answer again (every later reading carries it).
      for (var i = 0; i < 3; i++) {
        await _send(t, realtime, _ride(state: 'accepted', version: 10 + i));
        expect(_notice, findsNothing);
      }
      await _leave(t);
    });
  }

  testWidgets('nothing without the server\'s word (off, or measure only), '
      'nor for any other answer', (t) async {
    final realtime = await _open(t);
    await _send(t, realtime, _ride());
    for (final state in const [
      null,
      'open',
      'continued',
      'declined',
      'ended',
      'closed',
      'something_new',
    ]) {
      await _send(t, realtime, _ride(state: state));
      expect(_notice, findsNothing, reason: '$state');
      expect(_texts(t), isNot(contains('420')), reason: '$state');
    }
    await _leave(t);
  });

  testWidgets('accepted while the app was away: told when he is back', (
    t,
  ) async {
    final realtime = await _open(t);
    await _send(t, realtime, _ride());
    void state(AppLifecycleState s) =>
        t.binding.handleAppLifecycleStateChanged(s);
    addTearDown(t.binding.resetInternalState);
    state(AppLifecycleState.inactive);
    state(AppLifecycleState.hidden);
    state(AppLifecycleState.paused);
    // Heard while away (before the stream stops, or by a late reading).
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.inTrip,
      projection: _ride(state: 'accepted'),
    );
    await _frames(t, 40);
    expect(_notice, findsNothing, reason: 'nobody looks');
    await t.pump(const Duration(seconds: 20));
    state(AppLifecycleState.hidden);
    state(AppLifecycleState.inactive);
    state(AppLifecycleState.resumed);
    await _frames(t);
    expect(_plain(_texts(t)), contains(_words['en']));
    await _leave(t);
  });

  testWidgets('accepted while the app was closed: told once, at the next '
      'start, and not at the start after it', (t) async {
    for (final told in const [false, true]) {
      final realtime = await _open(t);
      await _send(t, realtime, _ride(state: 'accepted'));
      expect(_notice, told ? findsNothing : findsOneWidget);
      await _leave(t);
    }
    // Another question is told again.
    final realtime = await _open(t);
    await _send(t, realtime, _ride(state: 'accepted', askId: 'ask_2'));
    expect(_notice, findsOneWidget);
    await _leave(t);
  });

  testWidgets('a changed fare says "New price" for 5 seconds, as before', (
    t,
  ) async {
    final realtime = await _open(t);
    await _send(t, realtime, _ride());
    await _send(t, realtime, _ride(fare: 42000, version: 10));
    expect(_plain(_texts(t)), contains('New price: 420,00 kr'));
    await t.pump(const Duration(milliseconds: 4500));
    expect(_notice, findsNothing);
    await _leave(t);
  });

  testWidgets('at the end: the cash to collect and the finished ride show '
      'the server\'s final price, not the agreed one, not the highest', (
    t,
  ) async {
    http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
    final sent = <Map<String, dynamic>>[];
    // Agreed 300, accepted up to 420, the real price 380.
    final lines = [
      {'code': 'base', 'amount': _sek(30000)},
      {'code': 'delay', 'amount': _sek(8000)},
    ];
    final client = MockClient((r) async {
      final path = r.url.path;
      if (path.endsWith('/events')) return http.Response('', 503);
      if (r.method == 'GET' && path == '/api/v1/trips/$_trip') {
        return json(_ride(state: 'accepted'));
      }
      if (path.endsWith('/complete-preview')) {
        return json({
          'previewId': 'cpv_1',
          'tripId': _trip,
          'total': _sek(38000),
          'cashDue': _sek(38000),
          'driverEarnings': _sek(30400),
          'earlyEnd': false,
          'fareLines': lines,
        });
      }
      if (r.method == 'POST' && path.endsWith('/complete')) {
        sent.add(jsonDecode(r.body) as Map<String, dynamic>);
        return json({
          ..._ride(state: 'accepted', fare: 38000, version: 12),
          'status': 'completed',
          'fareLines': lines,
          'driverEarnings': _sek(30400),
          'commission': _sek(7600),
          'moveraKeepsNow': _sek(7600),
          'driverTotal': _sek(30400),
          'paymentMethod': 'cash',
        });
      }
      return json({'code': 'not_found', 'message': 'No.'}, 404);
    });
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.example.test');
    final api = ApiClient(client: client, baseUri: origin, tokens: tokens);
    final live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    addTearDown(() async {
      LiveDriverServices.instance = null;
      await live.dispose();
    });
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    await t.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        account: DriverAccountSession(repository: DriverAccountRepository(api)),
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            home: AcceptRide(
              tripId: _trip,
              initialStage: ActiveRideStage.onTrip,
              riderName: 'Camille',
              fare: '240,00 kr',
              riderFare: '300,00 kr',
              paidByCash: true,
              cashToCollect: '300,00 kr',
              locationRepository: _NoGps(),
              activeRideRepository: MemoryActiveRideRepository(),
              sessionController: session,
              waybillRepository: InMemoryWaybillRepository.instance,
            ),
          ),
        ),
      ),
    );
    await _frames(t, 240);
    t
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await _frames(t);
    await t.tap(find.byKey(const ValueKey<String>('active-ride-finish-trip')));
    await _frames(t, 2);
    final collect = find.byKey(
      const ValueKey<String>('active-ride-collect-cash'),
    );
    await t.ensureVisible(collect);
    await t.tap(collect);
    await _frames(t, 10);
    final cash = find.byKey(const ValueKey<String>('cash-collect-case'));
    String inCash() => [
      for (final text in t.widgetList<RichText>(
        find.descendant(of: cash, matching: find.byType(RichText)),
      ))
        _plain(text.text.toPlainText()),
    ].join('\n');
    expect(inCash(), contains('380,00 kr'));
    // The highest price never stands over the final one.
    expect(_notice, findsNothing);
    expect(_texts(t), isNot(contains('420')));
    expect(inCash(), isNot(contains('300,00')));
    expect(inCash(), isNot(contains('420,00')));
    await _shot(t, 'collect');
    await t.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    await _frames(t, 40);
    expect(sent.single['cashCollected'], _sek(38000));
    final done = _plain(_texts(t));
    await _shot(t, 'completed');
    expect(done, contains('380,00'));
    expect(done, isNot(contains('300,00')));
    expect(done, isNot(contains('420,00')));
    // Contract longRide.driverLine: a part of the total, right under it.
    final longer = find.byKey(
      const ValueKey<String>('ride-completed-longer-ride'),
    );
    expect(_plain(t.widget<Text>(longer).data!), '80,00 kr');
    expect(find.textContaining('of which longer ride'), findsOneWidget);
    final total = find.byKey(const ValueKey<String>('ride-completed-total'));
    final fee = find.byKey(const ValueKey<String>('ride-completed-commission'));
    expect(t.getCenter(longer).dy, greaterThan(t.getCenter(total).dy));
    expect(t.getCenter(longer).dy, lessThan(t.getCenter(fee).dy));
    await _leave(t);
  });

  group('on the app\'s real stream', () {
    testWidgets('after the driver\'s own Start: the answer comes without a '
        'version change and is not taken for the echo of Start', (t) async {
      final server = await _Server.open(t, ownStart: true);
      await server.say(t, _ride(state: 'accepted'));
      expect(_plain(_texts(t)), contains(_words['en']));
      // The same again, on a later event: not a second time.
      await t.pump(const Duration(seconds: 9));
      await server.say(t, _ride(state: 'accepted'));
      expect(_notice, findsNothing);
      await _leave(t);
    });

    testWidgets('accepted while away: told when he is back, from a fresh '
        'answer', (t) async {
      final server = await _Server.open(t);
      await server.away(t);
      await server.say(t, _ride(state: 'accepted'));
      expect(_notice, findsNothing);
      await server.back(t);
      expect(_plain(_texts(t)), contains(_words['en']));
      await _leave(t);
    });

    for (final over in const ['completed', 'cancelled_by_rider']) {
      testWidgets('accepted while away, and the ride is $over when he is '
          'back: nothing shows, not for a moment', (t) async {
        final server = await _Server.open(t);
        await server.away(t);
        await server.say(t, _ride(state: 'accepted'));
        // It ended while the stream was down: not heard yet.
        server.trip = {
          ..._ride(state: 'accepted', version: 12),
          'status': over,
        };
        var seen = false;
        await server.back(t, () => seen |= _notice.evaluate().isNotEmpty);
        expect(seen, isFalse);
        // Then the stream says it too.
        await server.say(t, server.trip, () {
          seen |= _notice.evaluate().isNotEmpty;
        });
        expect(seen, isFalse);
        await _leave(t);
      });
    }

    testWidgets('no answer when he is back: nothing shows; the next word '
        'of the server tells it', (t) async {
      final server = await _Server.open(t);
      await server.away(t);
      await server.say(t, _ride(state: 'accepted'));
      server.down = true;
      await server.back(t);
      expect(_notice, findsNothing);
      server.down = false;
      await server.say(t, _ride(state: 'accepted', version: 10));
      expect(_plain(_texts(t)), contains(_words['en']));
      await _leave(t);
    });
  });
}

/// A fake server under the app's own stream reader and trip commands.
class _Server {
  _Server._();

  Map<String, dynamic> trip = _ride();
  bool down = false;
  int _sequence = 10;
  final _streams = <StreamController<List<int>>>[];

  static Future<_Server> open(WidgetTester t, {bool ownStart = false}) async {
    final server = _Server._();
    if (ownStart) server.trip = {..._ride(version: 7), 'status': 'arrived'};
    final client = MockClient.streaming((request, _) async {
      if (request.url.path.endsWith('/events')) {
        final stream = StreamController<List<int>>();
        server._streams.add(stream);
        return http.StreamedResponse(stream.stream, 200);
      }
      final path = request.url.path;
      http.StreamedResponse json(Object body, [int status = 200]) =>
          http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode(body))),
            status,
            headers: {'content-type': 'application/json'},
          );
      if (server.down) return json({'code': 'x', 'message': 'x'}, 503);
      if (path.endsWith('/board')) {
        server.trip = {..._ride(version: 8), 'status': 'rider_onboard'};
        return json(server.trip);
      }
      if (path.endsWith('/start')) {
        server.trip = _ride();
        return json(server.trip);
      }
      if (path == '/api/v1/trips/$_trip') return json(server.trip);
      return json({'code': 'not_found', 'message': 'No.'}, 404);
    });
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.example.test');
    final live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
    addTearDown(() async {
      LiveDriverServices.instance = null;
      await live.dispose();
    });
    live.trips.observe(server.trip);
    if (ownStart) {
      final started = live.trips.start(_trip);
      await t.pump();
      expect((await started).ok, isTrue);
    }
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: AcceptRide(
            tripId: _trip,
            riderName: 'Camille',
            initialStage: ActiveRideStage.onTrip,
            locationRepository: _NoGps(),
            activeRideRepository: MemoryActiveRideRepository(),
          ),
        ),
      ),
    );
    await _frames(t, 40);
    expect(server._streams, isNotEmpty);
    return server;
  }

  /// One event of the server, on the newest stream.
  Future<void> say(
    WidgetTester t,
    Map<String, dynamic> now, [
    void Function()? each,
  ]) async {
    trip = now;
    const at = '2026-12-22T10:21:00Z';
    _streams.last.add(
      utf8.encode(
        'data: ${jsonEncode({'eventId': 'e${++_sequence}', 'tripId': _trip, 'sequence': _sequence, 'version': now['version'], 'kind': 'trip_projection', 'occurredAt': at, 'serverTime': at, 'projection': now})}\n\n',
      ),
    );
    await _look(t, each);
  }

  Future<void> away(WidgetTester t) async {
    addTearDown(t.binding.resetInternalState);
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pump();
  }

  Future<void> back(WidgetTester t, [void Function()? each]) async {
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await _look(t, each);
  }

  Future<void> _look(WidgetTester t, void Function()? each) async {
    for (var i = 0; i < 16; i++) {
      await t.pump(i < 6 ? Duration.zero : const Duration(milliseconds: 50));
      each?.call();
    }
  }
}
