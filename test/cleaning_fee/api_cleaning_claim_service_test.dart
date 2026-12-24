// The cleaning claim against the server (contract.json#cleaningClaims,
// driver part, v0.18.259; copied as 0.18.262): the read, the one multipart
// request with the amount, the words and 1 to 4 photos, and the refusals
// the page words itself.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/cleaning_fee/api_cleaning_claim_service.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/money/money.dart';

void main() {
  final requests = <http.Request>[];

  ApiCleaningClaimService service(
    http.Response Function(http.Request) answer,
  ) => ApiCleaningClaimService(
    ApiClient(
      client: MockClient((request) async {
        requests.add(request);
        return answer(request);
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  const sek = {'amountMinor': 200000, 'currency': 'SEK'};
  Map<String, Object?> claim(String state) => {
    'claimId': 'cln_1',
    'tripId': 'trp 1',
    'state': state,
    'amountAsked': {'amountMinor': 60000, 'currency': 'SEK'},
    if (state != 'asked')
      'amountApproved': {'amountMinor': 50000, 'currency': 'SEK'},
    'words': 'Coffee',
    'photos': [
      {
        'photoId': 'p1',
        'url': '/api/v1/driver/cleaning-claims/cln_1/photos/p1',
      },
    ],
    'askedAt': '2026-12-23T13:00:00Z',
  };

  setUp(requests.clear);

  test('the read: GET /driver/trips/{tripId}/cleaning-claim; canAsk, '
      'askUntil, maxAmount, a claim', () async {
    final s = service(
      (_) => json({
        'canAsk': true,
        'askUntil': '2026-12-24T13:52:00Z',
        'maxAmount': sek,
      }),
    );
    final start = await s.start('trp 1');
    expect(requests.single.method, 'GET');
    expect(
      requests.single.url.path,
      '/api/v1/driver/trips/trp%201/cleaning-claim',
    );
    expect(start.canAsk, isTrue);
    expect(start.shown, isTrue);
    expect(start.maxAmount, Money(minorUnits: 200000, currency: 'SEK'));
    expect(start.askUntil, DateTime.utc(2026, 12, 24, 13, 52).toLocal());
    expect(start.claim, isNull);

    final later = await service(
      (_) =>
          json({'canAsk': false, 'maxAmount': sek, 'claim': claim('upheld')}),
    ).start('trp 1');
    expect(later.canAsk, isFalse);
    expect(later.shown, isTrue, reason: 'a claim is there');
    expect(later.claim!.state, CleaningClaimState.upheld);
    expect(later.claim!.amount, Money(minorUnits: 50000, currency: 'SEK'));

    final off = await service(
      (_) => json({'canAsk': false, 'maxAmount': sek}),
    ).start('trp 1');
    expect(off.shown, isFalse, reason: 'the zone is off: no link');
  });

  test('every state of the contract is read; an unknown one is kept as '
      'unknown, never as another', () {
    for (final (wire, state) in [
      ('asked', CleaningClaimState.asked),
      ('approved', CleaningClaimState.approved),
      ('refused', CleaningClaimState.refused),
      ('paid', CleaningClaimState.paid),
      ('disagreed', CleaningClaimState.disagreed),
      ('no_answer', CleaningClaimState.noAnswer),
      ('upheld', CleaningClaimState.upheld),
      ('something_new', CleaningClaimState.unknown),
    ]) {
      expect(CleaningClaim.tryParse(claim(wire))!.state, state, reason: wire);
    }
  });

  test('the send: ONE multipart POST with amountMinor, words and each photo '
      'as a photos part, the tap\'s Idempotency-Key', () async {
    final s = service((_) => json(claim('asked'), 201));
    final photo = (
      bytes: Uint8List.fromList([1, 2, 3]),
      fileName: 'a.jpg',
      mediaType: 'image/jpeg',
    );
    final sent = await s.send(
      tripId: 'trp 1',
      amount: Money(minorUnits: 60000, currency: 'SEK'),
      words: 'Coffee on the seat',
      photos: [
        photo,
        (bytes: photo.bytes, fileName: 'b.png', mediaType: 'image/png'),
      ],
      idempotencyKey: 'key-1',
    );
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/driver/trips/trp%201/cleaning-claim');
    expect(request.headers['content-type'], startsWith('multipart/form-data'));
    expect(request.headers['idempotency-key'], 'key-1');
    final body = latin1.decode(request.bodyBytes);
    expect(body, contains('name="amountMinor"\r\n\r\n60000\r\n'));
    expect(body, contains('name="words"\r\n\r\nCoffee on the seat\r\n'));
    expect('name="photos"'.allMatches(body), hasLength(2));
    expect(body, contains('filename="a.jpg"'));
    expect(body, contains('content-type: image/png'));
    expect(sent.id, 'cln_1');
    expect(sent.state, CleaningClaimState.asked);
  });

  for (final reason in ['cleaning_claim_too_late', 'cleaning_claim_exists']) {
    test('$reason comes to the page as its own refusal', () async {
      final s = service(
        (_) =>
            json({'code': 'conflict', 'reason': reason, 'message': 'x'}, 409),
      );
      await expectLater(
        s.send(
          tripId: 't',
          amount: Money(minorUnits: 100, currency: 'SEK'),
          words: 'w',
          photos: [
            (bytes: Uint8List(1), fileName: 'a.jpg', mediaType: 'image/jpeg'),
          ],
          idempotencyKey: 'k',
        ),
        throwsA(
          isA<CleaningClaimRefused>().having((r) => r.reason, 'reason', reason),
        ),
      );
    });
  }

  test('any other refusal stays the server\'s error (the page: Could not '
      'send)', () async {
    final s = service(
      (_) => json({
        'code': 'invalid_request',
        'reason': 'cleaning_claim_over_max',
        'message': 'x',
      }, 400),
    );
    await expectLater(
      s.send(
        tripId: 't',
        amount: Money(minorUnits: 100, currency: 'SEK'),
        words: 'w',
        photos: [
          (bytes: Uint8List(1), fileName: 'a.jpg', mediaType: 'image/jpeg'),
        ],
        idempotencyKey: 'k',
      ),
      throwsA(isA<ApiError>()),
    );
  });
}
