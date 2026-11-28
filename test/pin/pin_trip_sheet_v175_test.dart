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
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

/// Contract v0.18.175 (contract.json#pinPerZone.driver; owner 2026-11-28
/// "the driver must enter the PIN ON THE TRIP SHEET, Start is impossible
/// without it"; Rules audits/impact/driver-pin-entry-2026-11-28.md "smallest
/// change"): the inline PIN field on the waiting sheet, the Start slide
/// locked until the code is verified, the pop-up kept for a 409.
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

  setUp(() {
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

  final inlineField = find.byKey(const ValueKey('inline-pickup-pin-field'));
  final inlineConfirm = find.byKey(const ValueKey('inline-pickup-pin-confirm'));
  final sheetField = find.byKey(const ValueKey('pickup-pin-field'));
  final slide = find.byKey(
    const ValueKey<String>('active-ride-primary-action'),
  );
  final hint = find.text('Skriv resenärens kod först');

  Future<void> slideStart(WidgetTester tester) async {
    await tester.ensureVisible(slide);
    await tester.drag(slide, const Offset(320, 0), warnIfMissed: false);
    await frames(tester, 16);
  }

  Future<void> typeInline(WidgetTester tester, String pin) async {
    await tester.ensureVisible(inlineField);
    await tester.enterText(inlineField, pin);
    await tester.pump();
    await tester.tap(inlineConfirm);
    await frames(tester, 16);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  List<String> posts() => requests.where((r) => r.startsWith('POST')).toList();

  testWidgets('the PIN field is ON the waiting sheet before any slide; the '
      'slide is locked with the hint; a drag posts nothing', (tester) async {
    await open(tester);
    expect(inlineField, findsOneWidget, reason: 'PIN field on the sheet');
    expect(hint, findsOneWidget, reason: 'locked slide hint');
    expect(find.text('Starta resan'), findsNothing);
    expect(
      tester.widget<FilledButton>(inlineConfirm).onPressed,
      isNull,
      reason: 'confirm off until 4 digits',
    );
    await _shot(tester, 'sv-1-waiting-inline-pin-start-locked');
    await slideStart(tester);
    expect(posts(), isEmpty, reason: 'the locked slide does nothing');
    expect(sheetField, findsNothing, reason: 'no pop-up while inline');
    expect(find.text('Resan har startat'), findsNothing);
    await close(tester);
  });

  testWidgets('wrong PIN inline: the error, the field cleared, still locked, '
      'no board', (tester) async {
    await open(tester);
    await typeInline(tester, '1111');
    expect(find.text('Fel kod. 2 försök kvar'), findsOneWidget);
    expect(tester.widget<TextField>(inlineField).controller!.text, isEmpty);
    expect(hint, findsOneWidget);
    expect(posts(), ['POST /api/v1/trips/live-trip/pin/verify']);
    await _shot(tester, 'sv-2-wrong-pin');
    await slideStart(tester);
    expect(posts(), ['POST /api/v1/trips/live-trip/pin/verify']);
    await close(tester);
  });

  testWidgets('right PIN inline: verify only, the field goes, the slide opens '
      '("Starta resan"); the slide then boards and starts once', (
    tester,
  ) async {
    await open(tester);
    await typeInline(tester, '0420');
    expect(posts(), ['POST /api/v1/trips/live-trip/pin/verify']);
    expect(inlineField, findsNothing);
    expect(hint, findsNothing);
    expect(find.text('Starta resan'), findsOneWidget);
    await _shot(tester, 'sv-3-after-right-pin-start-open');
    await slideStart(tester);
    expect(posts(), [
      'POST /api/v1/trips/live-trip/pin/verify',
      'POST /api/v1/trips/live-trip/board',
      'POST /api/v1/trips/live-trip/start',
    ]);
    expect(sheetField, findsNothing);
    await frames(tester, 20);
    await _shot(tester, 'sv-4-trip-started');
    await close(tester);
  });

  testWidgets('lock inline: field and button off with the wait message', (
    tester,
  ) async {
    await open(tester);
    await typeInline(tester, '2222');
    expect(tester.widget<TextField>(inlineField).enabled, isFalse);
    expect(tester.widget<FilledButton>(inlineConfirm).onPressed, isNull);
    expect(find.textContaining('För många försök'), findsOneWidget);
    expect(hint, findsOneWidget);
    await close(tester);
  });

  testWidgets('no network inline: the field stays with an error; not started', (
    tester,
  ) async {
    await open(tester);
    offline = true;
    await typeInline(tester, '0420');
    expect(inlineField, findsOneWidget);
    expect(tester.widget<TextField>(inlineField).enabled, isTrue);
    expect(hint, findsOneWidget);
    expect(requests, isNot(contains('POST /api/v1/trips/live-trip/board')));
    await close(tester);
  });

  testWidgets(
    '409 fallback: a trip the phone does not know needs a PIN has no '
    'inline field; the slide posts board, 409 pin_required opens the pop-up',
    (tester) async {
      pinKnown = false;
      await open(tester);
      expect(inlineField, findsNothing);
      expect(find.text('Starta resan'), findsOneWidget);
      await slideStart(tester);
      expect(requests, contains('POST /api/v1/trips/live-trip/board'));
      expect(sheetField, findsOneWidget);
      expect(
        find.text('Resan har startat'),
        findsNothing,
        reason: 'the slide does not claim a start while the pop-up asks',
      );
      await close(tester);
    },
  );
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
