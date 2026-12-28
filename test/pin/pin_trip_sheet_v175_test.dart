import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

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

import '../../integration_test/hold_ride_button.dart';

/// Contract v0.18.175 (contract.json#pinPerZone.driver; owner 2026-11-28
/// "the driver must enter the PIN ON THE TRIP SHEET, Start is impossible
/// without it"; Rules audits/impact/driver-pin-entry-2026-11-28.md "smallest
/// change"): owner change 2026-11-29: slide "Starta resan", the PIN entry
/// appears, the 4th right digit starts the ride (verify, board, start).
/// `PIN_OUT=dir` also writes the sv screenshots.
const _pop =
    '/tmp/claude-0/-home-user-Rules/d060db8a-999b-50ab-b1f5-d1356b0c784a/scratchpad/poppins';
final _out = Platform.environment['PIN_OUT'] ?? '';

Future<void> _fonts() async {
  // Only for the screenshots (PIN_OUT): the font folder is on the builder's machine.
  if (_out.isEmpty) return;
  ByteData b(String p) => ByteData.sublistView(File(p).readAsBytesSync());
  for (final fam in ['Roboto', 'Poppins']) {
    final l = FontLoader(fam);
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      l.addFont(Future.value(b('$_pop/Poppins-$w.ttf')));
    }
    await l.load();
  }
  final u = FontLoader('Urbanist');
  for (final f in Directory('assets/fonts/urbanist').listSync()) {
    if (f.path.endsWith('.ttf')) u.addFont(Future.value(b(f.path)));
  }
  await u.load();
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_out.isEmpty) return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final img = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);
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
    tester.view.physicalSize = const Size(393, 852);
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

  final field = find.byKey(const ValueKey('pickup-pin-field'));
  final entry = find.byKey(const ValueKey('pickup-pin-screen'));
  final closeX = find.byKey(const ValueKey('pickup-pin-close'));
  final chip = find.byKey(const ValueKey('pin-required-chip'));
  final slide = find.byKey(
    const ValueKey<String>('active-ride-primary-action'),
  );

  Future<void> slideStart(WidgetTester tester) async {
    await tester.ensureVisible(slide);
    await holdRideButton(tester, slide);
    await frames(tester, 16);
  }

  /// Types digits only: no button, the 4th digit sends the code.
  Future<void> type(WidgetTester tester, String pin) async {
    await tester.enterText(field, pin);
    await frames(tester, 16);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  List<String> posts() => requests.where((r) => r.startsWith('POST')).toList();

  void stillWaiting() {
    expect(entry, findsNothing);
    expect(find.text('Starta resan'), findsOneWidget);
    expect(posts(), isNot(contains('POST /api/v1/trips/live-trip/board')));
  }

  const chime = 'sound:sounds/ride_start_a.mp3';

  testWidgets('owner 2026-11-29: the ride-start chime plays once when the '
      'right PIN started the ride', (tester) async {
    await open(tester);
    await slideStart(tester);
    await type(tester, '0420');
    expect(posts().last, 'POST /api/v1/trips/live-trip/start');
    expect(sounds.where((s) => s == chime), hasLength(1));
    await close(tester);
  });

  testWidgets('no chime on a wrong PIN, nor before the start', (tester) async {
    await open(tester);
    await slideStart(tester);
    expect(sounds.where((s) => s == chime), isEmpty);
    await type(tester, '1111');
    expect(sounds.where((s) => s == chime), isEmpty);
    await close(tester);
  });

  testWidgets('the waiting sheet shows the tappable "PIN krävs" chip; a tap '
      'opens the PIN entry (4 boxes, no button)', (tester) async {
    await open(tester);
    expect(chip, findsOneWidget);
    expect(find.text('PIN krävs'), findsOneWidget);
    expect(find.text('Starta resan'), findsOneWidget);
    await _shot(tester, 'sv-1-waiting-chip');
    await tester.tap(chip);
    await frames(tester, 16);
    expect(entry, findsOneWidget);
    expect(find.byKey(const ValueKey('pickup-pin-confirm')), findsNothing);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('pickup-pin-box-$i')), findsOneWidget);
    }
    expect(posts(), isEmpty);
    await close(tester);
  });

  testWidgets('no chip when the trip needs no PIN', (tester) async {
    pinKnown = false;
    await open(tester);
    expect(chip, findsNothing);
    await close(tester);
  });

  testWidgets('the slide opens the full PIN entry; nothing posted yet', (
    tester,
  ) async {
    await open(tester);
    await slideStart(tester);
    expect(entry, findsOneWidget);
    expect(posts(), isEmpty);
    expect(find.text('Resan har startat'), findsNothing);
    await _shot(tester, 'sv-2-pin-entry');
    await close(tester);
  });

  testWidgets('right 4 digits start the ride at once: verify, board, start '
      '(3 digits send nothing)', (tester) async {
    await open(tester);
    await slideStart(tester);
    await type(tester, '042');
    expect(posts(), isEmpty);
    await type(tester, '0420');
    expect(posts(), [
      'POST /api/v1/trips/live-trip/pin/verify',
      'POST /api/v1/trips/live-trip/board',
      'POST /api/v1/trips/live-trip/start',
    ]);
    expect(entry, findsNothing);
    await frames(tester, 20);
    await _shot(tester, 'sv-4-trip-started');
    await close(tester);
  });

  testWidgets('the chip path also starts the ride on the right digits', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(chip);
    await frames(tester, 16);
    await type(tester, '0420');
    expect(posts().last, 'POST /api/v1/trips/live-trip/start');
    await close(tester);
  });

  testWidgets('wrong digits: "Fel kod. 2 försök kvar", cleared, no start, '
      'he can retry', (tester) async {
    await open(tester);
    await slideStart(tester);
    await type(tester, '1111');
    expect(find.text('Fel kod. 2 försök kvar'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(posts(), ['POST /api/v1/trips/live-trip/pin/verify']);
    await frames(tester, 4);
    await _shot(tester, 'sv-3-wrong-pin');
    await type(tester, '0420');
    expect(posts().last, 'POST /api/v1/trips/live-trip/start');
    await close(tester);
  });

  testWidgets('lock: the field closes with the wait message', (tester) async {
    await open(tester);
    await slideStart(tester);
    await type(tester, '2222');
    expect(tester.widget<TextField>(field).enabled, isFalse);
    expect(find.textContaining('För många försök'), findsOneWidget);
    expect(posts(), isNot(contains('POST /api/v1/trips/live-trip/board')));
    await close(tester);
  });

  testWidgets('no network: the entry stays usable; not started', (
    tester,
  ) async {
    await open(tester);
    await slideStart(tester);
    offline = true;
    await type(tester, '0420');
    expect(entry, findsOneWidget);
    expect(tester.widget<TextField>(field).enabled, isTrue);
    expect(requests, isNot(contains('POST /api/v1/trips/live-trip/board')));
    await close(tester);
  });

  testWidgets('✕ closes the entry: back on the waiting sheet, still waiting', (
    tester,
  ) async {
    await open(tester);
    await slideStart(tester);
    await tester.tap(closeX);
    await frames(tester, 16);
    stillWaiting();
    await close(tester);
  });

  testWidgets('system back closes the entry: still waiting', (tester) async {
    await open(tester);
    await slideStart(tester);
    await tester.binding.handlePopRoute();
    await frames(tester, 16);
    stillWaiting();
    await close(tester);
  });

  testWidgets('swipe down closes the entry: still waiting', (tester) async {
    await open(tester);
    await slideStart(tester);
    await tester.fling(
      find.byKey(const ValueKey('pickup-pin-handle')),
      const Offset(0, 400),
      1500,
    );
    await frames(tester, 16);
    stillWaiting();
    await close(tester);
  });

  testWidgets(
    'after closing, cancel trip is reachable from the waiting sheet',
    (tester) async {
      await open(tester);
      await slideStart(tester);
      await tester.tap(closeX);
      await frames(tester, 16);
      tester
          .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
          .controller!
          .open();
      await frames(tester, 16);
      final more = find.byKey(const ValueKey<String>('current-trip-more'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await frames(tester, 16);
      expect(
        find.byKey(const ValueKey<String>('active-ride-cancel-option')),
        findsOneWidget,
      );
      await close(tester);
    },
  );

  testWidgets('409 fallback: the phone did not know; board 409 opens the same '
      'entry; right digits start', (tester) async {
    pinKnown = false;
    await open(tester);
    await slideStart(tester);
    expect(requests, contains('POST /api/v1/trips/live-trip/board'));
    expect(entry, findsOneWidget);
    expect(find.text('Resan har startat'), findsNothing);
    await type(tester, '0420');
    expect(posts().last, 'POST /api/v1/trips/live-trip/start');
    await close(tester);
  });
  testWidgets('screenshots only: frames of the chip-tap transition for a GIF', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(chip);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await _shot(tester, 'gif-${i.toString().padLeft(2, '0')}');
    }
    await frames(tester, 8);
    await close(tester);
  }, skip: _out.isEmpty);
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
