import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/online_switch_sound.dart';
import 'package:movera/core/sound/phone_sound.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

/// L-START-TRIP-HIDDEN: on a phone 320 x 568, after the keyboard was up on
/// the rider's code page and that page is closed, "Start trip" is on the
/// screen, whole, without pulling the sheet down.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> requests;
  late MemoryDriverRealtime realtime;
  late LiveDriverServices live;
  var pinKnown = true; // GET trip carries pinRequired
  var offline = false;
  var verified = false;
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  Map<String, dynamic> trip(String status, int version) => {
    'tripId': 'live-trip',
    'status': status,
    'version': version,
    'paymentMethod': 'cash',
    if (pinKnown) 'pinRequired': true,
    if (pinKnown) 'pinVerified': verified,
  };

  late List<String> sounds;
  setUp(() {
    sounds = [];
    OnlineSwitchSound.debugReset();
    OnlineSwitchSound.debugAlert = sounds.add;
    PhoneSoundCheck.debugRead = () async => PhoneSound.on;
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    requests = [];
    pinKnown = true;
    offline = false;
    verified = false;
    realtime = MemoryDriverRealtime();
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/events')) return http.Response('', 503);
      requests.add('${request.method} $path');
      if (offline && request.method == 'POST') {
        throw const SocketException('no network');
      }
      if (request.method == 'GET' && path == '/api/v1/trips/live-trip') {
        return json(200, trip('arrived', 9));
      }
      if (path == '/api/v1/trips/live-trip/pin/verify') {
        final pin = (jsonDecode(request.body) as Map)['pin'];
        if (pin == '0420') {
          verified = true;
          return json(200, {
            'verifiedPinToken': 'tok',
            'expiresAt': '2026-11-28T12:00:00Z',
            'version': 10,
          });
        }
        if (pin == '2222') {
          return json(429, {
            'code': 'rate_limited',
            'reason': 'pin_locked',
            'message': 'Locked',
            'retryAfterSeconds': 240,
          });
        }
        return json(400, {
          'code': 'invalid_request',
          'reason': 'pin_wrong',
          'message': 'Wrong PIN',
          'details': ['attemptsLeft=2'],
        });
      }
      if (path == '/api/v1/trips/live-trip/board') {
        if (!verified) {
          return json(409, {
            'code': 'invalid_transition',
            'reason': 'pin_required',
            'message': 'PIN required',
          });
        }
        return json(200, trip('rider_onboard', 11));
      }
      if (path == '/api/v1/trips/live-trip/start') {
        return json(200, trip('in_trip', 12));
      }
      if (request.method == 'GET' && path == '/api/v1/driver/profile') {
        return json(200, {
          'driverId': 'drv_1',
          'accountStatus': 'active',
          'version': 4,
        });
      }
      return json(404, {'code': 'not_found', 'message': 'No.'});
    });
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
  });
  tearDown(() async {
    OnlineSwitchSound.debugReset();
    PhoneSoundCheck.debugRead = null;
    realtime.dispose();
    LiveDriverServices.instance = null;
    await live.dispose();
  });

  Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await DriverLanguage.choose('sv');
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    // Screenshot mode only: the map's platform view has no plugin in a
    // test; those errors are not about the PIN.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      final e = d.exception;
      if (e is MissingPluginException || e is UnimplementedError) return;
      original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);
    await tester.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            home: AcceptRide(
              tripId: 'live-trip',
              initialStage: ActiveRideStage.waitingForRider,
              riderName: 'Anna',
              fare: '151,36 kr',
              riderFare: '208,00 kr',
              paidByCash: true,
              cashToCollect: '208,00 kr',
              category: 'Economy',
              matchedVia: WaybillRecord.demoRadarSource,
              pickupAddress: 'Sergels torg',
              pickupArea: '',
              pickupPosition: const LatLng(59.3326, 18.0649),
              dropoffAddress: 'Odenplan',
              dropoffPosition: const LatLng(59.3429, 18.0498),
              locationRepository: _NoGps(),
              activeRideRepository: MemoryActiveRideRepository(),
              sessionController: session,
              waybillRepository: InMemoryWaybillRepository.instance,
              realtime: realtime,
            ),
          ),
        ),
      ),
    );
    await frames(tester, 20);
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await frames(tester, 16);
  }

  final slide = find.byKey(const ValueKey<String>('active-ride-slide-action'));

  testWidgets('320 x 568: after the keyboard on the code page, "Start trip" '
      'is whole on the screen', (tester) async {
    await open(tester);
    expect(slide, findsOneWidget);
    expect(tester.getRect(slide).bottom, lessThanOrEqualTo(568));
    await tester.ensureVisible(slide);
    await tester.drag(slide, const Offset(320, 0), warnIfMissed: false);
    await frames(tester, 16);
    expect(find.byKey(const ValueKey('pickup-pin-screen')), findsOneWidget);
    // The number keyboard comes up.
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await frames(tester, 16);
    await tester.tap(find.byKey(const ValueKey('pickup-pin-close')));
    await frames(tester, 4);
    // The keyboard goes down with the page.
    tester.view.viewInsets = FakeViewPadding.zero;
    await frames(tester, 24);
    expect(find.byKey(const ValueKey('pickup-pin-screen')), findsNothing);
    expect(slide, findsOneWidget, reason: '"Start trip" not on the sheet');
    final r = tester.getRect(slide);
    expect(r.top, greaterThanOrEqualTo(0));
    expect(
      r.bottom,
      lessThanOrEqualTo(568),
      reason: '"Start trip" below the edge',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
