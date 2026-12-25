// Pictures of the page Destination over the real ride screen, for the eye:
// flutter test test/destination/destination_sheet_shots_test.dart
// --dart-define=RIDE_SHOTS=/a/folder. Without a folder: nothing overflows.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_confirm.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;

DestinationPlace _place(String name, String rest, int i) => DestinationPlace(
  id: 'p$i',
  name: name,
  address: '$name, $rest',
  position: GeoPoint(59.33 + i / 100, 18.06),
);

class _Search implements DestinationSearch {
  @override
  Future<List<DestinationPlace>> search(String query, {GeoPoint? near}) async =>
      query.startsWith('Serg')
      ? [
          _place('Sergels torg 1', '111 57 Stockholm, Sverige', 1),
          _place('Sergelgatan', '111 57 Stockholm, Sverige', 2),
          _place('Sergels väg', '217 57 Malmö, Sverige', 3),
        ]
      : query == 'fel'
      ? throw StateError('no network')
      : const [];

  @override
  Future<DestinationPlace?> resolve(DestinationPlace place) async => place;
}

void main() {
  for (final (size, language, text) in const [
    (Size(402, 874), 'sv', 1.0),
    (Size(402, 874), 'fr', 1.0),
    (Size(402, 874), 'en', 1.0),
    (Size(320, 568), 'fr', 1.0),
    (Size(320, 568), 'sv', 2.0),
  ]) {
    final name = '${size.width.round()}-$language-$text';
    testWidgets('pictures $name', (tester) async {
      debugDisableShadows = false;
      final small = size.width == 320;
      await pumpSheet(
        tester,
        (_) => sheetRide(stage: ActiveRideStage.onTrip),
        size: size,
        top: small ? 20 : 59,
        bottom: small ? 0 : 34,
        language: language,
        text: text,
      );
      await topFrames(tester, 4);
      Future<void> open({bool recent = true}) async {
        SharedPreferences.setMockInitialValues({
          if (recent)
            RecentDestinations.key: jsonEncode([
              _place(
                'Arlanda Airport (ARN)',
                'Stockholm-Arlanda, Sverige',
                5,
              ).toJson(),
            ]),
        });
        // As the ride opens it, with a search that needs no server.
        openDestination(tester, _Search());
        await topFrames(tester, 10);
      }

      Future<void> type(String words) async {
        await tester.enterText(byKey('destination-search'), words);
        await topFrames(tester, 8);
      }

      await open();
      await shoot(tester, 'destination/$name-1-opens');
      await type('Sergels');
      await shoot(tester, 'destination/$name-2-types');
      await type('zzz');
      await shoot(tester, 'destination/$name-3-nothing');
      await type('fel');
      await shoot(tester, 'destination/$name-4-no-connection');
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(DriverDestinationPicker))).pop();
      await topFrames(tester, 8);
      await open(recent: false);
      await shoot(tester, 'destination/$name-5-first-time');
      await type('Sergels');
      await tester.tap(find.text('Sergels torg 1'));
      await topFrames(tester, 12);
      expect(find.byType(DestinationConfirmScreen), findsOneWidget);
      await shoot(tester, 'destination/$name-6-next-page');
      expect(tester.takeException(), isNull);
      await endTop(tester);
      debugDisableShadows = true;
    });
  }
}

void openDestination(WidgetTester tester, DestinationSearch search) {
  final page = tester.element(byKey('ride-sheet-head'));
  pushSingle<DriverDestinationResult>(
    page,
    MaterialPageRoute(
      builder: (_) => DriverDestinationPicker(
        origin: const LatLng(59.3293, 18.0686),
        search: search,
      ),
    ),
  );
}
