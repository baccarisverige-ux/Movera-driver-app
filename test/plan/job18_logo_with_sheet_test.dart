import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/navigation/sheet_map_rule.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '_logo_map.dart';

/// Job 18, driver (owner 2026-12-22): the Google logo moves with the sheet
/// "like it's one part", on Home and on the ride. Frame by frame: the
/// logo's edge against the sheet's top edge. The distance stays the one it
/// has at rest today: 18 on Home, 10 on the ride.
class _Gps implements DriverLocationRepository {
  _Gps([this.drive = const Stream.empty()]);
  final Stream<DriverLocation> drive;

  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3254, 18.0597),
    headingDegrees: 0,
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) => drive;
}

const _step = Duration(microseconds: 16667);

double _sheetTop(WidgetTester t) {
  final panel = t.widget<SlidingUpPanel>(find.byType(SlidingUpPanel).first);
  return t.view.physicalSize.height / t.view.devicePixelRatio -
      panel.minHeight -
      panel.controller!.panelPosition * (panel.maxHeight - panel.minHeight);
}

class _Slide {
  _Slide(this.t, this.rest, [this.film = '']);
  final WidgetTester t;

  /// The film's name; its pictures are numbered through every slide.
  final String film;
  int _picture = 0;
  final double rest;
  late final map = GoogleMapsFlutterPlatform.instance as LogoMapPlatform;

  /// The most padding messages in one frame of a slide, and how many came
  /// after the sheet had come to rest.
  int most = 0, atRest = 0;

  /// The least height of the padded map.
  double least = double.infinity;
  final trace = StringBuffer('move,ms,sheet_top,logo_edge,gap,map_centre\n');
  final worst = <String, double>{};

  /// Drags the sheet by [by] and lets go; reads every frame until it rests.
  Future<void> drag(String name, double by) async {
    final folder =
        '${film}_${SheetMapRule.logoFollowsSheet ? 'now' : 'before'}';
    final start = Offset(
      t.view.physicalSize.width / t.view.devicePixelRatio / 2,
      _sheetTop(t) + 24,
    );
    var frame = 0;
    var sent = map.paddingMessages;
    var last = double.nan;
    void read() {
      final pad = paddedMap(t);
      final now = map.paddingMessages - sent;
      sent = map.paddingMessages;
      most = math.max(most, now);
      least = math.min(least, pad.height);
      if (last == _sheetTop(t)) atRest += now;
      last = _sheetTop(t);
      final gap = _sheetTop(t) - pad.bottom - rest;
      trace.writeln(
        '$name,${(frame++ * 1000 / 60).round()},'
        '${_sheetTop(t).toStringAsFixed(1)},${pad.bottom.toStringAsFixed(1)},'
        '${gap.toStringAsFixed(1)},${pad.center.dy.toStringAsFixed(1)}',
      );
      if (gap.abs() > (worst[name] ?? 0).abs()) worst[name] = gap;
    }

    final finger = await t.startGesture(start);
    for (var i = 1; i <= 14; i++) {
      await finger.moveBy(Offset(0, by / 14), timeStamp: _step * i);
      await t.pump(_step);
      read();
      if (film.isNotEmpty) {
        await shot(t, '$folder/${'${_picture++}'.padLeft(4, '0')}');
      }
    }
    await finger.up(timeStamp: _step * 15);
    for (var i = 0; i < 90; i++) {
      await t.pump(_step);
      read();
      if (film.isNotEmpty) {
        await shot(t, '$folder/${'${_picture++}'.padLeft(4, '0')}');
      }
    }
  }

  void check(String file) {
    final dir = Platform.environment['JOB18_TRACE'];
    if (dir != null) File('$dir/$file').writeAsStringSync(trace.toString());
    // ignore: avoid_print
    print('$file worst gap per move: $worst');
    for (final MapEntry(:key, :value) in worst.entries) {
      expect(value.abs(), lessThanOrEqualTo(1), reason: '$key: $value pt');
    }
  }
}

class _Dispatch implements DispatchRepository {
  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream.value([DemoAdminOffers.directAssign]);
  @override
  Stream<List<RideOffer>> watchNextTripOffers() => const Stream.empty();
  @override
  Stream<ReservationRequestPreview> watchAssignments() => const Stream.empty();
  @override
  Stream<OfferWithdrawal> watchWithdrawals() => const Stream.empty();
  @override
  void refreshOffers() {}
  @override
  void releaseReservation(String reservationId) {}
  @override
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverStartPosition.clearMemory();
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });

  Future<void> show(
    WidgetTester t,
    Widget page, {
    Size size = const Size(390, 844),
  }) async {
    phone(t, size);
    await t.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) =>
              MaterialApp(debugShowCheckedModeBanner: false, home: page),
        ),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Home: the logo stays on the sheet in every frame', (t) async {
    final map = useLogoMap();
    await show(
      t,
      DriverHome(
        sessionController: DriverSessionController(),
        locationRepository: _Gps(),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final low = _sheetTop(t);
    // P1 (owner 24 Dec, whometop16): closed, the logo rests 19 pt lower
    // and 10 pt more to the left than before (18 over the sheet -> -1;
    // the padded map's left 64 -> 54, right 100 -> 90; top 63 -> 44).
    final slide = _Slide(t, -1);
    final moves = map.cameraMoves;
    final centre = paddedMap(t).center.dy;
    expect(low - paddedMap(t).bottom, closeTo(-1, 0.5), reason: 'at rest');
    expect(paddedMap(t).left, closeTo(54, 0.5), reason: '10 more left');
    expect(390 - paddedMap(t).right, closeTo(90, 0.5), reason: 'centre kept');
    // Google's free space: 5 under the logo to the sheet's drawn edge.
    expect(logo(t).bottom, lessThanOrEqualTo(low), reason: 'over the sheet');
    // The car on main, before job 18: (36 + 390 - 72) / 2 across, and the
    // middle between 63 and 718 down.
    expect(paddedMap(t).center, const Offset(177, 390.5));
    // Our round button stands left, beside the logo, never on it.
    final button = t.getRect(
      find.byKey(const ValueKey<String>('home-safety-button')),
    );
    // ignore: avoid_print
    print('logo ${logo(t)}, our button $button');
    expect(button.overlaps(logo(t)), isFalse, reason: 'button on the logo');
    await slide.drag('CLOSED to OPEN', -500);
    expect(_sheetTop(t), lessThan(100), reason: 'it opened');
    expect(map.cameraMoves, moves, reason: 'a slide moves no camera');
    expect(paddedMap(t).height, greaterThanOrEqualTo(47.5));
    await slide.drag('OPEN to CLOSED', 500);
    expect(_sheetTop(t), closeTo(low, 1), reason: 'it closed');
    expect(paddedMap(t).center.dy, closeTo(centre, 0.5));
    expect(slide.least, greaterThanOrEqualTo(47.5));
    expect(slide.most, lessThanOrEqualTo(1), reason: 'messages in a frame');
    expect(slide.atRest, 0, reason: 'nothing is sent at rest');
    await close(t);
    slide.check('home.csv');
  });

  testWidgets('the ride: the logo stays on the sheet in every frame', (
    t,
  ) async {
    useLogoMap();
    await show(
      t,
      AcceptRide(
        // The sheet stays down (it opens by itself after an accept).
        justAccepted: false,
        locationRepository: _Gps(),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final slide = _Slide(t, 10);
    final map = slide.map;
    final before = paddedMap(t);
    final tops = <double>[_sheetTop(t)];
    for (final (name, by) in const [
      ('CLOSED to MIDDLE', -110.0),
      ('MIDDLE to OPEN', -260.0),
      ('OPEN to CLOSED', 420.0),
    ]) {
      await slide.drag(name, by);
      tops.add(_sheetTop(t));
    }
    // ignore: avoid_print
    print('ride stops: $tops');
    expect(tops.reduce(math.min), lessThan(tops.first - 200));
    expect(paddedMap(t), before, reason: 'closed again: the first place');
    expect(slide.most, lessThanOrEqualTo(1), reason: 'messages in a frame');
    expect(slide.atRest, 0, reason: 'nothing is sent at rest');
    expect(map.paddingMessages, greaterThan(20));
    await close(t);
    slide.check('ride.csv');
  });

  testWidgets('an offer comes while the sheet moves: the logo is free of '
      'the sheet and the card', (t) async {
    useLogoMap();
    await show(
      t,
      DriverHome(
        sessionController: DriverSessionController(),
        dispatchRepository: _Dispatch(),
        locationRepository: _Gps(),
      ),
    );
    t
        .widget<GestureDetector>(
          find.byKey(const ValueKey<String>('trip-radar-touch-target')),
        )
        .onTap!
        .call();
    final card = find.byType(ExclusiveRequestSheet);
    // Home shows an offer only while the sheet is all but down (0.04 of its
    // way), so the finger keeps it moving there.
    final finger = await t.startGesture(Offset(195, _sheetTop(t) + 24));
    var seen = 0, moving = false;
    final log = <String>[];
    for (var i = 0; i < 3000 && seen < 90; i++) {
      await finger.moveBy(
        Offset(0, (i ~/ 8).isEven ? -3 : 3),
        timeStamp: _step * i,
      );
      await t.pump(_step);
      final place = logo(t);
      var top = _sheetTop(t);
      if (card.evaluate().isNotEmpty) {
        // The offer itself holds the sheet where it is, halfway its move.
        if (seen++ == 0) moving = _sheetTop(t) < 735;
        top = math.min(top, t.getRect(card).top);
        log.add('sheet ${_sheetTop(t)} card ${t.getRect(card).top} $place');
      }
      expect(place.bottom, lessThanOrEqualTo(top + 1), reason: 'frame $i');
      expect(paddedMap(t).height, greaterThanOrEqualTo(47.5));
    }
    // ignore: avoid_print
    print('offer: ${log.first}; ${log.last}');
    expect(seen, 90, reason: 'the card came');
    expect(moving, isTrue, reason: 'the sheet was not at rest');
    await finger.up();
    await close(t);
  });

  testWidgets('a ride driven with the map turned to the road: the logo is '
      'free and the car stays put', (t) async {
    final map = useLogoMap();
    final drive = StreamController<DriverLocation>.broadcast();
    await show(
      t,
      AcceptRide(
        // The sheet stays down (it opens by itself after an accept).
        justAccepted: false,
        locationRepository: _Gps(drive.stream),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final moves = map.cameraMoves;
    for (var i = 1; i <= 25; i++) {
      // East, 10 m a second.
      drive.add(
        DriverLocation(
          point: GeoPoint(59.3254, 18.0597 + i * .000176),
          headingDegrees: 90,
          speedMetersPerSecond: 10,
          measuredAt: DateTime.now(),
          accuracyMeters: 5,
        ),
      );
      for (var f = 0; f < 10; f++) {
        await t.pump(const Duration(milliseconds: 100));
        // Main's place at this stop, and the logo 10 above the sheet.
        expect(paddedMap(t).center.dy, 633);
        expect(paddedMap(t).center.dx, 195);
        expect(_sheetTop(t) - paddedMap(t).bottom, closeTo(10, .3));
      }
    }
    expect(map.cameraMoves, greaterThan(moves), reason: 'the map follows');
    expect(map.lastBearing, closeTo(90, 45), reason: 'turned to the road');
    await close(t);
    await drive.close();
  });

  testWidgets('switched off, the map stands as before (Rule 21)', (t) async {
    SheetMapRule.logoFollowsSheet = false;
    addTearDown(() => SheetMapRule.logoFollowsSheet = true);
    final map = useLogoMap();
    await show(
      t,
      DriverHome(
        sessionController: DriverSessionController(),
        locationRepository: _Gps(),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final slide = _Slide(t, 18);
    final sent = map.paddingMessages;
    await slide.drag('CLOSED to OPEN', -500);
    expect(map.paddingMessages, sent);
    expect(slide.worst.values.single, lessThan(-400));
    await close(t);
  });

  // Pictures for the owner: JOB18_SHOTS=<folder>. Before is the switch off.
  for (final now in const [false, true]) {
    testWidgets('film, ${now ? 'now' : 'before'}', (t) async {
      SheetMapRule.logoFollowsSheet = now;
      addTearDown(() => SheetMapRule.logoFollowsSheet = true);
      await loadRealFonts();
      useLogoMap();
      await show(
        t,
        DriverHome(
          sessionController: DriverSessionController(),
          locationRepository: _Gps(),
          activeRideRepository: MemoryActiveRideRepository(),
        ),
      );
      final home = _Slide(t, 18, 'home');
      await home.drag('CLOSED to OPEN', -500);
      await home.drag('OPEN to CLOSED', 500);
      await close(t);
      await show(
        t,
        AcceptRide(
          // The sheet stays down (it opens by itself after an accept).
          justAccepted: false,
          locationRepository: _Gps(),
          activeRideRepository: MemoryActiveRideRepository(),
        ),
      );
      final ride = _Slide(t, 10, 'ride');
      await ride.drag('CLOSED to MIDDLE', -110);
      await ride.drag('MIDDLE to OPEN', -260);
      await ride.drag('OPEN to CLOSED', 420);
      await close(t);
    }, skip: Platform.environment['JOB18_SHOTS'] == null);
  }

  // Narrow phones: between the safety button and the radar there is no room
  // for the whole logo, so it rests higher.
  for (final size in const [Size(320, 568), Size(360, 640), Size(390, 844)]) {
    testWidgets('${size.width.round()} wide: the logo is whole between our '
        'buttons, the car stays', (t) async {
      await loadRealFonts();
      useLogoMap();
      await show(
        t,
        DriverHome(
          sessionController: DriverSessionController(),
          locationRepository: _Gps(),
        ),
        size: size,
      );
      final name = 'home ${size.width.round()} wide';
      await shot(t, 'maps/$name');
      final place = logo(t);
      final radar = t.getRect(
        find.byKey(const ValueKey<String>('trip-radar-touch-target')),
      );
      final button = t.getRect(
        find.byKey(const ValueKey<String>('home-safety-button')),
      );
      // From the round radar's middle to the nearest point of the logo.
      final near = Offset(
        radar.center.dx.clamp(place.left, place.right),
        radar.center.dy.clamp(place.top, place.bottom),
      );
      final free = (near - radar.center).distance - radar.width / 2;
      // ignore: avoid_print
      print('$name: logo $place, radar $radar, free $free');
      expect(free, greaterThanOrEqualTo(3), reason: 'the radar');
      expect(button.overlaps(place), isFalse, reason: 'the safety button');
      // Main's place: padding 36 / 72, 47 + 16 above and 108 + 18 below.
      expect(
        paddedMap(t).center,
        offsetMoreOrLessEquals(
          Offset((size.width - 36) / 2, (63 + size.height - 126) / 2),
          epsilon: .01,
        ),
        reason: 'the car',
      );
      // From this place it goes with the sheet, one part.
      final slide = _Slide(t, _sheetTop(t) - paddedMap(t).bottom);
      final before = paddedMap(t);
      await slide.drag('CLOSED to OPEN', -size.height * .6);
      await slide.drag('OPEN to CLOSED', size.height * .6);
      expect(paddedMap(t).bottom, closeTo(before.bottom, .5));
      expect(paddedMap(t).center.dy, closeTo(before.center.dy, .5));
      expect(slide.least, greaterThanOrEqualTo(47.5));
      await close(t);
      slide.check('$name.csv');
    });
  }

  testWidgets('320 wide, an offer: the logo is above the card', (t) async {
    await loadRealFonts();
    useLogoMap();
    await show(
      t,
      DriverHome(
        sessionController: DriverSessionController(),
        dispatchRepository: _Dispatch(),
        locationRepository: _Gps(),
      ),
      size: const Size(320, 568),
    );
    final orb = find.byKey(const ValueKey<String>('trip-radar-touch-target'));
    t.widget<GestureDetector>(orb).onTap!.call();
    final card = find.byType(ExclusiveRequestSheet);
    for (var i = 0; i < 300 && card.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await shot(t, 'maps/home 320 wide offer');
    expect(logo(t).bottom, lessThan(t.getRect(card).top));
    await close(t);
  });
}
