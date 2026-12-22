import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_start_position.dart';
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
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3254, 18.0597),
    headingDegrees: 0,
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

const _step = Duration(microseconds: 16667);

double _sheetTop(WidgetTester t) {
  final panel = t.widget<SlidingUpPanel>(find.byType(SlidingUpPanel).first);
  return 844 -
      panel.minHeight -
      panel.controller!.panelPosition * (panel.maxHeight - panel.minHeight);
}

class _Slide {
  _Slide(this.t, this.rest);
  final WidgetTester t;
  final double rest;
  final trace = StringBuffer('move,ms,sheet_top,logo_edge,gap,map_centre\n');
  final worst = <String, double>{};

  /// Drags the sheet by [by] and lets go; reads every frame until it rests.
  Future<void> drag(String name, double by) async {
    final start = Offset(195, _sheetTop(t) + 24);
    var frame = 0;
    void read() {
      final map = paddedMap(t);
      final gap = _sheetTop(t) - map.bottom - rest;
      trace.writeln(
        '$name,${(frame++ * 1000 / 60).round()},'
        '${_sheetTop(t).toStringAsFixed(1)},${map.bottom.toStringAsFixed(1)},'
        '${gap.toStringAsFixed(1)},${map.center.dy.toStringAsFixed(1)}',
      );
      if (gap.abs() > (worst[name] ?? 0).abs()) worst[name] = gap;
    }

    final finger = await t.startGesture(start);
    for (var i = 1; i <= 14; i++) {
      await finger.moveBy(Offset(0, by / 14), timeStamp: _step * i);
      await t.pump(_step);
      read();
    }
    await finger.up(timeStamp: _step * 15);
    for (var i = 0; i < 90; i++) {
      await t.pump(_step);
      read();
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverStartPosition.clearMemory();
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });

  Future<void> show(WidgetTester t, Widget page) async {
    phone(t);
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
    useLogoMap();
    await show(
      t,
      DriverHome(
        sessionController: DriverSessionController(),
        locationRepository: _Gps(),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final low = _sheetTop(t);
    final slide = _Slide(t, 18);
    expect(low - paddedMap(t).bottom, closeTo(18, 0.5), reason: 'at rest');
    await slide.drag('CLOSED to OPEN', -500);
    expect(_sheetTop(t), lessThan(100), reason: 'it opened');
    await slide.drag('OPEN to CLOSED', 500);
    expect(_sheetTop(t), closeTo(low, 1), reason: 'it closed');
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
        locationRepository: _Gps(),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final slide = _Slide(t, 10);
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
    await close(t);
    slide.check('ride.csv');
  });
}
