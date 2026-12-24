import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/widgets/movera_page.dart';

import '../../integration_test/headless_map_platform.dart';
import 'design_pages_harness.dart';

/// Trip details in the new design (approved picture wall3 13): the same
/// server read, words, rows, keys and handlers. Fixture as
/// test/trip_details/trip_details_page_test.dart.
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

/// The approved cancelled picture: rider cancel, fee share 25,00 kr.
Map<String, dynamic> _cancelledJson() => {
  ..._closedJson(),
  'status': 'cancelled_by_rider',
  'pickedUp': false,
  'pickedUpAt': null,
  'acceptedAt': '2026-12-14T12:05:00',
  'endedAt': '2026-12-14T12:09:00',
  'durationSeconds': null,
  'end': null,
  'rideCheck': null,
  'cancellation': {'actor': 'rider', 'reasonCode': 'plans_changed'},
  'summary': {
    'currency': 'SEK',
    'earnings': _money(2500),
    'earned': _money(2500),
    'lines': <Object>[],
    'fare': _money(4000),
    'cancelFee': _money(4000),
    'moveraCommission': _money(1500),
  },
  'waybill': null,
};

DriverTripDetails _details(Map<String, dynamic> json) =>
    DriverTripDetails.tryParse(jsonDecode(jsonEncode(json)))!;

/// The list row the page was opened from: an EXACT address (R9: never shown).
const _record = TripHistoryRecord(
  tripId: 'trp_01M9T4GYHHS0A5PJ',
  riderName: 'Ida',
  whenLabel: '',
  pickup: 'Storgatan 12, 151 72 Södertälje',
  dropoff: 'Stationsvägen 3, Södertälje',
  fare: '82,50 kr',
  category: 'Comfort',
  pickupPoint: GeoPoint(59.19555, 17.62551),
  dropoffPoint: GeoPoint(59.16411, 17.64821),
  status: TripStatus.completed,
);

final _line = TripPath(
  source: TripPathSource.planned,
  pickup: const GeoPoint(59.196, 17.626),
  dropoff: const GeoPoint(59.164, 17.648),
  stops: const [],
  points: const [GeoPoint(59.194, 17.627), GeoPoint(59.166, 17.646)],
);

void main() {
  setUpAll(loadDesignFonts);
  setUpAll(() => initializeDateFormatting('en'));

  Future<GlobalKey> pump(WidgetTester t, {List<String>? helped}) {
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
    return pumpDesignPage(
      t,
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => TripDetailsPage(
          details: DriverTripDetails.tryParse(
            jsonDecode(jsonEncode(_closedJson())),
          )!,
          record: _record,
          loadRideChecks: (_) async => const [],
          loadPath: (_) async => _line,
          now: () => DateTime(2026, 12, 16, 9),
          onHelp: (_, id) async => helped?.add(id),
        ),
      ),
    );
  }

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await pump(t);
    expect(find.byType(MoveraPage), findsOneWidget);
    await designShot(t, key, 'wall3-13-built-trip');
  });

  testWidgets('the handlers: "?", help, summary, waybill', (t) async {
    final helped = <String>[];
    await pump(t, helped: helped);
    await t.tap(find.byKey(const ValueKey('trip-details-help-top')));
    await t.pump();
    await t.ensureVisible(find.byKey(const ValueKey('trip-details-help')));
    await t.tap(find.byKey(const ValueKey('trip-details-help')));
    await t.pump();
    expect(helped, [_record.tripId, _record.tripId]);
    await t.ensureVisible(
      find.byKey(const ValueKey('trip-details-summary-toggle')),
    );
    await t.tap(find.byKey(const ValueKey('trip-details-summary-toggle')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('trip-details-waybill')));
    await t.tap(find.byKey(const ValueKey('trip-details-waybill')));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });
}
