import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/home_offer_sheet.dart';
import 'package:movera/presentation/driver/home/components/radar_offer_deck.dart';

/// Walk 2026-12-24 point 8 (REPORT-B; pictures 33 and 39 of
/// plan/third-account/dm4/walk-2026-12-24): after a cancel or a no-show the
/// toast "Trip cancelled · ..." lay over the Accept bar of the next offer
/// while its seconds ran. An offer that comes up takes the toast away.
void main() {
  Future<void> showToast(WidgetTester tester) async {
    final context = tester.element(find.byKey(const ValueKey('host')));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Trip cancelled · Rider asked to cancel'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Trip cancelled · Rider asked to cancel'), findsOneWidget);
  }

  Widget app(Widget body) => MaterialApp(
    home: Scaffold(
      body: SizedBox.expand(key: const ValueKey('host'), child: body),
    ),
  );

  testWidgets(
    'an Exclusive or booked offer sheet that rises clears the toast',
    (tester) async {
      final shown = ValueNotifier<bool>(false);
      await tester.pumpWidget(
        app(
          ValueListenableBuilder<bool>(
            valueListenable: shown,
            builder: (_, on, _) => HomeOfferSheet(
              id: on ? 'o1' : null,
              visible: on,
              riseDelay: Duration.zero,
              content: on ? (_) => const Text('Accept') : null,
            ),
          ),
        ),
      );
      await showToast(tester);
      shown.value = true;
      await tester.pump();
      await tester.pump(HomeOfferSheet.riseDuration);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Trip cancelled · Rider asked to cancel'), findsNothing);
    },
  );

  testWidgets('a Radar offer that shows clears the toast', (tester) async {
    final ids = ValueNotifier<List<String>>(const []);
    await tester.pumpWidget(
      app(
        ValueListenableBuilder<List<String>>(
          valueListenable: ids,
          builder: (_, list, _) => list.isEmpty
              ? const SizedBox.shrink()
              : RadarOfferDeck(
                  ids: list,
                  cardFor: (id) => Text('Match $id'),
                  onFrontChanged: (_) {},
                ),
        ),
      ),
    );
    await showToast(tester);
    ids.value = const ['r1'];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Trip cancelled · Rider asked to cancel'), findsNothing);
  });
}
