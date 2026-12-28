import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/scheduled/hidden_booked_popups.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/movera_radar_orb.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widget/home_top_harness.dart';
import 'real_server.dart';

/// No demo: the booked ride pop-up on the real Home, signed in to a
/// movera-server on this computer (see [RealServer]). A rider books for
/// later, the server's own timer marks the ride, and its push (which needs
/// a phone; here its content is handed over) makes the app read the list.
void main() {
  final server = RealServer.fromEnvironment();
  final sheet = find.byKey(const ValueKey('reservation-popup'));

  for (final match in [true, false]) {
    testWidgets(
      match
          ? 'the pop-up comes, Match books the ride at the server, and it '
                'does not come back'
          : 'the pop-up comes, x closes it, the ride stays open, and it does '
                'not come back',
      (tester) async {
        final home = server!;
        const car = GeoPoint(59.3326, 18.0649);
        final config = DriverRuntimeConfig.current;
        DriverRuntimeConfig.current = DriverRuntimeConfig(
          simulatedArrival: config.simulatedArrival,
          externalRouting: config.externalRouting,
          skipAccountActivation: config.skipAccountActivation,
          liveMapTicker: config.liveMapTicker,
          islandHint: config.islandHint,
          radarSound: config.radarSound,
        );
        addTearDown(() => DriverRuntimeConfig.current = config);
        final realNow = ScheduledClock.realNow;
        ScheduledClock.realNow = DateTime.now;
        ScheduledClock.instance = ScheduledClock();
        addTearDown(() {
          ScheduledClock.realNow = realNow;
          ScheduledClock.instance = ScheduledClock.fastDay();
        });

        late LiveDriverServices live;
        // The phone's storage outlives the app.
        var kept = <String>[];
        Future<void> read() =>
            ScheduledRideStore.syncFromServer(live.reservations);
        Future<void> open() async {
          await tester.runAsync(() async {
            live = await home.signIn(const StillGps(car));
          });
          LiveDriverServices.instance = live;
          ScheduledRideStore.clearRides();
          HiddenBookedPopups.forget();
          final session = DriverSessionController();
          live
            ..attach(session)
            ..onReservationsStale = () {
              unawaited(read());
            };
          ForegroundNotices.instance.onBookedRides = () => unawaited(read());
          await tester.runAsync(read);
          await pumpTop(
            tester,
            stored: {if (kept.isNotEmpty) HiddenBookedPopups.key: kept},
            bottom: 34,
            home: Builder(
              builder: (_) => DriverHome(
                key: UniqueKey(),
                sessionController: session,
                dispatchRepository: live.dispatch,
                locationRepository: const StillGps(car),
                activeRideRepository: MemoryActiveRideRepository(),
              ),
            ),
          );
          // Home first reads whether a trip was left open.
          await realTime(tester, 20);
          await tester.tap(find.byType(MoveraRadarOrb).last);
          await realUntil(tester, () => live.presence.serverOnline, 'online');
          await realTime(tester, 20);
        }

        Future<void> close() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(live.presence.goOffline);
          await tester.pump(const Duration(seconds: 30));
          unawaited(live.dispose());
          await realTime(tester, 5);
          await tester.pump(const Duration(minutes: 2));
          LiveDriverServices.instance = null;
          ForegroundNotices.instance.onBookedRides = null;
        }

        await open();
        await tester.runAsync(home.noOpenRides);
        late String ride;
        await tester.runAsync(() async {
          ride = await home.book(
            pickup: {
              'address': 'Storgatan 1, Stockholm',
              'lat': 59.3335,
              'lng': 18.066,
            },
            dropoff: {
              'address': 'Hamngatan 2, Stockholm',
              'lat': 59.345,
              'lng': 18.039,
            },
            at: DateTime.now().add(const Duration(hours: 2, minutes: 10)),
          );
          await read();
        });
        await realTime(tester, 30);
        // Listed, but not yet marked by the server.
        expect(ScheduledRideStore.isOpen(ride), isTrue);
        expect(sheet, findsNothing);

        // Its 10 minutes over: the server's own timer marks it.
        await tester.runAsync(() async {
          final timer = "kind like '%popup%' and ref_id like '$ride%'";
          expect(
            await home.sql('select count(*) from timers where $timer'),
            '1',
          );
          await home.sql('update timers set due_at=now() where $timer');
          for (var i = 0; i < 100; i++) {
            if (await home.sql('select count(*) from timers where $timer') ==
                '0') {
              break;
            }
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
          ForegroundNotices.instance.received({'kind': 'reservation_popup'});
        });
        await realUntil(tester, () => sheet.evaluate().isNotEmpty, 'pop-up');
        await realTime(tester, 25);
        Finder on(String text) => find.descendant(
          of: sheet,
          matching: find.textContaining(text, findRichText: true),
        );
        expect(on('Storgatan 1'), findsOneWidget);
        expect(on('Hamngatan 2'), findsOneWidget);
        expect(on('In 2 h'), findsOneWidget);
        expect(on('Booked ride · '), findsOneWidget);
        // The price is the server's driverTotal.
        final row = await tester.runAsync(
          () => home.sql(
            "select status, coalesce(driver_id,'') from trips "
            "where trip_id='$ride'",
          ),
        );
        expect(row, 'requested|');
        expect(on('kr'), findsOneWidget);
        if (topShots.isNotEmpty) {
          final shot = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('shot')),
          );
          await tester.runAsync(() async {
            final image = await shot.toImage(pixelRatio: 3);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            File(
              '$topShots/real-server.png',
            ).writeAsBytesSync(png!.buffer.asUint8List());
          });
        }

        await tester.tap(
          find.byKey(
            ValueKey(match ? 'home-radar-reserve' : 'reservation-hide'),
          ),
        );
        await realUntil(tester, () => sheet.evaluate().isEmpty, 'it goes');
        final after = await tester.runAsync(
          () => home.sql(
            "select status, driver_id is not null from trips "
            "where trip_id='$ride'",
          ),
        );
        expect(after, match ? 'accepted|t' : 'requested|f');
        expect(ScheduledRideStore.isOpen(ride), !match);
        if (match) {
          expect(ScheduledRideStore.acceptedPriceOf(ride), isNotNull);
        }

        // Not again: the push once more, and the app closed and opened.
        await tester.runAsync(() async {
          ForegroundNotices.instance.received({'kind': 'reservation_popup'});
          await Future<void>.delayed(const Duration(seconds: 1));
        });
        await realTime(tester, 40);
        expect(sheet, findsNothing);
        kept =
            (await SharedPreferences.getInstance()).getStringList(
              HiddenBookedPopups.key,
            ) ??
            [];
        await close();
        await open();
        await realTime(tester, 40);
        expect(ScheduledRideStore.isOpen(ride), !match);
        expect(sheet, findsNothing);
        expect(tester.takeException(), isNull);
        await tester.runAsync(home.noOpenRides);
        await close();
      },
      skip: server == null,
    );
  }
}
