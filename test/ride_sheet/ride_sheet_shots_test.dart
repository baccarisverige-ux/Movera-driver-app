// Pictures of every moment of the ride sheet on the real screen, for the
// eye: flutter test test/ride_sheet/ride_sheet_shots_test.dart
// --dart-define=RIDE_SHOTS=/a/folder. Without a folder: nothing overflows.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';

import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

const _drive = ActiveRideStage.onTrip;
const _wait = ActiveRideStage.waitingForRider;

final _moments = <String, AcceptRide Function()>{
  'pickup': () => sheetRide(cash: true),
  'waiting': () => sheetRide(stage: _wait, cash: true, rating: 4.9),
  'to-stop': () => sheetRide(stage: _drive, stops: 1),
  'two-stops': () => sheetRide(stage: _drive, stops: 2),
  'at-stop': () => sheetRide(stage: _drive, stops: 1, stopWait: true),
  'dropoff': () => sheetRide(stage: _drive),
  'dropoff-cash': () => sheetRide(stage: _drive, cash: true),
  'booked-guest': () => sheetRide(
    bookedTime: '07:40',
    guest: 'Maximiliana Andersson',
    rating: 4.8,
    stops: 1,
  ),
};

void main() {
  const phones = {
    '402': Size(402, 874),
    '320': Size(320, 568),
    '390': Size(390, 844),
    '430': Size(430, 932),
  };
  for (final MapEntry(key: width, value: size) in phones.entries) {
    for (final language in ['en', 'sv', 'fr']) {
      for (final MapEntry(key: name, value: ride) in _moments.entries) {
        testWidgets('$width $language $name', (tester) async {
          debugDisableShadows = false;
          final small = width == '320';
          await pumpSheet(
            tester,
            (_) => ride(),
            size: size,
            top: small ? 20 : 62,
            bottom: small ? 0 : 34,
            language: language,
          );
          await topFrames(tester, 4);
          await shoot(tester, '$width-$language/$name-1-small');
          await openSheet(tester);
          await shoot(tester, '$width-$language/$name-2-open');
          await pullSheet(tester);
          await shoot(tester, '$width-$language/$name-3-pulled');
          expect(tester.takeException(), isNull);
          await endTop(tester);
          debugDisableShadows = true;
        });
      }
    }
  }
}
