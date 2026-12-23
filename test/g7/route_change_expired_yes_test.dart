// Row L-ROUTE-CHANGE-EXPIRED-WORDS, driver part (answer 2026-12-22 23:39):
// the driver taps Accept, but the rider boarded before his yes; the server
// answers 200 with the change "expired". The app must not say "accepted"
// nor take the new route: the route stays as it was.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart' as l10n;
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/presentation/driver/accept%20ride/route_change_sheet.dart';

Map<String, dynamic> _money(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> _change(String status) => {
  'changeId': 'rc_1',
  'routeQuoteId': 'rq_1',
  'status': status,
  'dropoff': {'lat': 59.3383, 'lng': 17.9393, 'address': 'Brommaplan'},
  'stops': <Object>[],
  'total': _money(25000),
  'difference': _money(6000),
  'askedAt': '2026-11-02T10:00:00Z',
  'answerBy': '2026-11-02T10:01:00Z',
  'driverTotal': _money(20000),
};

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  for (final language in const ['sv', 'fr', 'en']) {
    test('a yes answered 200 with "expired": no "accepted", the route stays '
        '($language)', () async {
      DriverAppTexts.language = language;
      final trips = LiveTripCommands(
        api: ApiClient(
          client: MockClient(
            (request) async => http.Response(
              jsonEncode({
                'tripId': 't1',
                'status': 'in_trip',
                'version': 10,
                'routeChange': _change('expired'),
              }),
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
          baseUri: Uri.parse('https://api.example.test'),
          tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
        ),
      )..observe({'tripId': 't1', 'status': 'in_trip', 'version': 9});

      final outcome = await trips.answerRouteChange(
        't1',
        changeId: 'rc_1',
        accept: true,
      );
      expect(outcome.ok, isTrue);
      // What the trip screen reads after the answer (accept_ride_route_
      // change.dart _answerRouteChange -> _onTripExtras).
      final change = TripLiveDetails.fromProjection(
        trips.projectionOf('t1')!,
      ).routeChange!;
      expect(change.status, 'expired');
      // The new route is applied only for an accepted change.
      expect(change.accepted, isFalse);
      final line = routeChangeIslandLine(change)!;
      expect(line, isNot(contains(l10n.tr.g7RouteAcceptedIsland)));
      expect(line, isNot(contains(l10n.tr.g7RouteChanged)));
      // The words that exist today: "No answer in time. The route stays
      // the same" (sv "Inget svar i tid. Resan är oförändrad").
      expect(line, l10n.tr.g7RouteExpiredIsland);
    });
  }
}
