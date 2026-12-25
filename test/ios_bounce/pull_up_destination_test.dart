// The page Destination (owner 2026-12-25, driver-destination-3.png) is a
// sheet of its own, not in the walk of pull_up_every_page_test.dart: it too
// pulls up at its end, and the sheet itself stays where it is.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/movera_scroll_behavior.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Search implements DestinationSearch {
  @override
  Future<List<DestinationPlace>> search(String query, {GeoPoint? near}) async =>
      [
        for (var i = 0; i < 12; i++)
          DestinationPlace(
            id: 'p$i',
            name: 'Street $i',
            address: 'Street $i, City',
            position: GeoPoint(59.3 + i / 100, 18),
          ),
      ];

  @override
  Future<DestinationPlace?> resolve(DestinationPlace place) async => place;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in const [Size(320, 568), Size(402, 874)]) {
    for (final found in const [false, true]) {
      testWidgets('Destination ${size.width.toInt()}, '
          '${found ? 'places found' : 'nothing typed'}', (t) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final felt = <String>[];
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              felt.add('${call.arguments}'.split('.').last);
            }
            return null;
          },
        );
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            scrollBehavior: const MoveraScrollBehavior(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      DriverDestinationPicker.open(context, search: _Search()),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('open'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.pump();
        if (found) {
          await t.enterText(
            find.byKey(const ValueKey<String>('destination-search')),
            'Street',
          );
          await t.pump(const Duration(milliseconds: 350));
          await t.pump();
          expect(find.text('Street 11'), findsOneWidget);
        }

        final page = find.byKey(const ValueKey<String>('destination-scroll'));
        final sheet = find.byKey(const ValueKey<String>('destination-sheet'));
        final list = t.state<ScrollableState>(
          find.descendant(of: page, matching: find.byType(Scrollable)).first,
        );
        list.position.jumpTo(list.position.maxScrollExtent);
        await t.pump();
        final end = list.position.pixels;
        final before = t.getRect(sheet);
        felt.clear();

        final room = t.getRect(page);
        final finger = await t.startGesture(
          Offset(room.left + 30, room.center.dy),
        );
        for (var way = 0; way < 400 && felt.length < 4; way += 5) {
          await finger.moveBy(const Offset(0, -5));
          await t.pump(const Duration(milliseconds: 4));
        }
        expect(felt, [
          'lightImpact',
          'lightImpact',
          'lightImpact',
          'mediumImpact',
        ]);
        expect(list.position.pixels, end);
        expect(t.getRect(sheet), before);
        await finger.up();
        await t.pumpAndSettle();
        expect(list.position.pixels, end);
        expect(t.getRect(sheet), before);
        expect(t.takeException(), isNull);
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
