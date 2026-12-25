import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/scheduled/kept_for_later.dart';

/// W1-14: the app's rule for a booked ride kept for later, on what the server
/// really sends a driver for every way a ride gets there. The server side of
/// the same cases, against its own mark: movera-server
/// test/reservations/kept_rule.test.ts.
void main() {
  Map<String, Object?> sent(String mode, String dispatchAt, String updatedAt) =>
      {
        'kind': 'scheduled',
        'status': 'accepted',
        'updatedAt': '2026-11-05T$updatedAt:00.000Z',
        'reservation': {
          'mode': mode,
          'dispatchAt': '2026-11-05T$dispatchAt:00.000Z',
          'noDriver': false,
          'overdue': false,
          'notStarted': false,
          'atRisk': false,
          'mustBeOnlineAt': '2026-11-05T06:56:00.000Z',
        },
      };

  for (final (name, mode, dispatchAt, updatedAt, kept) in const [
    ('taken from the list early', 'list', '13:30', '11:00', true),
    ('given by the admin early', 'list', '13:30', '11:00', true),
    (
      'taken from the list, read after its search time',
      'list',
      '13:30',
      '11:00',
      true,
    ),
    ('won in the search, booked for soon', 'now', '23:16', '23:16', false),
    ('booked long before, won in the search', 'list', '07:46', '07:56', false),
    (
      'given back, taken from the list by the next one',
      'list',
      '16:26',
      '13:56',
      true,
    ),
    ('given back, won in the search', 'list', '22:27', '22:37', false),
    (
      'a later time after the accept, not answered',
      'list',
      '18:26',
      '13:56',
      true,
    ),
    ('a later time after the accept, answered', 'list', '18:26', '13:56', true),
    (
      'a nearer time after the accept, its search one minute away',
      'list',
      '13:57',
      '13:56',
      true,
    ),
  ]) {
    test('$name: ${kept ? 'kept for later' : 'started'}', () {
      expect(keptForLater(sent(mode, dispatchAt, updatedAt)), kept);
    });
  }

  test('a time so near that its search time is past reads as started: the '
      'app asks to start, and a refusal for later still keeps it', () {
    final trip = sent('list', '13:46', '13:56');
    expect(keptForLater(trip), isFalse);
    for (final reason in [
      'reservation_too_early',
      'driver_on_trip',
      'driver_not_available',
    ]) {
      expect(startRefusedForLater(trip, reason), isTrue, reason: reason);
    }
  });
}
