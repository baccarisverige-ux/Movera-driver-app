import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/core/settings/navigation_app.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';

/// v0.18.186 screenshots (contract.json#cancelScreens): the driver's cancel
/// sheets in the new look, real AcceptRide, Swedish, Poppins, map stand-in.
/// Opt-in: CANCEL_SHOTS=<dir> POPPINS=<dir> flutter test <this>. Harness
/// copied from booked_no_show_proof_test.dart:
/// Proof for contract v0.18.51 §73 items 3 and 4 (`bookedRide0_18_51.noShow`
/// and `.fees`, owner 2026-11-07 "Late arrival" and "Booked fees"):
/// (3) on a booked ride the driver's no-show button is offered only from
/// `waiting.noShowAt` (noShowAfterMin after the LATER of Arrived and the
/// pickup time), never from the phone's own count of the zone minutes;
/// (4) the no-show confirm says the booking fee the server put on the trip
/// at arrive (`waiting.noShowFee` / `noShowDriverShare`), not the zone's
/// normal no-show fee.

const _trip = 'booked-no-show';

DateTime _now = DateTime.utc(2026, 11, 8, 8, 7);

Map<String, dynamic> _projection(Map<String, dynamic> waiting) => {
  'tripId': _trip,
  'version': 4,
  'status': 'arrived',
  'kind': 'scheduled',
  'scheduledAt': '2026-11-08T08:00:00Z',
  'acceptedAt': '2026-11-08T07:20:00Z',
  'pickup': {'lat': 59.3279, 'lng': 18.0615, 'address': 'Odlarvägen 22'},
  'dropoff': {'lat': 59.3326, 'lng': 18.0649, 'address': 'T-Centralen'},
  'rider': {'firstName': 'Camille'},
  'terms': {
    'currency': 'SEK',
    // The zone's normal rule: 5 free minutes, no-show after 5, 65 kr.
    'freeWaitMin': 5,
    'waitPerMin': {'amountMinor': 500, 'currency': 'SEK'},
    'noShowAfterMin': 5,
    'noShowFee': {'amountMinor': 6500, 'currency': 'SEK'},
    'noShowDriverSharePct': 80,
    'cancelDriverSharePct': 80,
    'maxPickupMoveMeters': 200,
  },
  'waiting': waiting,
};

/// Booked 08:00, the driver arrived late at 08:07: waitFrom 08:07, free
/// until 08:12, no-show from 08:12. The booking fee is 150 kr; the driver
/// gets 80 % = 120 kr (owner Q1 2026-11-07: the no-show share).
const _lateWaiting = {
  'arrivedAt': '2026-11-08T08:07:00Z',
  'waitFrom': '2026-11-08T08:07:00Z',
  'freeUntil': '2026-11-08T08:12:00Z',
  'noShowAt': '2026-11-08T08:12:00Z',
  'noShowFee': {'amountMinor': 15000, 'currency': 'SEK'},
  'noShowDriverShare': {'amountMinor': 12000, 'currency': 'SEK'},
};

Future<void> _frames(WidgetTester tester, [int count = 16]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<MemoryDriverRealtime> _pumpWaiting(
  WidgetTester tester, {
  int waitSeconds = 0,
}) async {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final realtime = MemoryDriverRealtime();
  addTearDown(realtime.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shotKey,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          home: AcceptRide(
            tripId: _trip,
            riderName: 'Camille',
            initialStage: ActiveRideStage.waitingForRider,
            initialWaitSeconds: waitSeconds,
            activeRideRepository: MemoryActiveRideRepository(),
            realtime: realtime,
            waitNow: () => _now,
          ),
        ),
      ),
    ),
  );
  await _frames(tester);
  return realtime;
}

void _emit(MemoryDriverRealtime realtime, Map<String, dynamic> waiting) {
  realtime.emit(
    tripId: _trip,
    kind: DriverRealtimeKind.tripProjection,
    status: TripStatus.arrived,
    projection: _projection(waiting),
  );
}

Future<void> _openSheet(WidgetTester tester) async {
  tester.widget<AdaptiveTripIsland>(find.byType(AdaptiveTripIsland)).onWait();
  await _frames(tester, 8);
}

Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const ValueKey<String>('waiting-time-sheet')),
      matching: find.text('Close'),
    ),
  );
  await _frames(tester, 12);
}

final _noShowButton = find.byKey(const ValueKey('waiting-no-show-cancel'));

final _shotKey = GlobalKey();
final String? _dir = Platform.environment['CANCEL_SHOTS'];
final String _poppins = Platform.environment['POPPINS'] ?? '';

Future<void> _fonts() async {
  final flutterRoot = File(
    Platform.resolvedExecutable,
  ).parent.parent.parent.parent.parent.parent.path;
  Future<ByteData> bytes(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    roboto.addFont(bytes('$_poppins/Poppins-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(
        bytes(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      ))
      .load();
}

Future<void> _shot(WidgetTester tester, String name) async {
  final render =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    if (_dir != null) await _fonts();
  });
  setUp(() {
    _now = DateTime.utc(2026, 11, 8, 8, 12);
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    NavigationAppSetting.reset();
    DriverOfferRules.current = const DriverOfferRules(autoOffline: false);
    WaitingTerms.active = WaitingRules.current.base;
  });

  testWidgets('driver shots', skip: _dir == null, (tester) async {
    DriverAppTexts.language = 'sv';
    addTearDown(() => DriverAppTexts.language = 'en');
    final realtime = await _pumpWaiting(tester, waitSeconds: 6 * 60);
    _emit(realtime, _lateWaiting);
    await _frames(tester);
    await _openSheet(tester);
    final list = find.descendant(
      of: find.byKey(const ValueKey<String>('waiting-time-sheet')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(_noShowButton, 120, scrollable: list.first);
    await tester.tap(_noShowButton);
    await _frames(tester, 10);
    await _shot(tester, 'driver-at-pickup-no-show-confirm');
    await tester.tap(find.byKey(const ValueKey('keep-trip-cancellation')));
    await _frames(tester, 10);
    if (find.text('Close').evaluate().isNotEmpty) await _closeSheet(tester);
    // At pickup: the reasons, with Resenären kom inte and its chip.
    tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel)).controller!.open();
    await _frames(tester, 17);
    await tester.tap(find.byKey(const ValueKey('current-trip-more')).first);
    await _frames(tester, 8);
    await tester.tap(find.byKey(const ValueKey('active-ride-cancel-option')));
    await _frames(tester, 10);
    await _shot(tester, 'driver-at-pickup-reasons');
    // Before pickup look: a give-back reason, then its confirm.
    await tester.tap(
      find.byKey(
        const ValueKey('trip-cancel-reason-vehicle_issue_before_start'),
      ),
    );
    await _frames(tester, 10);
    await _shot(tester, 'driver-cancel-confirm');
    await tester.tap(find.byKey(const ValueKey('keep-trip-cancellation')));
    await _frames(tester, 10);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
