// Owner 2026-12-23 (decision 318), on the real ride screen of a live build:
// one black part with the top of the screen, no "online" line, a touch on it
// does nothing in every stage, and safety, cancel and end early stay where
// they are. Other screens keep their strip.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/meter_change_notice.dart';
import 'package:movera/presentation/driver/accept%20ride/waiting_time_sheet.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/widgets/navigation_transition.dart';

import '../../integration_test/trip_options_way.dart';
import 'home_top_harness.dart';

class _Location implements DriverLocationRepository {
  DriverLocation get fix => DriverLocation(
    point: const GeoPoint(59.3293, 18.0686),
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
    speedMetersPerSecond: 8,
  );
  @override
  Future<DriverLocation> getCurrentPosition() async => fix;
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      Stream.value(fix);
}

class _Route implements RouteRepository {
  const _Route();
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => RoadRoute(
    points: [origin, const GeoPoint(59.3320, 18.0686), destination],
    distanceMeters: 1200,
    durationSeconds: 180,
    instructions: const [
      RouteInstruction(
        type: RouteManeuverType.turn,
        modifier: 'right',
        text: 'Navigation',
        distanceMeters: 300,
        maneuverLocation: GeoPoint(59.3320, 18.0686),
        roadName: 'Nygatan',
      ),
    ],
  );
}

AcceptRide _ride({
  ActiveRideStage stage = ActiveRideStage.headingToPickup,
  bool near = false,
  bool stop = false,
  bool stopWait = false,
}) {
  final there = LatLng(near ? 59.3302 : 59.3400, 18.0686);
  return AcceptRide(
    initialStage: stage,
    riderName: 'Anna',
    initialWaitSeconds: 134,
    locationRepository: _Location(),
    routeRepository: const _Route(),
    activeRideRepository: MemoryActiveRideRepository(),
    pickupAddress: 'Klockarvägen 37, 151 62 Södertälje, Sweden',
    pickupPosition: there,
    dropoffAddress: 'Storgatan 5, Stockholm',
    dropoffPosition: near ? there : const LatLng(59.3450, 18.0686),
    stopAddresses: stop ? const ['Nygatan 12, Stockholm'] : const [],
    stopPositions: stop ? [there] : const [],
    restoredSnapshot: stopWait
        ? const PersistedActiveRide(
            tripId: 'demo-radar-offer',
            stage: ActiveRideStage.onTrip,
            paidStopWait: true,
          )
        : null,
  );
}

final _stages = <String, AcceptRide Function()>{
  'to-pickup': _ride,
  'near-pickup': () => _ride(near: true),
  'waiting': () => _ride(stage: ActiveRideStage.waitingForRider),
  'on-trip': () => _ride(stage: ActiveRideStage.onTrip),
  'near-stop': () =>
      _ride(stage: ActiveRideStage.onTrip, stop: true, near: true),
  'stop-wait': () =>
      _ride(stage: ActiveRideStage.onTrip, stop: true, stopWait: true),
  'near-dropoff': () => _ride(stage: ActiveRideStage.onTrip, near: true),
};

/// The strip's line, in every language of the app.
final _online = find.textContaining(
  RegExp('online|en ligne', caseSensitive: false),
);
final _black = find.byKey(const ValueKey('ride-top-black'));
final _grey = find.byKey(const ValueKey('ride-top-grey'));

Future<ByteData> _pixels(WidgetTester tester, [String? name]) async {
  late ByteData raw;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      if ((e.widget as Image).image case final AssetImage image) {
        await precacheImage(image, e);
      }
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final shot = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    final image = await shot.toImage();
    raw = (await image.toByteData())!;
    image.dispose();
    if (topShots.isNotEmpty && name != null) {
      final big = await shot.toImage(pixelRatio: 3);
      final png = await big.toByteData(format: ui.ImageByteFormat.png);
      File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      big.dispose();
    }
  });
  return raw;
}

int _at(ByteData raw, int x, int y, [int width = 402]) =>
    raw.getUint32((y * width + x) * 4);

/// Pure black from edge to edge down to [bottom], and none under it.
void _expectOneBlackPart(ByteData raw, String reason, {int bottom = 159}) {
  for (final x in [0, 1, 8, 393, 400, 401]) {
    for (var y = 0; y < bottom; y++) {
      expect(_at(raw, x, y), 0x000000FF, reason: '$reason at $x,$y');
    }
    expect(_at(raw, x, bottom), isNot(0x000000FF), reason: reason);
  }
  // No lighter line along the bottom, and nothing round.
  for (var x = 0; x < 402; x++) {
    expect(_at(raw, x, bottom - 1), 0x000000FF, reason: '$reason, line $x');
  }
}

void main() {
  tearDown(() {
    debugDisableShadows = true;
    DriverOfferRules.current = const DriverOfferRules();
    StalePositionWarning.instance.stale.value = false;
  });

  for (final entry in _stages.entries) {
    testWidgets('${entry.key}: one black part, nothing to touch, the way to '
        'safety and cancel stays', (tester) async {
      debugDisableShadows = false;
      // No on-trip offer over the ride in this test.
      DriverOfferRules.current = const DriverOfferRules(
        exclusiveWhileDriving: false,
      );
      if (topShots.isNotEmpty) DriverAppTexts.language = 'sv';
      final (nav, session) = await pumpTop(
        tester,
        home: entry.value(),
        language: topShots.isEmpty ? 'en' : 'sv',
      );
      session.setOnline(true);
      await topFrames(tester, 3);
      expect(_online, findsNothing);
      expect(tester.getRect(_black), const Rect.fromLTWH(0, 0, 402, 159));
      final raw = await _pixels(tester, 'ride-${entry.key}');
      _expectOneBlackPart(raw, entry.key);
      expect(statusIcons(), Brightness.light);

      final waiting = entry.key == 'waiting' || entry.key == 'stop-wait';
      if (waiting) {
        expect(tester.getRect(_grey), const Rect.fromLTWH(0, 159, 402, 40));
        expect(_at(raw, 3, 180), 0x3A3E45FF);
        expect(_at(raw, 398, 198), 0x3A3E45FF, reason: 'straight corners');
      }

      // Not one touch gets through, to anything.
      final map = tester.renderObject(
        find.byKey(const ValueKey('painted-map')),
      );
      for (final at in const [
        Offset(20, 20),
        Offset(55, 110),
        Offset(200, 80),
        Offset(240, 110),
        Offset(390, 155),
      ]) {
        final hit = tester.hitTestOnBinding(at);
        expect(hit.path.any((e) => e.target == map), isFalse, reason: '$at');
        await tester.tapAt(at);
        await topFrames(tester, 2);
        await tester.longPressAt(at);
        await topFrames(tester, 4);
        await tester.dragFrom(at, const Offset(60, 0));
        await topFrames(tester, 2);
      }
      expect(nav.currentState!.canPop(), isFalse);
      expect(find.byType(DriverSideMenu), findsNothing);
      expect(find.byKey(const ValueKey('trip-default-island')), findsNothing);
      expect(tester.getRect(_black), const Rect.fromLTWH(0, 0, 402, 159));

      if (waiting) {
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const ValueKey('island-waiting-timer'))
                  .hitTestable()
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await topFrames(tester, 1);
        }
        await tester.tapAt(const Offset(30, 180));
        await topFrames(tester, 6);
        expect(find.byType(WaitingTimeSheet), findsOneWidget);
        nav.currentState!.pop();
        await topFrames(tester, 6);
      }

      // The shield: Safety toolkit, in every stage.
      final shield = find
          .byKey(const ValueKey('active-ride-safety-button'))
          .hitTestable();
      expect(shield, findsOneWidget);
      await tester.tap(shield);
      await topFrames(tester, 8);
      expect(find.byType(SafetyToolKits), findsOneWidget);
      nav.currentState!.pop();
      await topFrames(tester, 8);

      // The card's "more": waybill, safety, cancel or end early.
      await openTripOptions(tester);
      await topFrames(tester, 8);
      expect(
        find.byKey(const ValueKey('current-trip-waybill-option')),
        findsOneWidget,
      );
      expect(find.text(tr.safetyToolkit), findsWidgets);
      final cancel = find.byKey(const ValueKey('active-ride-cancel-option'));
      await tester.ensureVisible(cancel);
      await topFrames(tester, 2);
      await tester.tap(cancel);
      await topFrames(tester, 8);
      expect(
        find.byKey(const ValueKey('trip-cancellation-reasons-sheet')),
        findsOneWidget,
      );
      tester.takeException();
      await endTop(tester);
      debugDisableShadows = true;
    });
  }

  testWidgets('the very first frame of a ride has the whole black part', (
    tester,
  ) async {
    debugDisableShadows = false;
    final (nav, session) = await pumpTop(tester);
    session.setOnline(true);
    await topFrames(tester, 2);
    nav.currentState!.push(ActiveRideTransition(_ride())).ignore();
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      final raw = await _pixels(tester);
      _expectOneBlackPart(raw, 'frame $i');
      expect(_online.hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 50));
    }
    // A page over the ride: no strip and no online line (owner 24 Dec, NO
    // BLACK STRIP); it goes up to the edge in its own colour.
    nav.currentState!
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(key: ValueKey('page')),
          ),
        )
        .ignore();
    await topFrames(tester, 8);
    expect(_online, findsNothing);
    expect(tester.getTopLeft(find.byKey(const ValueKey('page'))).dy, 0);
    nav.currentState!.pop();
    await topFrames(tester, 8);
    expect(_online, findsNothing);
    _expectOneBlackPart(await _pixels(tester), 'back on the ride');
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('a ride check: its pill, then its card, over the black that '
      'stays', (tester) async {
    debugDisableShadows = false;
    await pumpTop(tester, home: _ride(stage: ActiveRideStage.onTrip));
    tester
        .widget<AdaptiveTripIsland>(find.byType(AdaptiveTripIsland))
        .onRideCheckDemo!(RideCheckTrigger.longStop);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final pill = tester.getRect(find.byKey(const ValueKey('ride-check-pill')));
    expect(pill.top, 58);
    expect(pill.bottom, lessThan(159));
    _expectOneBlackPart(await _pixels(tester, 'ride-check-pill'), 'pill');
    await topFrames(tester, 40);
    expect(find.byKey(const ValueKey('ride-check-card')), findsOneWidget);
    expect(tester.getRect(_black), const Rect.fromLTWH(0, 0, 402, 159));
    final raw = await _pixels(tester, 'ride-check-card');
    for (var y = 0; y < 50; y++) {
      expect(_at(raw, 200, y), 0x000000FF);
    }
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('small phone, large text: the black, the shield and the sheet '
      'have their room', (tester) async {
    final (_, session) = await pumpTop(
      tester,
      home: _ride(stage: ActiveRideStage.waitingForRider),
      size: const Size(320, 568),
      top: 20,
      text: 2,
    );
    session.setOnline(true);
    await topFrames(tester, 3);
    tester.takeException();
    expect(tester.getRect(_black), const Rect.fromLTWH(0, 0, 320, 117));
    await _pixels(tester, 'ride-small-large-text');
    final shield = tester.getRect(
      find.byKey(const ValueKey('active-ride-safety-button')).hitTestable(),
    );
    expect(shield.top, greaterThan(tester.getRect(_grey).bottom));
    await endTop(tester);
  });

  testWidgets('"Your position is old" and a new price stand under the black, '
      'never on it', (tester) async {
    await pumpTop(tester, home: _ride());
    StalePositionWarning.instance.stale.value = true;
    await topFrames(tester, 3);
    final stale = find.byKey(const ValueKey('stale-position-banner'));
    expect(tester.getTopLeft(stale).dy, 159);
    expect(tester.getRect(_black), const Rect.fromLTWH(0, 0, 402, 159));
    await _pixels(tester, 'ride-old-position');
    StalePositionWarning.instance.stale.value = false;
    await topFrames(tester, 3);
    final notice = MeterChangeNotice();
    notice.show(tester.element(find.byType(Scaffold).last), '244 kr');
    await topFrames(tester, 3);
    final box = tester.getRect(
      find.byKey(const ValueKey('meter-change-notice')),
    );
    expect(box.top, greaterThanOrEqualTo(159 + 40));
    await tester.pump(const Duration(seconds: 6));
    await endTop(tester);
  });
}
