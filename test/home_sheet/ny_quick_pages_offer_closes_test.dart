// DESIGN 28 (owner 29 Dec 2026): when a trip offer comes while the quick
// pages pop-up is open, the pop-up closes. Every offer face rises through
// HomeOfferSheet (Exclusive, booked request) or RadarOfferDeck (Radar).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/home_offer_sheet.dart';
import 'package:movera/presentation/driver/home/components/home_quick_pages.dart';
import 'package:movera/presentation/driver/home/components/radar_offer_deck.dart';
import 'package:movera/widgets/movera_page_icons.dart';

final _window = find.byKey(const ValueKey<String>('home-quick-pages'));

Widget _app(Widget body) => MaterialApp(
  home: Scaffold(
    body: SizedBox.expand(key: const ValueKey('host'), child: body),
  ),
);

Future<void> _openPages(WidgetTester tester) async {
  final context = tester.element(find.byKey(const ValueKey('host')));
  HomeQuickPages.show(
    context,
    pages: [
      for (final key in ['a', 'b', 'c', 'd'])
        HomeQuickPage(
          key: key,
          icon: MoveraIcon.wallet,
          label: key,
          onOpen: () {},
        ),
    ],
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(_window, findsOneWidget);
}

void main() {
  testWidgets('an Exclusive or booked offer that rises closes the pop-up', (
    tester,
  ) async {
    final shown = ValueNotifier<bool>(false);
    await tester.pumpWidget(
      _app(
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
    await _openPages(tester);
    shown.value = true;
    await tester.pump();
    await tester.pump(HomeOfferSheet.riseDuration);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_window, findsNothing);
  });

  testWidgets('a Radar offer that shows closes the pop-up', (tester) async {
    final ids = ValueNotifier<List<String>>(const []);
    await tester.pumpWidget(
      _app(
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
    await _openPages(tester);
    ids.value = const ['r1'];
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_window, findsNothing);
  });

  testWidgets('closing with no pop-up open does nothing', (tester) async {
    await tester.pumpWidget(_app(const Text('home')));
    HomeQuickPages.closeOpen();
    await tester.pump();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a page opened from the pop-up is not closed by an offer', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const SizedBox()));
    final context = tester.element(find.byKey(const ValueKey('host')));
    HomeQuickPages.show(
      context,
      pages: [
        HomeQuickPage(
          key: 'open-page',
          icon: MoveraIcon.wallet,
          label: 'Wallet',
          onOpen: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('wallet page')),
            ),
          ),
        ),
      ],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('open-page')));
    await tester.pumpAndSettle();
    expect(find.text('wallet page'), findsOneWidget);
    HomeQuickPages.closeOpen();
    await tester.pumpAndSettle();
    expect(find.text('wallet page'), findsOneWidget);
  });
}
