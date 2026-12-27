import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/presentation/driver/sheets/movera_snap_sheet_controller.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';

/// Job 8 (B18), crash report 2026-12-13, build 69: "Null check operator used
/// on a null value", AnimationController.stop <- value= <- _panelPosition= <-
/// the springTo listener.
///
/// `PanelController.isAttached` is `_panelState != null`, and the package
/// (sliding_up_panel 2.0.0+1) never clears `_panelState` when the panel is
/// disposed. So it stays true for a panel that is gone. In a debug build
/// (these tests) Flutter's assert in AnimationController.stop speaks first;
/// a release build has no asserts and reaches `_ticker!` on the next lines.
class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with TickerProviderStateMixin {
  final panel = PanelController();
  late final snap = MoveraSnapSheetController(
    panel: panel,
    vsync: this,
    panelShown: () => showPanel,
  )..rangePx = 250;
  bool showPanel = true;

  void removePanel() => setState(() => showPanel = false);

  @override
  void dispose() {
    snap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: showPanel
        ? SlidingUpPanel(
            controller: panel,
            minHeight: 50,
            maxHeight: 300,
            panelSnapping: false,
            panel: const Text('Panel'),
          )
        : const Text('List'),
  );
}

class _Dispatch implements DispatchRepository {
  final _nearby = StreamController<List<RideOffer>>.broadcast();
  List<RideOffer> offers = const [];

  void publish(List<RideOffer> next) {
    offers = List<RideOffer>.unmodifiable(next);
    _nearby.add(offers);
  }

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream<List<RideOffer>>.multi((sink) {
    final sub = _nearby.stream.listen(sink.addSync);
    sink.onCancel = sub.cancel;
    sink.addSync(offers);
  }, isBroadcast: true);

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      Stream.value(const <RideOffer>[]);
  @override
  void refreshOffers() {}
  @override
  void releaseReservation(String reservationId) {}
  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();
  @override
  Future<ClaimResult> claimOffer(String offerId) =>
      Completer<ClaimResult>().future;
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;
  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();
}

RideOffer _trip(String id) => RideOffer(
  id: id,
  category: 'Comfort',
  fare: Money(minorUnits: 8810, currency: 'SEK'),
  rating: '4.92',
  riderName: 'Rider',
  pickupMinutes: 2,
  pickupKm: 0.8,
  tripMinutes: 6,
  tripKm: 3.1,
  pickup: 'A',
  dropoff: 'B',
  pickupPosition: const GeoPoint(59.3335, 18.0610),
  dropoffPosition: const GeoPoint(59.3380, 18.0700),
  isNearby: true,
  followsDestination: false,
);

Future<void> _frames(WidgetTester tester, int ms, [int step = 100]) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

/// Every error Flutter reports until [stop] is called.
({List<FlutterErrorDetails> errors, void Function() stop}) _collect() {
  final errors = <FlutterErrorDetails>[];
  final before = FlutterError.onError;
  FlutterError.onError = errors.add;
  return (errors: errors, stop: () => FlutterError.onError = before);
}

String _short(List<FlutterErrorDetails> errors) => errors.isEmpty
    ? 'none'
    : '${errors.length} errors, first: ${errors.first.exception}\n'
          '${errors.first.stack.toString().split('\n').where((l) => l.contains('animation_controller') || l.contains('panel.dart') || l.contains('snap_sheet')).take(8).join('\n')}';

void main() {
  for (final ease in [false, true]) {
    testWidgets('${ease ? 'easeTo' : 'springTo'}: the panel goes away while '
        'the sheet still moves, nothing is written to it', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: _Host()));
      final host = tester.state<_HostState>(find.byType(_Host));
      unawaited(ease ? host.snap.easeTo(1) : host.snap.springTo(1));
      await _frames(tester, 48, 16);
      expect(host.snap.isSpringing, isTrue);
      final seen = _collect();
      host.removePanel();
      await _frames(tester, 1600, 16);
      seen.stop();
      expect(find.text('List'), findsOneWidget);
      expect(seen.errors, isEmpty, reason: _short(seen.errors));
    });
  }

  group('the real Home', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      DriverStartPosition.clearMemory();
      IslandMessages.reset();
      ScheduledRideStore.reset();
    });

    /// Online, sheet down, "Trip found · Tap for all".
    Future<void> tripFound(WidgetTester tester) async {
      final dispatch = _Dispatch();
      final maps = GoogleMapsFlutterPlatform.instance;
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
      addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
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
                sessionController: DriverSessionController(),
                dispatchRepository: dispatch,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      tester
          .widget<GestureDetector>(
            find.byKey(const ValueKey<String>('trip-radar-touch-target')),
          )
          .onTap!
          .call();
      await _frames(tester, 1500);
      dispatch.publish([_trip('a')]);
      await _frames(tester, 26000);
      dispatch.publish([_trip('a'), _trip('b')]);
      await _frames(tester, 300);
      tester
          .widget<InkWell>(
            find.byKey(const ValueKey<String>('last-trip-launcher')),
          )
          .onTap!
          .call();
      await _frames(tester, 1000);
      dispatch.publish([_trip('b')]);
      await _frames(tester, 4000);
      tester.widget<RideRequests>(find.byType(RideRequests)).onCloseRides!(
        true,
      );
      await _frames(tester, 1000);
      expect(find.text('ON'), findsOneWidget);
    }

    PanelController panel(WidgetTester tester) => tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel).first)
        .controller!;

    testWidgets(
      'the driver closes the sheet and taps "ON" (T18; was "Tap for all") while it '
      'still settles: the list opens, no crash',
      (tester) async {
        await tripFound(tester);
        panel(tester).open();
        await _frames(tester, 1000);
        expect(panel(tester).panelPosition, 1);
        // System Back closes the raised sheet with the app's own spring.
        await tester.binding.handlePopRoute();
        var ms = 0;
        do {
          await tester.pump(const Duration(milliseconds: 8));
          ms += 8;
        } while (panel(tester).panelPosition > 0.035 && ms < 3000);
        final position = panel(tester).panelPosition;
        expect(position, inExclusiveRange(0, 0.04), reason: 'still settling');

        final seen = _collect();
        // A real touch: it must reach the button at this moment.
        await tester.tap(find.text('ON'));
        await _frames(tester, 1600, 16);
        seen.stop();
        expect(find.byType(RideRequests), findsOneWidget);
        final result = _short(seen.errors);
        await tester.pumpWidget(const SizedBox());
        expect(seen.errors, isEmpty, reason: 'position $position; $result');
      },
    );

    testWidgets('back from the offers list opened that way: the sheet rests '
        'at a stop, and its spring still works', (tester) async {
      await tripFound(tester);
      panel(tester).open();
      await _frames(tester, 1000);
      await tester.binding.handlePopRoute();
      var ms = 0;
      do {
        await tester.pump(const Duration(milliseconds: 8));
        ms += 8;
      } while (panel(tester).panelPosition > 0.035 && ms < 3000);
      expect(panel(tester).panelPosition, inExclusiveRange(0, 0.04));
      final seen = _collect();
      await tester.tap(find.text('ON'));
      await _frames(tester, 1600, 16);
      await tester.binding.handlePopRoute();
      await _frames(tester, 1600, 16);
      expect(find.byType(RideRequests), findsNothing);
      final rest = panel(tester).panelPosition;
      // Left between two stops, the app's own spring settles it.
      panel(tester).panelPosition = 0.6;
      await _frames(tester, 3000, 16);
      final settled = panel(tester).panelPosition;
      seen.stop();
      final result = _short(seen.errors);
      await tester.pumpWidget(const SizedBox());
      expect(seen.errors, isEmpty, reason: result);
      expect(rest, 0);
      expect(settled, anyOf(closeTo(0, 0.001), closeTo(1, 0.001)));
    });

    testWidgets('control: the same tap once the sheet rests is fine', (
      tester,
    ) async {
      await tripFound(tester);
      panel(tester).open();
      await _frames(tester, 1000);
      await tester.binding.handlePopRoute();
      await _frames(tester, 3000, 16);
      final seen = _collect();
      await tester.tap(find.text('ON'));
      await _frames(tester, 1600, 16);
      seen.stop();
      expect(find.byType(RideRequests), findsOneWidget);
      final result = _short(seen.errors);
      await tester.pumpWidget(const SizedBox());
      expect(seen.errors, isEmpty, reason: result);
    });
  });
}
