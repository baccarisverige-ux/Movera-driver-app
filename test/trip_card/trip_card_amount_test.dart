// The trip card's amount (what the driver earns) is the server's newest
// `driverTotal`, at every step of the trip and after a reopen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_card.dart';

import '../proof_deep/steps_net_test.dart' show H, cashTrip, saved;
import '../s6/s6_harness.dart' show money, projection, tripId;

const _status = {
  ActiveRideStage.headingToPickup: 'driver_to_pickup',
  ActiveRideStage.waitingForRider: 'arrived',
  ActiveRideStage.onTrip: 'in_trip',
};

/// A fare the driver earns [driver] of.
Map<String, Object?> _money(int fare, int driver) => {
  ...cashTrip(fare),
  'driverEarnings': money(driver),
  'driverTotal': money(driver),
};

String _card(WidgetTester t) => t
    .widget<TripCard>(
      find.byKey(const ValueKey<String>('active-ride-current-trip-card')),
    )
    .fare;

Future<H> _open(WidgetTester t, ActiveRideStage stage) async {
  final h = H(t);
  h.server.change(_status[stage]!, extra: _money(6750, 5400));
  h.server.activeTripId = tripId;
  await h.rides.save(saved(stage));
  await h.openHome();
  await h.openPanel();
  expect(_card(t), startsWith('54'));
  return h;
}

void main() {
  for (final stage in ActiveRideStage.values) {
    final status = _status[stage]!;
    group(stage.name, () {
      testWidgets('the fare is changed after accept', (t) async {
        final h = await _open(t, stage);
        h.server.change(status, extra: _money(30000, 24000));
        await h.frames(const Duration(seconds: 2));
        expect(_card(t), '240,00 kr');
        await h.leave();
      });

      testWidgets('the waiting is corrected', (t) async {
        final h = await _open(t, stage);
        h.server.change(
          status,
          extra: {
            ..._money(9750, 7800),
            'fareLines': [
              {'code': 'fare', 'amount': money(6750)},
              {'code': 'waiting', 'amount': money(3000)},
            ],
          },
        );
        await h.frames(const Duration(seconds: 2));
        expect(_card(t), '78,00 kr');
        await h.leave();
      });

      testWidgets('only the driver\'s pay is changed', (t) async {
        final h = await _open(t, stage);
        h.server.change(status, extra: _money(6750, 6400));
        await h.frames(const Duration(seconds: 2));
        expect(_card(t), '64,00 kr');
        await h.leave();
      });

      testWidgets('changed while the app was closed', (t) async {
        final h = H(t);
        h.server.change(status, extra: _money(6750, 5400));
        h.server.change(status, extra: _money(30000, 24000));
        h.server.activeTripId = tripId;
        await h.rides.save(saved(stage));
        await h.openHome();
        await h.openPanel();
        expect(_card(t), '240,00 kr');
        await h.leave();
      });

      testWidgets('an older trip that arrives last changes nothing', (t) async {
        final h = await _open(t, stage);
        h.server.change(status, extra: _money(30000, 24000));
        await h.frames(const Duration(seconds: 2));
        LiveDriverServices.instance!.trips.observe(
          projection(status, version: 1, extra: _money(6750, 5400)).cast(),
        );
        h.server.change(status, extra: {..._money(30000, 24000), 'eta': null});
        await h.frames(const Duration(seconds: 2));
        expect(_card(t), '240,00 kr');
        await h.leave();
      });

      testWidgets('a route change is accepted, then the fare is changed', (
        t,
      ) async {
        final h = await _open(t, stage);
        final change = {
          'changeId': 'chg_1',
          'status': 'accepted',
          'answeredBy': 'driver',
          'total': money(12000),
          'driverTotal': money(9600),
          'dropoff': {
            'lat': 59.35,
            'lng': 18.09,
            'address': 'Odengatan 1, Stockholm',
          },
          'stops': const <Object>[],
        };
        h.server.change(
          status,
          extra: {..._money(12000, 9600), 'routeChange': change},
        );
        await h.frames(const Duration(seconds: 2));
        expect(_card(t), '96,00 kr');
        h.server.change(
          status,
          extra: {..._money(15000, 12000), 'routeChange': change},
        );
        await h.frames(const Duration(seconds: 2));
        expect(_card(t), '120,00 kr');
        await h.leave();
      });
    });
  }
}
