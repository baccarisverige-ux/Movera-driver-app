import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_confirm.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/presentation/driver/home/components/reservation_route_map.dart';
import 'package:movera/presentation/driver/promotions/campaign_area_map.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_logo_map.dart';

/// Job 18, driver (owner 2026-12-22: "make sure the Google is in all the map
/// screens"): on every map without a moving sheet, nothing of ours covers
/// the logo's place.
const _line =
    'qjghJgupjB_@m@q@~@k@|@m@d@i@Ck@u@u@sAs@qAm@eAy@s@_Aa@aAW_A[s@s@e@iAi@cAy@e@cAQaAUw@u@i@kA]sAu@m@y@Hm@`@k@w@_@iA';

Map<String, dynamic> _row({String? polyline}) => {
  'tripId': 'trp_sdt',
  'version': 3,
  'scheduledAt': '2026-11-29T09:00:00Z',
  'categoryId': 'economy',
  'rideType': 'normal',
  'pickup': {
    'address': 'Ängsgatan 5, Södertälje',
    'lat': 59.18905,
    'lng': 17.62148,
  },
  'dropoff': {
    'address': 'Templaregatan 1, Södertälje',
    'lat': 59.19579,
    'lng': 17.62614,
  },
  'stops': 0,
  'distanceMeters': 1400,
  'durationSeconds': 360,
  'earnings': {'amountMinor': 9500, 'currency': 'SEK'},
  'driverTotal': {'amountMinor': 11000, 'currency': 'SEK'},
  'status': 'accepted',
  'mustBeOnlineAt': '2026-11-29T08:00:00Z',
  'canStartAt': '2026-11-29T08:00:00Z',
  'routePolyline': ?polyline,
};

Future<void> _sync(WidgetTester tester, {String? polyline}) async {
  final live = LiveReservations(
    api: ApiClient(
      client: MockClient((request) async {
        final accepted = request.url.query.contains('accepted');
        return http.Response(
          jsonEncode({
            'items': [if (accepted) _row(polyline: polyline)],
            'nextCursor': null,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
    ),
  );
  await tester.runAsync(() => ScheduledRideStore.syncFromServer(live));
}

Future<void> _openList(WidgetTester tester) async {
  phone(tester);
  await tester.pumpWidget(const MaterialApp(home: ScheduledRidesScreen()));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('Accepted').first);
  await tester.pump(const Duration(milliseconds: 600));
}

Map<String, dynamic> _money(int minor, [String currency = 'SEK']) => {
  'amountMinor': minor,
  'currency': currency,
};

/// The trip of the approved pictures (Comfort · 14 december · 12:05).
Map<String, dynamic> _closedJson() => {
  'tripId': 'trp_01M9T4GYHHS0A5PJ',
  'status': 'completed',
  'kind': 'live',
  'booked': false,
  'categoryId': 'comfort',
  'createdAt': '2026-12-14T11:58:00',
  'acceptedAt': '2026-12-14T11:59:00',
  'pickedUp': true,
  'pickedUpAt': '2026-12-14T12:05:00',
  'endedAt': '2026-12-14T12:22:00',
  'durationSeconds': 1020,
  'distanceMeters': 11100,
  'end': {'endedEarly': false},
  'pickup': {'address': 'Storgatan, Södertälje', 'lat': 59.196, 'lng': 17.626},
  'dropoff': {
    'address': 'Stationsvägen, Södertälje',
    'lat': 59.164,
    'lng': 17.648,
  },
  'stops': <Object>[],
  'riderFirstName': 'Ida',
  'paymentMethod': 'cash',
  'cardNoCollect': false,
  'rideCheck': {
    'checkId': 'rck_1',
    'trigger': 'dropped_far',
    'askedAt': '2026-12-14T12:22:00',
    'answerBy': '2026-12-14T12:24:00',
    'answers': {'driver': 'ok'},
  },
  'summary': {
    'currency': 'SEK',
    'earnings': _money(8250),
    'earned': _money(8250),
    'driverTotal': _money(8250),
    'lines': <Object>[],
    'fare': _money(11000),
    'base': _money(9500),
    'extras': _money(1500),
    'passengerPaid': _money(11000),
    'moveraCommission': _money(2750),
    'moveraKeepsNow': _money(2750),
    'cashCollected': _money(11000),
    'owedToMovera': _money(2750),
  },
  'waybill': {
    'issuedAt': '2026-12-14T11:59:00',
    'pickup': {'address': 'Storgatan 12, 151 72 Södertälje'},
    'dropoff': {'address': 'Stationsvägen 3, Södertälje'},
    'stops': <Object>[],
    'driverFirstName': 'Sara',
    'vehicle': {'make': 'Volvo', 'model': 'V60', 'plate': 'ABC 123'},
    'seats': 4,
    'matchedVia': 'radar',
  },
};

const _record = TripHistoryRecord(
  tripId: 'trp_01M9T4GYHHS0A5PJ',
  riderName: 'Rider',
  whenLabel: '',
  pickup: 'Storgatan, Södertälje',
  dropoff: 'Stationsvägen, Södertälje',
  fare: '82,50 kr',
  category: 'Comfort',
  pickupPoint: GeoPoint(59.196, 17.626),
  dropoffPoint: GeoPoint(59.164, 17.648),
  status: TripStatus.completed,
);

const _path = TripPath(
  source: TripPathSource.planned,
  points: [
    GeoPoint(59.196, 17.626),
    GeoPoint(59.18, 17.63),
    GeoPoint(59.164, 17.648),
  ],
  pickup: GeoPoint(59.196, 17.626),
  dropoff: GeoPoint(59.164, 17.648),
);

ReservationRequestPreview _request({int stops = 0}) =>
    ReservationRequestPreview(
      category: 'Comfort',
      fare: '126 kr',
      pickupLabel: 'Pickup today',
      pickupAddress: 'Long pickup address, building 45, entrance B, Stockholm',
      dropoffAddress:
          'Long drop-off address, building 68, entrance C, Stockholm',
      pickupTime: '07:40',
      pickupDay: 'Today',
      tripMinutes: 19,
      tripKm: 9.4,
      pickup: const GeoPoint(59.3, 18.0),
      dropoff: const GeoPoint(59.31, 18.01),
      stops: [
        for (var i = 0; i < stops; i++)
          ReservationStop(
            address: 'Stop $i, Stockholm',
            point: GeoPoint(59.3, 18.002 + i * .001),
          ),
      ],
    );

/// The logo is on the map and [cover]'s box does not touch it.
Future<void> _free(WidgetTester t, String name, Finder? cover) async {
  await shot(t, 'maps/$name');
  final place = logo(t);
  final view = Offset.zero & const Size(390, 844);
  final box = cover == null ? null : t.getRect(cover);
  // ignore: avoid_print
  print('$name: logo $place, ours $box');
  expect(view.intersect(place), place, reason: '$name: on the screen');
  if (box != null) {
    expect(box.overlaps(place), isFalse, reason: '$name: covered by $box');
  }
}

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    useLogoMap();
    DemoReservations.reset();
    ScheduledRideStore.reset();
  });

  Future<void> show(WidgetTester t, Widget page, {double text = 1}) async {
    phone(t);
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await t.pump();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(milliseconds: 800));
  }

  for (final text in const [1.0, 1.3]) {
    testWidgets('Destination, text x$text: the sheet does not cover it', (
      t,
    ) async {
      await show(
        t,
        const DestinationConfirmScreen(
          origin: LatLng(59.3617, 17.9714),
          destination: DriverDestinationResult(
            position: LatLng(59.4032, 17.9448),
            address: 'Kista Galleria, Stockholm',
            name: 'Kista centrum',
          ),
        ),
        text: text,
      );
      final sheet = find
          .ancestor(
            of: find.byKey(const ValueKey<String>('destination-confirm')),
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.decoration is BoxDecoration,
            ),
          )
          .last;
      await _free(t, 'destination x$text', sheet);
      await t.pumpWidget(const SizedBox());
    });
  }

  for (final (stops, text) in const [(0, 1.0), (2, 1.0), (0, 1.3), (5, 1.3)]) {
    testWidgets('Reservation route, $stops stops, text x$text: the card does '
        'not cover it', (t) async {
      final request = _request(stops: stops);
      await show(
        t,
        ReservationRouteMapPage(
          request: request,
          route: Future.value(reservationWaypoints(request)),
        ),
        text: text,
      );
      await _free(
        t,
        'reservation route $stops stops x$text',
        find.byKey(const ValueKey('reservation-route-details')),
      );
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Booked ride: its small map, and its full route screen', (
    t,
  ) async {
    await _sync(t, polyline: _line);
    await _openList(t);
    await t.tap(find.textContaining('Ängsgatan 5').first);
    await t.pumpAndSettle(const Duration(milliseconds: 100));
    await _free(t, 'booked small map', null);
    final small = t.getRect(
      find.byKey(const ValueKey<String>('scheduled-details-real-map')),
    );
    expect(small.contains(logo(t).topLeft), isTrue);
    await t.tap(find.byKey(const ValueKey<String>('scheduled-route-open')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await _free(
      t,
      'booked full route',
      find.byKey(const ValueKey('reservation-route-details')),
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Trip details: the time band does not cover it', (t) async {
    await show(
      t,
      TripDetailsPage(
        details: DriverTripDetails.tryParse(
          jsonDecode(jsonEncode(_closedJson())) as Map<String, dynamic>,
        )!,
        record: _record,
        loadRideChecks: (_) async => const [],
        loadPath: (_) async => _path,
        now: () => DateTime(2026, 12, 16, 9),
      ),
    );
    await _free(
      t,
      'trip details',
      find
          .ancestor(
            of: find.byKey(const ValueKey<String>('trip-details-band')),
            matching: find.byType(Container),
          )
          .first,
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Past ride (older page): the route chip does not cover it', (
    t,
  ) async {
    await show(
      t,
      DriverRideHistoryDetail(
        record: _record,
        loadRideChecks: (_) async => const [],
        loadPath: (_) async => _path,
      ),
    );
    await _free(
      t,
      'past ride',
      find.byKey(const ValueKey<String>('history-route-source')),
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Campaign area: the logo is on the small map', (t) async {
    await show(
      t,
      const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: CampaignAreaMap(
              area: [
                GeoPoint(59.3, 18.0),
                GeoPoint(59.35, 18.0),
                GeoPoint(59.35, 18.1),
              ],
            ),
          ),
        ),
      ),
    );
    await _free(t, 'campaign', null);
    await t.pumpWidget(const SizedBox());
  });
}
