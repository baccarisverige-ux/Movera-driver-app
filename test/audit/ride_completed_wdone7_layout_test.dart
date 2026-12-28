import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';

import '../harness/iphone_interceptor.dart';
import '../large_text_walk/large_text_sweep.dart';

/// RIDE COMPLETED wdone7: at 320 and 402 wide, text 1.0 to 2.0, in en, sv
/// and fr, with the real letters and the iPhone wrapper: no stripes, no
/// text cut, nothing laid out smaller than on Android. With the picture's
/// facts no word is broken either: a title word too long to stand beside
/// its value puts the value under the words (as the shared row does from
/// text 1.6).
WaybillRecord _record({required bool cash, required bool long}) =>
    WaybillRecord(
      tripId: 'trip-0000257077000',
      statusLabel: WaybillRecord.completed,
      issuedAt: DateTime(2026, 12, 24, 8, 34),
      fare: '195,20 kr',
      service: 'Comfort',
      riderName: long ? 'Anna-Karin Lindqvist' : 'Anna',
      guestName: cash ? null : 'Maximilian',
      pickup: 'Klockarvägen 37, Södertälje',
      dropoff: 'Centralvägen 4, Salem',
      source: WaybillRecord.assignedByMoveraSource,
      driverName: 'Ali',
      vehicle: long ? 'Mercedes-Benz V-Klass Extralång' : 'Volvo XC60',
      licensePlate: 'ABC 123',
      passengerCapacity: 4,
      riderFare: long ? '1 244,00 kr' : '244,00 kr',
      paidByCash: cash,
      paymentMethod: cash ? 'cash' : 'apple_pay',
      endedEarlyBy: cash ? null : 'rider',
      debtCollected: cash
          ? const Money(minorUnits: 4500, currency: 'SEK')
          : null,
    );

void main() {
  setUpAll(loadRealFonts);
  tearDown(() {
    DriverAppTexts.language = 'en';
    InMemoryWaybillRepository.instance.reset();
  });

  for (final size in const [Size(320, 568), Size(402, 874)]) {
    for (final text in const [1.0, 1.3, 1.5, 2.0]) {
      for (final (cash, long) in const [
        (true, false),
        (false, false),
        (true, true),
        (false, true),
      ]) {
        final at = '${size.width.toInt()} text $text ${cash ? 'cash' : 'card'}';
        testWidgets('Ride completed whole, $at', (t) async {
          final found = <String>[];
          IPhoneSizes.clear();
          for (final language in const ['en', 'sv', 'fr']) {
            Widget page() {
              final record = _record(cash: cash, long: long);
              InMemoryWaybillRepository.instance
                ..reset()
                ..beginCurrent(record)
                ..completeCurrent();
              return DriverRideCompleted(
                tripId: record.tripId,
                waybillRepository: InMemoryWaybillRepository.instance,
                paidByCash: cash,
                paymentMethod: record.paymentMethod,
                receiptNumber: long ? 'SE-2026-000123' : 'SE-1042',
                // The server's trip details (order 12:39): the four rows.
                loadDetails: (_) async => TripDetailsLoaded(
                  DriverTripDetails.tryParse({
                    'tripId': record.tripId,
                    'status': 'completed',
                    'createdAt': '2026-12-24T07:10:00Z',
                    'pickedUp': true,
                    'endedAt': '2026-12-24T07:34:00Z',
                    'durationSeconds': long ? 7260 : 960,
                    'distanceMeters': long ? 124400 : 9400,
                    'summary': {
                      'earnings': {'amountMinor': 19520, 'currency': 'SEK'},
                    },
                    'pickup': {'address': 'Klockarvägen 37'},
                    'dropoff': {'address': 'Centralvägen 4'},
                    'paymentMethod': 'cash',
                  })!,
                ),
              );
            }

            for (final cut in await walk(
              t,
              page,
              language: language,
              size: size,
              text: text,
            )) {
              // The picture's facts: no word broken either.
              if ((!long && cut.startsWith('split ')) ||
                  cut.startsWith('stripes') ||
                  (cut.startsWith('cut ') &&
                      cut.contains('ride_completed.dart')) ||
                  (cut.startsWith('cut ') && cut.contains('movera_page'))) {
                found.add('$language $cut');
              }
            }
          }
          expect(found, isEmpty);
          expect(IPhoneSizes.smaller, isEmpty);
        });
      }
    }
  }
}
