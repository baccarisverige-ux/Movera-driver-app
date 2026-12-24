import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/contracts/zone_settings.dart';

// L-CLASH-WORDS: an Accept refused with 409 reason reservation_clash (the
// server holds a booked ride too close to this one) said "another driver
// took it". It says the sentence the app already has for that code
// (schedServerClash), and the offer still leaves the screen.

void _speak(String language) {
  switch (language) {
    case 'sv':
      DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    case 'fr':
      DriverLanguage.applyZone(AppLanguages.forCountry('FR'));
    default:
      DriverLanguage.resetForTest();
  }
}

String _arb(String language) =>
    (jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
            as Map<String, dynamic>)['schedServerClash']
        as String;

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _offer({String payment = 'cash'}) => {
  'offerId': 'o1',
  'tripId': 'trip-o1',
  'kind': 'exclusive',
  'status': 'open',
  'version': 1,
  'expiresAt': DateTime.now()
      .add(const Duration(seconds: 15))
      .toUtc()
      .toIso8601String(),
  'fare': {'amountMinor': 12500, 'currency': 'TND'},
  'source': 'system',
  'pickup': {'address': 'Avenue Habib Bourguiba', 'lat': 36.80, 'lng': 10.18},
  'dropoff': {'address': 'La Marsa', 'lat': 36.88, 'lng': 10.32},
  'categoryId': 'comfort',
  'paymentMethod': payment,
  'pickupEtaSeconds': 180,
  'pickupMeters': 900,
  'tripSeconds': 720,
  'tripMeters': 5200,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(DriverLanguage.resetForTest);

  Future<(ClaimResult, List<RideOffer>)> accept() async {
    final answers = <http.Response>[
      _json({
        'items': [_offer()],
        'nextCursor': null,
      }),
      _json({
        'code': 'conflict',
        'message': 'Too close to a booked ride.',
        'reason': 'reservation_clash',
        'projection': {..._offer(), 'version': 1},
      }, 409),
    ];
    final repo = ApiDispatchRepository(
      client: MockClient((_) async => answers.removeAt(0)),
      baseUri: Uri.parse('https://api.dev.movera.invalid/api/v1'),
      accessToken: () async => 'token',
      idempotencyKey: () => 'key-1',
    );
    var shown = <RideOffer>[];
    final sub = repo.watchNearbyOffers().listen((o) => shown = o);
    final listed = repo.watchNearbyOffers().skip(1).first;
    repo.refreshOffers();
    await listed;
    expect(shown, hasLength(1));
    final result = await repo.claimOffer('o1');
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    return (result, shown);
  }

  test('not "taken by another driver"; the offer leaves the screen', () async {
    final (result, shown) = await accept();
    expect(result.isSuccess, isFalse);
    expect(result.outcome, ClaimOutcome.unavailable);
    expect(shown, isEmpty);
  });

  for (final language in ['en', 'sv', 'fr']) {
    test(
      '$language: the booked-ride clash sentence the app already has',
      () async {
        _speak(language);
        final (result, _) = await accept();
        expect(result.refusalText, _arb(language));
      },
    );
  }
}
