import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_map.dart';

import '../../integration_test/headless_map_platform.dart';

/// L-RIDES-CARD-MAP-TOO-CLOSE, the driver's side (the owner's rider
/// screenshot 2026-12-23: a very short ride, the same address at both ends,
/// showed one grey band). The driver's Trip details map fits the trip's box
/// the same way, so a box with no size zoomed in to the map's end. The box
/// needs a lowest size: about half a kilometre around the pin.
class _Recording extends HeadlessMapPlatform {
  final fits = <List<dynamic>>[];

  @override
  Future<void> moveCamera(
    CameraUpdate cameraUpdate, {
    required int mapId,
  }) async {
    final json = cameraUpdate.toJson() as List;
    if (json.first == 'newLatLngBounds') fits.add(json[1] as List);
  }

  @override
  Future<void> animateCamera(CameraUpdate cameraUpdate, {required int mapId}) =>
      moveCamera(cameraUpdate, mapId: mapId);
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

void main() {
  testWidgets('a trip with the same address at both ends keeps a street '
      'view, not one grey band', (tester) async {
    DriverAppTexts.language = 'en';
    final maps = _Recording();
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = maps;
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
    const here = GeoPoint(59.196, 17.626);
    final json = {
      ..._closedJson(),
      'distanceMeters': 0,
      'dropoff': {
        'address': 'Storgatan, Södertälje',
        'lat': 59.196,
        'lng': 17.626,
      },
    };
    final details = DriverTripDetails.tryParse(jsonDecode(jsonEncode(json)))!;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: TripDetailsMapCard(
              details: details,
              path: Future.value(
                const TripPath(
                  source: TripPathSource.driven,
                  pickup: here,
                  dropoff: here,
                  stops: [],
                  points: [here, here],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(maps.fits, isNotEmpty, reason: 'the map fits the trip');
    for (final box in maps.fits) {
      final sw = box[0] as List, ne = box[1] as List;
      final lat = (ne[0] as num) - (sw[0] as num);
      final lng = (ne[1] as num) - (sw[1] as num);
      // Fails on main: the box is 0 x 0, so the map zooms in to its end.
      expect(lat, greaterThanOrEqualTo(0.004), reason: 'north-south');
      expect(lng, greaterThanOrEqualTo(0.004), reason: 'east-west');
      expect(((ne[0] as num) + (sw[0] as num)) / 2, closeTo(59.196, 1e-9));
      expect(((ne[1] as num) + (sw[1] as num)) / 2, closeTo(17.626, 1e-9));
    }
  });
}
