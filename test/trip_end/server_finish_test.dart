// The end of a trip follows the server's finish: what the driver reads about
// his money, whoever ended the trip, whatever step this phone is at, once.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_outcome_sheet.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';

import '../../integration_test/hold_ride_button.dart';
import '../proof_deep/cash_end_test.dart' show shows, texts;
import '../proof_deep/steps_net_test.dart' show H, cashTrip, endedEarly, saved;
import '../s6/s6_harness.dart' show money, tripId;

final _sheet = find.byType(CashCollectSheet);
final _continue = find.byKey(const ValueKey<String>('cash-complete-ride'));
final _done = find.byKey(const ValueKey<String>('ride-completed-done'));

/// Movera completed the ride; [cash] to collect.
Map<String, Object?> _byMovera(int cash, {int? fare}) => {
  ...cashTrip(fare ?? cash),
  'cashToCollect': money(cash),
  'finish': {
    'endedEarly': false,
    'total': money(fare ?? cash),
    'cashToCollect': money(cash),
    'driverTotal': money((fare ?? cash) * 4 ~/ 5),
    'ratingAllowed': true,
  },
};

Map<String, Object?> _paidInApp(String method) => {
  ..._byMovera(30000),
  'paymentMethod': method,
  'cashToCollect': money(0),
  'finish': {
    ...(_byMovera(30000)['finish']! as Map<String, Object?>),
    'cashToCollect': money(0),
  },
};

const _status = {
  ActiveRideStage.headingToPickup: 'driver_to_pickup',
  ActiveRideStage.waitingForRider: 'arrived',
  ActiveRideStage.onTrip: 'in_trip',
};

Future<H> _open(
  WidgetTester t,
  ActiveRideStage stage, {
  Map<String, Object?> extra = const {},
  PersistedActiveRide? ride,
}) async {
  final h = H(t);
  h.server.change(_status[stage]!, extra: extra);
  h.server.activeTripId = tripId;
  await h.rides.save(ride ?? saved(stage));
  await h.openHome();
  return h;
}

/// The cash sheet with [amount], once; then the finished screen with it, and
/// Home, with nothing told again.
Future<void> _toldOnce(H h, String amount) async {
  final t = h.tester;
  await h.frames(const Duration(seconds: 3));
  expect(_sheet, findsOneWidget, reason: '${texts(t)}');
  expect(shows(t, '$amount,00'), isTrue, reason: '${texts(t)}');
  await t.tap(_continue);
  await h.frames(const Duration(seconds: 3));
  await _finished(h, amount);
}

Future<void> _finished(H h, String amount) async {
  final t = h.tester;
  expect(_sheet, findsNothing);
  expect(find.byType(TripOutcomeSheet), findsNothing);
  expect(find.byType(DriverRideCompleted), findsOneWidget);
  expect(InMemoryWaybillRepository.instance.last?.tripId, tripId);
  expect(
    t
        .widget<DriverRideCompleted>(find.byType(DriverRideCompleted))
        .cashCollected,
    contains(amount),
  );
  expect(await h.rides.read(), isNull, reason: 'told once: nothing is kept');
  await t.tap(_done);
  await h.frames(const Duration(seconds: 3));
  expect(find.byType(AcceptRide), findsNothing);
  expect(_sheet, findsNothing);
  await h.leave();
}

Future<H> _sheetOpen(WidgetTester t) async {
  final h = await _open(t, ActiveRideStage.onTrip);
  await h.frames(const Duration(seconds: 2));
  await h.openPanel();
  final finish = find.byKey(const ValueKey<String>('active-ride-finish-trip'));
  await t.ensureVisible(finish);
  await holdRideButton(t, finish);
  await h.frames(const Duration(seconds: 2));
  final collect = find.byKey(
    const ValueKey<String>('active-ride-collect-cash'),
  );
  await t.ensureVisible(collect);
  await t.tap(collect);
  await h.frames(const Duration(seconds: 3));
  expect(shows(t, '300,00'), isTrue);
  return h;
}

void main() {
  group('Movera completes a pay-in-car ride', () {
    for (final stage in ActiveRideStage.values) {
      testWidgets('the phone is at ${stage.name}', (t) async {
        final h = await _open(t, stage);
        h.server.change('completed', extra: _byMovera(30000));
        await h.frames(const Duration(seconds: 3));
        expect(shows(t, 'The rider ended'), isFalse);
        expect(shows(t, 'You ended'), isFalse);
        await _toldOnce(h, '300');
      });

      testWidgets('the app was closed at ${stage.name}', (t) async {
        final h = H(t);
        h.server.change(_status[stage]!);
        h.server.change('completed', extra: _byMovera(30000));
        await h.rides.save(saved(stage));
        await h.openHome();
        await _toldOnce(h, '300');
      });
    }

    testWidgets('told at the first open, not at the second', (t) async {
      final h = H(t);
      h.server.change('in_trip');
      h.server.change('completed', extra: _byMovera(30000));
      await h.rides.save(saved(ActiveRideStage.onTrip));
      await h.openHome();
      await _toldOnce(h, '300');
      await h.openHome();
      await h.frames(const Duration(seconds: 5));
      expect(_sheet, findsNothing);
      expect(find.byType(AcceptRide), findsNothing);
      expect(find.byType(DriverRideCompleted), findsNothing);
      expect(shows(t, '300,00'), isFalse, reason: '${texts(t)}');
      await h.leave();
    });

    testWidgets('the app is in the background', (t) async {
      final h = await _open(t, ActiveRideStage.onTrip);
      h
        ..lifecycle(AppLifecycleState.inactive)
        ..lifecycle(AppLifecycleState.hidden)
        ..lifecycle(AppLifecycleState.paused);
      h.server.change('completed', extra: _byMovera(30000), send: false);
      await h.frames(const Duration(seconds: 5));
      h
        ..lifecycle(AppLifecycleState.hidden)
        ..lifecycle(AppLifecycleState.inactive)
        ..lifecycle(AppLifecycleState.resumed);
      await h.frames(const Duration(seconds: 5));
      await _toldOnce(h, '300');
    });

    testWidgets('a minute without network', (t) async {
      final h = await _open(t, ActiveRideStage.onTrip);
      h.server.eventsMode = 'down';
      await h.server.live?.close();
      h.server.change('completed', extra: _byMovera(30000), send: false);
      await h.frames(const Duration(seconds: 2));
      h.server.eventsMode = 'sse';
      for (var i = 0; i < 9 && _sheet.evaluate().isEmpty; i++) {
        await h.frames(const Duration(seconds: 10));
      }
      await _toldOnce(h, '300');
    });

    testWidgets('the cash sheet is open with 300, the server says 330: 330', (
      t,
    ) async {
      final h = await _sheetOpen(t);
      h.server.change('completed', extra: _byMovera(33000));
      await h.frames(const Duration(seconds: 3));
      expect(shows(t, '330,00'), isTrue);
      await t.tap(_continue.last);
      await h.frames(const Duration(seconds: 3));
      await _finished(h, '330');
    });

    testWidgets('the amount changed twice before the end: the last one', (
      t,
    ) async {
      final h = await _open(t, ActiveRideStage.onTrip);
      h.server.change('in_trip', extra: cashTrip(33000));
      await h.frames(const Duration(seconds: 1));
      h.server.change('in_trip', extra: cashTrip(31000));
      h.server.change('completed', extra: _byMovera(31000));
      await _toldOnce(h, '310');
    });

    testWidgets('with Movera credit: the server\'s cash, not the fare', (
      t,
    ) async {
      final h = await _open(t, ActiveRideStage.onTrip);
      h.server.change(
        'completed',
        extra: {..._byMovera(27000, fare: 30000), 'moveraCredit': money(3000)},
      );
      await h.frames(const Duration(seconds: 3));
      expect(t.widget<CashCollectSheet>(_sheet).cash, contains('270'));
      await _toldOnce(h, '270');
    });

    testWidgets('he taps Complete at the same moment: one amount, once', (
      t,
    ) async {
      final h = await _sheetOpen(t);
      h.server.change('completed', extra: _byMovera(30000), send: false);
      await t.tap(_continue);
      await h.frames(const Duration(seconds: 1));
      // The stream brings the same end after the answer.
      h.server.live?.line(
        'id: ${h.server.log.length}\ndata: ${h.lastEnvelope}\n\n',
      );
      await h.frames(const Duration(seconds: 3));
      await _finished(h, '300');
    });

    testWidgets('his own Complete never left the phone, then Movera completes '
        'with another amount', (t) async {
      final h = await _sheetOpen(t);
      h.server.down.add('complete');
      await t.tap(_continue);
      await h.frames(const Duration(seconds: 3));
      expect(find.byType(DriverRideCompleted), findsNothing);
      h.server.change('completed', extra: _byMovera(25000));
      await _toldOnce(h, '250');
    });

    testWidgets('his own Complete never left the phone, then Movera completes '
        'with the amount he confirmed: not asked again', (t) async {
      final h = await _sheetOpen(t);
      h.server.down.add('complete');
      await t.tap(_continue);
      await h.frames(const Duration(seconds: 3));
      h.server.change('completed', extra: _byMovera(30000));
      await h.frames(const Duration(seconds: 3));
      await _finished(h, '300');
    });

    testWidgets('a next trip is queued: the cash first, then the next trip', (
      t,
    ) async {
      final ride = saved(ActiveRideStage.onTrip);
      final h = await _open(
        t,
        ActiveRideStage.onTrip,
        ride: PersistedActiveRide.fromJson({
          ...ride.toJson(),
          'next': const PersistedQueuedTrip(
            tripId: 'trp_next',
            riderName: 'Sara',
            fare: '128,40 kr',
            category: 'Comfort',
            pickup: 'Odengatan',
            dropoff: 'Kista',
            pickupLat: 59.3428,
            pickupLng: 18.0475,
            dropoffLat: 59.4032,
            dropoffLng: 17.9447,
          ).toJson(),
        }),
      );
      h.server.change('completed', extra: _byMovera(30000));
      await h.frames(const Duration(seconds: 3));
      expect(shows(t, '300,00'), isTrue);
      await t.tap(_continue);
      await h.frames(const Duration(seconds: 3));
      await t.tap(_done);
      await h.frames(const Duration(seconds: 3));
      expect(t.widget<AcceptRide>(find.byType(AcceptRide)).tripId, 'trp_next');
      await h.leave();
    });
  });

  group('Movera completes a ride that is not paid in the car', () {
    for (final method in const ['card', 'apple_pay', 'wallet']) {
      testWidgets('$method: no cash is asked', (t) async {
        final h = await _open(
          t,
          ActiveRideStage.onTrip,
          extra: {'paymentMethod': method, 'cashToCollect': money(0)},
          ride: PersistedActiveRide.fromJson({
            ...saved(ActiveRideStage.onTrip).toJson(),
            'paidByCash': false,
            'paymentMethod': method,
            'cashToCollect': null,
          }),
        );
        h.server.change('completed', extra: _paidInApp(method));
        await h.frames(const Duration(seconds: 3));
        expect(_sheet, findsNothing);
        expect(find.byType(TripOutcomeSheet), findsOneWidget);
        expect(shows(t, 'Collect'), isFalse);
        await h.leave();
      });
    }

    testWidgets('a card ride that ended before this open goes Home quietly', (
      t,
    ) async {
      final h = H(t);
      h.server.change('in_trip', extra: {'paymentMethod': 'card'});
      h.server.change('completed', extra: _paidInApp('card'));
      await h.rides.save(saved(ActiveRideStage.onTrip));
      await h.openHome();
      await h.frames(const Duration(seconds: 5));
      expect(_sheet, findsNothing);
      expect(find.byType(TripOutcomeSheet), findsNothing);
      expect(find.byType(AcceptRide), findsNothing);
      await h.leave();
    });
  });

  group('the rider ends a pay-in-car ride early', () {
    for (final stage in ActiveRideStage.values) {
      testWidgets('the phone is at ${stage.name}', (t) async {
        final h = await _open(t, stage);
        h.server.change('cancelled_by_rider', extra: endedEarly(20000));
        await h.frames(const Duration(seconds: 3));
        expect(shows(t, 'The rider ended the trip. Collect 200'), isTrue);
        await _toldOnce(h, '200');
      });
    }

    testWidgets('before he was on board: the cancel, no cash', (t) async {
      final h = await _open(t, ActiveRideStage.waitingForRider);
      h.server.change(
        'cancelled_by_rider',
        extra: {
          'cancellation': {
            'actor': 'rider',
            'reasonCode': 'something_else',
            'fee': money(9000),
            'feeKind': 'cancel',
            'driverShare': money(4500),
          },
        },
      );
      await h.frames(const Duration(seconds: 3));
      expect(_sheet, findsNothing);
      expect(find.byType(DriverRideCompleted), findsNothing);
      await h.leave();
    });
  });

  for (final (status, kind) in const [
    ('no_show', 'no_show'),
    ('cancelled_by_admin', 'cancel'),
  ]) {
    testWidgets('Movera ends the ride as $status with a fee: he reads his '
        'share, never the rider\'s fee', (t) async {
      final h = await _open(t, ActiveRideStage.waitingForRider);
      h.server.change(
        status,
        extra: {
          'cancellation': {
            'actor': 'admin',
            'reasonCode': 'something_else',
            'fee': money(9000),
            'feeKind': kind,
            'driverShare': money(4500),
          },
        },
      );
      await h.frames(const Duration(seconds: 3));
      expect(_sheet, findsNothing);
      expect(shows(t, '45'), isTrue, reason: '${texts(t)}');
      expect(shows(t, '90'), isFalse);
      await h.leave();
    });
  }
}

extension on H {
  String get lastEnvelope => jsonEncode(server.log.last);
}
