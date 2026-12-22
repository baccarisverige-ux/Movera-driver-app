import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';

/// Search limit (owner, 2026-12): a search with no driver ends by itself on
/// the server; its open offers are taken back (`withdrawn`). The driver app
/// drops such an offer (from the feed, on a reopen, and on a late Accept)
/// and never opens the ended ride.
Map<String, dynamic> _offer({String status = 'open', int version = 3}) => {
  'offerId': 'off-1',
  'tripId': 'trip-1',
  'kind': 'exclusive',
  'status': status,
  'version': version,
  'expiresAt': DateTime.now()
      .add(const Duration(seconds: 15))
      .toUtc()
      .toIso8601String(),
  'fare': {'amountMinor': 24500, 'currency': 'SEK'},
  'driverEarnings': {'amountMinor': 20000, 'currency': 'SEK'},
  'pickup': {'address': 'Sergels torg', 'lat': 59.3326, 'lng': 18.0649},
  'dropoff': {'address': 'Medborgarplatsen', 'lat': 59.3143, 'lng': 18.0735},
  'stops': <Object>[],
  'categoryId': 'comfort',
  'paymentMethod': 'card',
  'pickupEtaSeconds': 240,
  'pickupMeters': 1300,
  'tripSeconds': 900,
  'tripMeters': 6100,
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late http.Response Function(http.Request) answer;
  late ApiDispatchRepository repo;
  late List<Map<String, dynamic>> accepted;
  late List<String> gone;

  setUp(() async {
    accepted = [];
    gone = [];
    answer = (_) => _json({
      'items': [_offer()],
      'nextCursor': null,
    });
    repo = ApiDispatchRepository(
      client: MockClient((request) async => answer(request)),
      baseUri: Uri.parse('https://api.dev.movera.invalid/api/v1'),
      accessToken: () async => 'token',
      idempotencyKey: () => 'key-0123456789abcdef',
      onAccepted: accepted.add,
    );
    final sub = repo.watchWithdrawals().listen(
      (w) => gone.add('${w.offerId}:${w.reason.name}'),
    );
    addTearDown(sub.cancel);
    final first = repo.watchNearbyOffers().skip(1).first;
    repo.refreshOffers();
    expect(await first, hasLength(1));
  });

  test('app open: the offer leaves the screen when the search ends', () async {
    repo.ingest({
      'eventId': 'e1',
      'sequence': 1,
      'kind': 'offer_withdrawn',
      'occurredAt': '2026-12-22T12:00:00Z',
      'serverTime': '2026-12-22T12:00:00Z',
      'offer': _offer(status: 'withdrawn', version: 4),
    });
    await Future<void>.delayed(Duration.zero);
    expect(gone, ['off-1:withdrawn']);
    expect(await repo.watchNearbyOffers().first, isEmpty);
  });

  test('app opened again after the end: the offer is not there', () async {
    answer = (_) => _json({'items': <Object>[], 'nextCursor': null});
    final next = repo.watchNearbyOffers().skip(1).first;
    repo.refreshOffers();
    expect(await next, isEmpty);
  });

  test('Accept just after the end: "no longer available", not "taken by '
      'another driver", and no ride opens', () async {
    // The server's own answer to an Accept after the search ended.
    answer = (_) => _json({
      'code': 'version_mismatch',
      'message': 'This offer changed.',
      'retryable': false,
      'projection': _offer(status: 'withdrawn', version: 4),
    }, 409);
    final result = await repo.claimOffer('off-1');
    await Future<void>.delayed(Duration.zero);
    expect(result.outcome, ClaimOutcome.unavailable);
    expect(gone, ['off-1:withdrawn']);
    expect(accepted, isEmpty);
    expect(await repo.watchNearbyOffers().first, isEmpty);
  });
}
