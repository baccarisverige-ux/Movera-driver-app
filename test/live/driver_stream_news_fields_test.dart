// The guard of LiveTripNews: every field of the contract's trip, waiting and
// stop visit is named here as compared, ignored on purpose or covered
// elsewhere. A new contract field makes this test fail until someone decides.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_trip_news.dart';

const _compared = 'compared';
const _readTime = 'ignored: worked out at each read, differs without news';
const _identity = 'ignored: who, what or when; it does not change by itself';
const _version = 'covered: the server raises the version (touchTrip)';
const _ownKind = 'covered: its own event kind, never dropped as an echo';
const _notDriver = 'ignored: not in the driver view, or not shown to them';
const _atEnd = 'covered: set when the trip ends (new status or own kind)';
const _atArrive = 'ignored: written once with the arrival itself';

const _trip = {
  'waiting': _compared,
  'stops': _compared,
  'stopVisits': _compared,
  'status': 'covered: the rule needs the same status',
  'version': 'covered: the rule needs the same version',
  'sequence': 'ignored: new on every event',
  'updatedAt': 'ignored: a time, not news',
  'rideCheck': 'covered: its own exception (onTrip.rideCheck.ask)',
  'routeChange': _version,
  'eta': _ownKind,
  'etaSeconds': _ownKind,
  'driverLocation': _ownKind,
  'pickup': _ownKind,
  'paymentStatus': _ownKind,
  'ratingStatus': _ownKind,
  'leg': 'covered: eta.legVersion on the location event',
  'tripId': _identity,
  'rideId': _identity,
  'kind': _identity,
  'scheduledAt': _version,
  'createdAt': _identity,
  'acceptedAt': _identity,
  'riderId': _identity,
  'driverId': _identity,
  'vehicleId': _identity,
  'zoneId': _identity,
  'categoryId': _version,
  'rider': _identity,
  'guestName': _identity,
  'driver': _identity,
  'terms': _identity,
  'quote': _identity,
  'tripSeconds': _identity,
  'pinRequired': _identity,
  'dropoff': _version,
  'fare': _version,
  'fareLines': _version,
  'driverEarnings': _version,
  'commission': _version,
  'driverBonus': _version,
  'pickupPay': _version,
  'driverTotal': _version,
  'earningsBreakdown': _version,
  'debtCollected': _version,
  'paymentMethod': _version,
  'paymentMethodId': _version,
  'appPaymentMethod': _version,
  'cashToCollect': _version,
  'moveraCredit': _version,
  'taximeter': _version,
  'pinVerified': _version,
  'chain': _version,
  'nextAfterTripId': _version,
  'reservation': 'covered: before the ride starts, by a push (reservation_*)',
  'headingCheck': 'covered: by a push; no driver screen reads it',
  'callOpenUntil': 'covered: read when the call page opens',
  'sosAvailable': 'covered: follows the status',
  'cancellation': _atEnd,
  'tip': _atEnd,
  'finish': _atEnd,
  'moveraKeepsNow': _atEnd,
  'moveraCommission': _atEnd,
  'moneySplit': _atEnd,
  'driverAdjustments': _atEnd,
  'driverRefundTaken': _atEnd,
  'moveraCreditReversed': _atEnd,
  'pickedUp': _atEnd,
  'pickupPin': _notDriver,
  'pinAttempts': _notDriver,
  'pinBlocked': _notDriver,
  'pinSource': _notDriver,
  'searchStep': _notDriver,
  'searchMatch': _notDriver,
  'driverSilentAlert': _notDriver,
  'radarZoneSend': _notDriver,
  'moneySend': _notDriver,
  'driverBonusByKind': _notDriver,
  'adminFlag': _notDriver,
  'walletFirst': _notDriver,
  'cancelPreview': _notDriver,
  'lostDriverPaid': _notDriver,
  'driverAssigned': _notDriver,
  'routePolyline': _notDriver,
  'legRoute': _notDriver,
  'upgrade': _notDriver,
  'cardPayment': _notDriver,
  'cardHold': _notDriver,
  // v0.18.247: the rider's own reads only (contract switchCardHold).
  'switchCardHold': _notDriver,
  // v0.18.252: the rider's and the admin's views only (renewalRefused.state).
  'cardRenewal': _notDriver,
  'callsOn':
      'ignored: not news on its own; v0.18.252 (L-CALLS-HIDDEN): stored with '
      'the trip and read when the trip panel or the chat is built',
  // The copy is 0.18.252, the app claims 0.18.233.
  'longRide':
      'ignored: v0.18.236, newer than the app\'s claim (0.18.233); '
      'not read yet',
};

const _waiting = {
  'arrivedAt': _compared,
  'freeUntil': _compared,
  'noShowAt': _compared,
  'away': _compared,
  'pausedSeconds': _compared,
  'alerts': _compared,
  'chargedSecondsNow': _readTime,
  'chargedSoFar': _readTime,
  'paidMinutes': _readTime,
  'chargedSeconds': _version,
  'pauseCount': 'covered: moves together with away and pausedSeconds',
  'noShowFee': _atArrive,
  'noShowDriverShare': _atArrive,
  'rules': _atArrive,
  'freeWaitMin': _atArrive,
  'perMin': _atArrive,
  'noShowAfterMin': _atArrive,
  'waitFrom': _atArrive,
  'arrivedBy': _atArrive,
};

const _visit = {
  'arrivedAt': _compared,
  'leftAt': _compared,
  'away': _compared,
  'pausedSeconds': _compared,
  'pauseCount': _compared,
  'stopIndex': _identity,
  'arrivedBy': _atArrive,
};

/// The property names of one schema in contracts/openapi.yaml.
Set<String> _schema(String name) {
  final lines = File('contracts/openapi.yaml').readAsLinesSync();
  final start = lines.indexOf('    $name:');
  expect(start, greaterThan(0), reason: '$name is in the contract');
  final names = <String>{};
  var inside = false;
  for (final line in lines.skip(start + 1)) {
    if (RegExp(r'^ {0,4}\S').hasMatch(line)) break;
    if (RegExp(r'^ {6}\S').hasMatch(line)) inside = line == '      properties:';
    final field = RegExp(r'^ {8}(\w+):').firstMatch(line);
    if (inside && field != null) names.add(field.group(1)!);
  }
  return names;
}

void main() {
  const t0 = '2026-12-22T10:00:00Z';
  const t1 = '2026-12-22T10:05:00Z';
  const other = '2026-12-22T10:07:00Z';
  Map<String, dynamic> trip() =>
      jsonDecode(
            jsonEncode({
              'tripId': 't1',
              'version': 9,
              'status': 'arrived',
              'kind': 'live',
              'waiting': {'arrivedAt': t0, 'freeUntil': t1, 'noShowAt': t1},
              'stops': [
                {'lat': 59.3, 'lng': 18.0, 'arrivedAt': t0},
              ],
            }),
          )
          as Map<String, dynamic>;

  /// A changed value of the right shape for [field].
  Object changed(String field) => switch (field) {
    'away' => {'since': other},
    'pausedSeconds' || 'pauseCount' || 'chargedSeconds' => 60,
    'chargedSecondsNow' || 'paidMinutes' => 61,
    'chargedSoFar' ||
    'noShowFee' ||
    'noShowDriverShare' => {'amountMinor': 500, 'currency': 'SEK'},
    'alerts' => [
      {'kind': 'no_show_possible', 'at': other},
    ],
    'arrivedBy' => 'auto',
    'rules' => ['airport'],
    'stopIndex' => 3,
    _ => other,
  };

  test('every contract field is named, and no name is left over', () {
    expect(_trip.keys.toSet(), _schema('TripProjection'));
    expect(_waiting.keys.toSet(), _schema('Waiting'));
    expect(_visit.keys.toSet(), _schema('StopVisit'));
  });

  test('the same trip again is no news', () {
    expect(LiveTripNews.contentOf(trip(), trip()), isNull);
  });

  for (final MapEntry(key: field, value: why) in _waiting.entries) {
    test('waiting.$field: $why', () {
      final next = trip();
      (next['waiting'] as Map)[field] = changed(field);
      final news = LiveTripNews.contentOf(trip(), next);
      if (why == _compared) {
        expect(news!['waiting'], next['waiting']);
        expect(news.keys, isNot(contains('stops')));
      } else {
        expect(news, isNull);
      }
    });
  }

  for (final MapEntry(key: field, value: why) in _visit.entries) {
    test('stops[].$field: $why', () {
      final next = trip();
      ((next['stops'] as List).first as Map)[field] = changed(field);
      final news = LiveTripNews.contentOf(trip(), next);
      if (why == _compared) {
        expect(news!['stops'], next['stops']);
        expect(news.keys, isNot(contains('waiting')));
      } else {
        expect(news, isNull);
      }
    });
  }

  test('a trip field that is not compared is never news by itself', () {
    for (final MapEntry(key: field, value: why) in _trip.entries) {
      if (why == _compared || field == 'kind') continue;
      final next = trip()..[field] = field == 'version' ? 10 : 'in_trip';
      expect(LiveTripNews.contentOf(trip(), next), isNull, reason: field);
    }
  });

  test('news carries no status and only what changed', () {
    final next = trip()..['fare'] = {'amountMinor': 1, 'currency': 'SEK'};
    (next['waiting'] as Map)['away'] = {'since': other};
    expect(LiveTripNews.contentOf(trip(), next)!.keys.toSet(), {
      'tripId',
      'version',
      'kind',
      'waiting',
    });
  });

  test('ended, searching and requested are never news; nor is a trip not '
      'known, an older or a newer version', () {
    for (final status in [
      'searching',
      'requested',
      'completed',
      'no_show',
      'cancelled_by_rider',
      'cancelled_by_driver',
      'expired',
    ]) {
      final next = trip()..['status'] = status;
      (next['waiting'] as Map)['pausedSeconds'] = 60;
      expect(
        LiveTripNews.contentOf(trip()..['status'] = status, next),
        isNull,
        reason: status,
      );
    }
    final next = trip();
    (next['waiting'] as Map)['pausedSeconds'] = 60;
    expect(LiveTripNews.contentOf(null, next), isNull);
    for (final version in [8, 10]) {
      expect(
        LiveTripNews.contentOf(trip(), {...next, 'version': version}),
        isNull,
      );
    }
    expect(LiveTripNews.contentOf(trip(), next), isNotNull);
  });

  test('an event that leaves the waiting out says nothing about it', () {
    expect(LiveTripNews.contentOf(trip(), trip()..remove('waiting')), isNull);
    expect(LiveTripNews.contentOf(trip(), trip()..remove('stops')), isNull);
  });
}
