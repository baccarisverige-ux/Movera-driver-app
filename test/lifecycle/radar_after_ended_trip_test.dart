// L-RADAR-STUCK (owner 2026-12-24, live build 94): the rider cancels a ride
// while the driver's app is closed. Opened again the app came back with the
// radar button OFF (once under the words "Radar online"), and the driver got
// no offers. Real Home, ride page and live services; only the server and the
// phone are stand-ins. The same path was seen red with the real server.
//
// The path: a start is offline (D11); the saved ride opens before the
// server's "stay online" (`resumeOnline`) is followed, so the ride remembers
// "offline" as the state before it, and its end goes back to that and sets
// the server offline as well.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/online_switch_sound.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

const _touch = ValueKey<String>('trip-radar-touch-target');

class _Gps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// The server: one ride and one driver. The ride's end puts him online.
class _Server {
  _Server({
    this.status = 'driver_to_pickup',
    this.resumeOnline = true,
    this.profileLine = Duration.zero,
    this.tripLine = Duration.zero,
  }) : driver = _over(status) ? 'online' : 'on_trip';

  static bool _over(String status) =>
      status.startsWith('cancelled') || status == 'completed';

  String status;
  String driver;
  bool resumeOnline;
  bool offlineAfterTrip = false;
  int tripAnswer = 200;
  final Duration profileLine;
  final Duration tripLine;
  int _tripVersion = 4;
  int _driverVersion = 7;
  final List<String> asked = [];
  final StreamController<List<int>> events =
      StreamController<List<int>>.broadcast();

  void end(String how) {
    status = how;
    _tripVersion++;
    driver = offlineAfterTrip ? 'offline' : 'online';
    _driverVersion++;
    events.add(_event());
  }

  List<int> _event() => utf8.encode(
    'id: 9\ndata: ${jsonEncode({'eventId': 'evt_9', 'tripId': 'trp_r', 'sequence': 9, 'version': _tripVersion, 'kind': 'trip_projection', 'occurredAt': DateTime.now().toUtc().toIso8601String(), 'projection': trip()})}\n\n',
  );

  /// A stream that opens gets what happened before it (the server's replay).
  Stream<List<int>> _stream() async* {
    if (_over(status)) {
      await Future<void>.delayed(tripLine);
      yield _event();
    }
    yield* events.stream;
  }

  Map<String, Object?> trip() => {
    'tripId': 'trp_r',
    'status': status,
    'version': _tripVersion,
    'kind': 'now',
    'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg'},
    'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Medborgarplatsen'},
    'fare': {'amountMinor': 6800, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 5400, 'currency': 'SEK'},
    'paymentMethod': 'card',
    'categoryId': 'economy',
    'rider': {'firstName': 'Alva', 'rating': 4.9},
  };

  Map<String, Object?> _profile() => {
    'driverId': 'd1',
    'onlineStatus': driver,
    'version': _driverVersion,
    if (driver == 'online') 'resumeOnline': resumeOnline,
    if (driver == 'on_trip') 'activeTripId': 'trp_r',
    if (driver == 'on_trip') 'offlineAfterTrip': offlineAfterTrip,
  };

  late final http.Client client = MockClient.streaming((request, body) async {
    http.StreamedResponse json(Object value, [int code = 200]) =>
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(value))),
          code,
          headers: {'content-type': 'application/json'},
        );
    switch (request.url.path) {
      case '/api/v1/driver/profile':
        await Future<void>.delayed(profileLine);
        return json(_profile());
      case '/api/v1/driver/availability':
        final sent = jsonDecode(utf8.decode(await body.toBytes())) as Map;
        asked.add(sent['onlineStatus'] as String);
        driver = sent['onlineStatus'] as String;
        _driverVersion++;
        return json(_profile());
      case '/api/v1/trips/trp_r/events':
        return http.StreamedResponse(
          _stream(),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      case '/api/v1/trips/trp_r':
        await Future<void>.delayed(tripLine);
        if (tripAnswer != 200) return json({'code': 'down'}, tripAnswer);
        return json(trip());
      case '/api/v1/driver/offers':
        return json({'items': <Object>[], 'nextCursor': null});
      case '/api/v1/driver/location':
        return json({'accepted': 1});
    }
    return json({'code': 'unavailable'}, 503);
  });
}

PersistedActiveRide _saved() => PersistedActiveRide(
  tripId: 'trp_r',
  stage: ActiveRideStage.headingToPickup,
  savedAt: DateTime.now(),
  riderName: 'Alva',
  fare: '54 kr',
  pickupLat: 59.33,
  pickupLng: 18.06,
  dropoffLat: 59.31,
  dropoffLng: 18.07,
  pickupAddress: 'Sergels torg',
  dropoffAddress: 'Medborgarplatsen',
);

class _Phone {
  _Phone(this.tester, this.server);

  final WidgetTester tester;
  final _Server server;
  final session = DriverSessionController();
  final rides = MemoryActiveRideRepository();
  final went = <String>[];
  final rang = <List<int>>[];
  late LiveDriverServices live;

  /// Frames in which the words said "online" over a button that was OFF.
  int lies = 0;

  /// T18: Home's blue button (was the radar orb).
  HomeGoButton? get orb {
    final found = find.byType(HomeGoButton).evaluate();
    return found.isEmpty ? null : found.first.widget as HomeGoButton;
  }

  /// The turn of the soft light around the button, online.
  double? get light {
    final paint = find.byKey(const ValueKey<String>('home-go-light'));
    if (paint.evaluate().isEmpty) return null;
    return (tester.widget<CustomPaint>(paint.first).painter!
            as HomeGoLightPainter)
        .turn;
  }

  Future<void> run(int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final words = find.text('Radar online').evaluate().isNotEmpty;
      // The button cross-fades: the one that comes in counts.
      final buttons = tester.widgetList<HomeGoButton>(
        find.byType(HomeGoButton),
      );
      // T18: the charge ring (going online) is not "OFF".
      final off =
          buttons.isNotEmpty &&
          !buttons.any((b) => b.light || b.face is HomeGoCharge);
      if (words && off) lies++;
    }
  }

  /// A cold start: new objects, the ride the last process saved (or none).
  Future<void> open({bool ride = true}) async {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    InMemoryWaybillRepository.instance.reset();
    ScheduledRideStore.reset();
    DriverSetOfflineNotice.instance.clear();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    OnlineSwitchSound.debugAlert = went.add;
    addTearDown(() => OnlineSwitchSound.debugAlert = null);
    OfferVibration.debugVibrate = rang.add;
    addTearDown(() => OfferVibration.debugVibrate = null);
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    live = LiveDriverServices(
      client: server.client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: ApiClient(
        client: server.client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      ),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    live.attach(session);
    if (ride) await rides.save(_saved());
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            home: DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: rides,
            ),
          ),
        ),
      ),
    );
  }

  /// An outcome with its own sheet waits for the driver's OK.
  Future<void> closeOutcome() async {
    final page = find.byType(AcceptRide).evaluate();
    if (page.isNotEmpty) Navigator.of(page.first).pop();
    await run(140);
  }

  /// Online everywhere: session, server, words, button, sweep; and the next
  /// Exclusive offer shows and rings.
  Future<void> expectOnline() async {
    expect(find.byType(AcceptRide), findsNothing);
    expect(session.activeTripId, isNull);
    expect(session.status, DriverOnlineStatus.online);
    expect(server.driver, 'online');
    expect(server.asked, isNot(contains('offline')));
    expect(orb!.light, isTrue);
    expect(orb!.face, isA<HomeGoStatus>().having((f) => f.word, 'word', 'ON'));
    expect(lies, 0, reason: '"Radar online" over a button that is OFF');
    final sweep = light;
    await run(3);
    expect(light, isNot(sweep), reason: 'the light stands still');
    rang.clear();
    live.dispatch.ingest({
      'sequence': 1,
      'kind': 'offer_created',
      'offer': _offer(),
    });
    await run(10);
    expect(rang, isNotEmpty, reason: 'the next offer does not ring');
  }

  void expectOffline() {
    expect(session.status, DriverOnlineStatus.offline);
    expect(server.driver, 'offline');
    expect(orb!.light, isFalse);
    expect(lies, 0, reason: '"Radar online" over a button that is OFF');
  }

  Future<void> close() async {
    unawaited(server.events.close());
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    LiveDriverServices.instance = null;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }
}

Map<String, Object?> _offer() => {
  'offerId': 'o1',
  'tripId': 'trp_next',
  'kind': 'exclusive',
  'status': 'open',
  'version': 1,
  'expiresAt': DateTime.now()
      .add(const Duration(minutes: 5))
      .toUtc()
      .toIso8601String(),
  'fare': {'amountMinor': 15000, 'currency': 'SEK'},
  'source': 'system',
  'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Drottninggatan 1'},
  'dropoff': {'lat': 59.35, 'lng': 18.07, 'address': 'Odenplan'},
  'categoryId': 'economy',
  'paymentMethod': 'card',
  'pickupEtaSeconds': 180,
  'pickupMeters': 900,
  'tripSeconds': 720,
  'tripMeters': 5200,
};

void main() {
  const lines = <String, (int, int)>{
    'an instant line': (0, 0),
    'a slow line': (300, 300),
    'the profile is slow': (900, 100),
    'the profile is very slow': (4000, 100),
    'the trip is slow': (100, 900),
    'the trip is very slow': (100, 4000),
  };
  for (final how in ['cancelled_by_rider', 'cancelled_by_admin']) {
    for (final MapEntry(key: line, value: (profile, trip)) in lines.entries) {
      testWidgets('$how while the app was closed, $line: opened again he is '
          'online, and the next offer rings', (tester) async {
        final phone = _Phone(
          tester,
          _Server(
            status: how,
            profileLine: Duration(milliseconds: profile),
            tripLine: Duration(milliseconds: trip),
          ),
        );
        await phone.open();
        await phone.run(140);
        await phone.closeOutcome();
        await phone.expectOnline();
        await phone.close();
      });
    }
  }

  for (final how in [
    'cancelled_by_rider',
    'cancelled_by_admin',
    'cancelled_by_driver',
    'completed',
  ]) {
    testWidgets('opened again in the middle of the ride, then $how: online, '
        'and the next offer rings', (tester) async {
      final phone = _Phone(tester, _Server());
      await phone.open();
      await phone.run(50);
      expect(find.byType(AcceptRide), findsOneWidget);
      phone.server.end(how);
      await phone.run(40);
      await phone.closeOutcome();
      await phone.expectOnline();
      await phone.close();
    });
  }

  testWidgets('the server does not say "stay online": offline everywhere, as '
      'before', (tester) async {
    final phone = _Phone(
      tester,
      _Server(status: 'cancelled_by_rider', resumeOnline: false),
    );
    await phone.open();
    await phone.run(150);
    phone.expectOffline();
    await phone.close();
  });

  testWidgets('he asked to go offline after the ride: he is offline', (
    tester,
  ) async {
    final phone = _Phone(tester, _Server()..offlineAfterTrip = true);
    await phone.open();
    await phone.run(50);
    expect(find.byType(AcceptRide), findsOneWidget);
    phone.session.setOnline(false);
    phone.server.end('cancelled_by_rider');
    // An older server keeps him online: the app's own word still counts.
    phone.server.driver = 'online';
    await phone.run(150);
    phone.expectOffline();
    await phone.close();
  });

  // The boss's finding on 780470ff: the exit ended whatever trip was held.
  testWidgets("an ended ride's sheet closes late, its page is gone and the "
      'driver holds a new ride: the new ride stays', (tester) async {
    final phone = _Phone(tester, _Server());
    await phone.open();
    await phone.run(50);
    phone.server.end('cancelled_by_admin');
    await phone.run(30);
    final page = tester.element(find.byType(AcceptRide));
    final navigator = Navigator.of(page);
    final route = ModalRoute.of(page)!;
    expect(route.isCurrent, isFalse, reason: 'the outcome sheet is up');
    navigator.removeRoute(route);
    await phone.run(3);
    expect(find.byType(AcceptRide, skipOffstage: false), findsNothing);
    phone.session
      ..endTrip()
      ..beginTrip('trp_next')
      ..setOnline(false); // offline after this ride
    navigator.pop(); // the old sheet's late end
    await phone.run(2);
    expect(phone.session.activeTripId, 'trp_next');
    expect(phone.session.status, DriverOnlineStatus.onTrip);
    expect(phone.session.availableAfterTrip, isFalse);
    phone.session.endTrip();
    expect(phone.session.status, DriverOnlineStatus.offline);
    await phone.close();
  });

  // What a ride leaves behind when its page goes without ending it.
  testWidgets('Home in front, the session still holds a ride that is over: '
      'the ride is dropped and the radar goes on', (tester) async {
    final phone = _Phone(tester, _Server(status: 'cancelled_by_rider'));
    phone.server.driver = 'offline';
    await phone.open(ride: false);
    await phone.run(30);
    phone.session.beginTrip('trp_r');
    await phone.run(5);
    await tester.tap(find.byKey(_touch).first, warnIfMissed: false);
    await phone.run(60);
    expect(phone.session.activeTripId, isNull);
    await tester.tap(find.byKey(_touch).first, warnIfMissed: false);
    await phone.run(60);
    phone.server.asked.clear();
    await phone.expectOnline();
    await phone.close();
  });

  testWidgets('Home in front, the session holds a ride that goes on: its page '
      'opens again', (tester) async {
    final phone = _Phone(tester, _Server());
    phone.server.driver = 'offline';
    await phone.open(ride: false);
    await phone.run(30);
    phone.session.beginTrip('trp_r');
    await phone.rides.save(_saved());
    phone.server.driver = 'on_trip';
    await tester.tap(find.byKey(_touch).first, warnIfMissed: false);
    await phone.run(60);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(phone.session.activeTripId, 'trp_r');
    expect(phone.lies, 0);
    await phone.close();
  });

  testWidgets('Home in front, a held ride and no answer from the server: the '
      'ride is kept', (tester) async {
    final phone = _Phone(tester, _Server());
    phone.server.driver = 'offline';
    await phone.open(ride: false);
    await phone.run(30);
    phone.session.beginTrip('trp_r');
    phone.server
      ..driver = 'on_trip'
      ..tripAnswer = 503;
    await tester.tap(find.byKey(_touch).first, warnIfMissed: false);
    await phone.run(100);
    expect(phone.session.activeTripId, 'trp_r');
    expect(phone.lies, 0);
    await phone.close();
  });
}
