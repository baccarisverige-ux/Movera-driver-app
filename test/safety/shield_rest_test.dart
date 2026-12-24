import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/widgets/map_control_button.dart';
import '../../integration_test/headless_map_platform.dart';

import 'package:movera/core/calls/trip_call_session.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/presentation/common/chat/call_screen.dart';
import 'package:movera/presentation/driver/accept%20ride/route_change_sheet.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import '../calls/in_app_call_test.dart' show FakeEngine;

/// Owner, 24 December 2026, 10:35 UTC: "Remove the third one." The floating
/// shield that lay over the route change question, the trip chat and the call
/// screen (order M23, L-SHIELD-OTHER-SCREENS) is gone. One tap on their own
/// way out leads back to the ride's own shield (on the map or in the open
/// sheet), and it takes a tap; at 320x568 and 390x844, text 1.0 and 3.12.
/// `SHIELD_SHOTS=dir` writes pictures.
Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['SHIELD_SHOTS'];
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

/// The whole of [f] is on the screen, and a finger anywhere on it (near its
/// edges too) reaches it: nothing lies on top.
bool _free(WidgetTester t, Finder f) {
  if (f.evaluate().length != 1) return false;
  final box = t.renderObject<RenderBox>(f);
  final r = t.getRect(f);
  final screen = Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio);
  if (r.top < screen.top ||
      r.left < screen.left ||
      r.right > screen.right ||
      r.bottom > screen.bottom) {
    return false;
  }
  return [
    r.center,
    r.topCenter + const Offset(0, 5),
    r.bottomCenter - const Offset(0, 5),
    r.centerLeft + const Offset(5, 0),
    r.centerRight - const Offset(5, 0),
  ].every((p) {
    final hit = HitTestResult();
    t.binding.hitTestInView(hit, p, t.view.viewId);
    return hit.path.any((e) => e.target == box);
  });
}

/// The shields a finger reaches now.
List<Finder> _shields(WidgetTester t) => [
  for (final key in const [
    'active-ride-safety-button',
    'active-ride-safety-above-sheet',
    'active-ride-safety-above-offer',
    'ride-sheet-safety',
  ])
    if (_free(t, find.byKey(ValueKey<String>(key))))
      find.byKey(ValueKey<String>(key)),
];

/// Every round safety button that is not the ride page's own: the
/// floating one, whatever its key.
final Finder _floating = find.byWidgetPredicate(
  (w) =>
      w is MapControlButton &&
      w.tooltip == tr.safetyToolkit &&
      w.key != const ValueKey<String>('active-ride-safety-button') &&
      w.key != const ValueKey<String>('active-ride-safety-above-sheet') &&
      w.key != const ValueKey<String>('active-ride-safety-above-offer'),
);

void main() {
  setUpAll(_fonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
  });

  Future<MemoryDriverRealtime> open(
    WidgetTester t,
    Size size,
    double text,
  ) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 20);
    t.view.viewPadding = const FakeViewPadding(top: 20);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          home: AcceptRide(
            tripId: 't1',
            riderName: 'Alva',
            initialStage: ActiveRideStage.onTrip,
            activeRideRepository: MemoryActiveRideRepository(),
            realtime: realtime,
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    return realtime;
  }

  Future<void> close(WidgetTester t) async {
    while (t.takeException() != null) {}
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    while (t.takeException() != null) {}
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// Nothing floats over [page], and one tap on [out] leads back to the
  /// ride's own shield, which works.
  Future<void> onlyTheRidesOwn(
    WidgetTester t,
    String what, {
    required Finder page,
    required Finder out,
  }) async {
    expect(page, findsOneWidget, reason: what);
    expect(_floating, findsNothing, reason: '$what: a shield floats over it');
    await t.tap(out);
    await settle(t);
    expect(page, findsNothing, reason: '$what: one tap leads back');
    final shields = _shields(t);
    expect(shields, isNotEmpty, reason: '$what: no shield a finger reaches');
    await t.tap(shields.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(SafetyToolKits), findsOneWidget, reason: what);
  }

  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    for (final text in const [1.0, 3.12]) {
      final at = '${size.width.toInt()}x${size.height.toInt()} text $text';

      testWidgets(
        "M23 route change question: only the ride's own shield, one tap back, $at",
        (t) async {
          final realtime = await open(t, size, text);
          final now = DateTime.now().toUtc();
          realtime.emit(
            tripId: 't1',
            kind: DriverRealtimeKind.tripProjection,
            status: TripStatus.inTrip,
            projection: {
              'tripId': 't1',
              'status': 'in_trip',
              'version': 2,
              'routeChange': {
                'changeId': 'rc_1',
                'routeQuoteId': 'rq_1',
                'status': 'pending',
                'dropoff': {
                  'lat': 59.3383,
                  'lng': 17.9393,
                  'address': 'Brommaplan',
                },
                'stops': [
                  {'lat': 59.3326, 'lng': 18.0296, 'address': 'Fridhemsplan'},
                ],
                'total': money(25000),
                'difference': money(6000),
                'askedAt': now.toIso8601String(),
                'answerBy': now.add(const Duration(hours: 1)).toIso8601String(),
                'driverEarnings': money(20000),
                'driverTotal': money(20000),
                'earningsDifference': money(4800),
              },
            },
          );
          await settle(t);
          expect(find.byType(RouteChangeSheet), findsOneWidget);
          await _shot(t, 'route-change-$at');
          await onlyTheRidesOwn(
            t,
            'route change $at',
            page: find.byType(RouteChangeSheet),
            out: find.byKey(const ValueKey<String>('route-change-refuse')),
          );
          await close(t);
        },
      );

      testWidgets(
        "M23 trip chat: only the ride's own shield, one tap back, $at",
        (t) async {
          await open(t, size, text);
          Navigator.of(t.element(find.byType(AcceptRide))).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  chatScreen(riderDisplayName: 'Alva', tripId: 't1'),
            ),
          );
          await settle(t);
          await _shot(t, 'chat-$at');
          await onlyTheRidesOwn(
            t,
            'chat $at',
            page: find.byType(Chat),
            out: find.descendant(
              of: find.byType(Chat),
              matching: find.byIcon(Icons.arrow_back_rounded),
            ),
          );
          await close(t);
        },
      );

      testWidgets(
        "M23 call screen: only the ride's own shield, one tap back, $at",
        (t) async {
          await open(t, size, text);
          final session = TripCallSession.incoming(
            api: _NoCalls(),
            engine: FakeEngine(),
            call: const IncomingCall(callId: 'c1', tripId: 't1', from: 'rider'),
            side: 'driver',
            ice: const [],
          );
          unawaited(
            TripCallScreen.open(
              t.element(find.byType(AcceptRide)),
              session,
              name: 'Alva',
            ),
          );
          await settle(t);
          await _shot(t, 'call-$at');
          await onlyTheRidesOwn(
            t,
            'call $at',
            page: find.byType(TripCallScreen),
            out: find.byKey(const ValueKey<String>('call-close')),
          );
          await close(t);
        },
      );
    }
  }
}

class _NoCalls implements CallApi {
  @override
  Future<Map<String, dynamic>> answer(String callId) async => {};
  @override
  Future<void> end(String callId, String reason) async {}
  @override
  Future<void> signal(String callId, Map<String, dynamic> body) async {}
  @override
  Future<Map<String, dynamic>> start(String tripId) async => {};
}
