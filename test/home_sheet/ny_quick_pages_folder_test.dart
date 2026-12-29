// DESIGN 28 (owner approved 29 Dec 2026, quick-pages-folder-grey-fr.png):
// the bar's right button opens a glass pop-up in the MIDDLE of the screen,
// like an iPhone folder: about half the screen wide, square, big round
// corners, clear glass with a soft soap-bubble shine on its edge; inside
// 4 light grey #F1F2F6 tiles, 2 by 2, black icons, black names. The
// background is not darkened and not blurred. A touch anywhere closes it.
//
// Pictures: HOME_SHEET_SHOTS=<dir> flutter test test/home_sheet/ny_quick_pages_folder_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/home/components/home_quick_pages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/deferred_screen.dart';
import 'package:movera/widgets/movera_page_icons.dart';

import '_home.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

const _tiles = [
  'home-quick-wallet',
  'home-quick-history',
  'home-quick-notifications',
  'home-quick-scheduled',
];

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_key('home-bar-quick-pages'));
  await frames(tester, 6);
}

void main() {
  testWidgets('a square glass pop-up, half the screen wide, in the middle', (
    tester,
  ) async {
    await pumpHome(tester, language: 'fr');
    await _open(tester);
    final window = tester.getRect(_key('home-quick-pages'));
    expect(window.width, closeTo(iPhone.width * HomeQuickPages.widthShare, 1));
    expect(HomeQuickPages.widthShare, closeTo(.5, .01));
    expect(window.height, closeTo(window.width, 1));
    expect(window.center.dx, closeTo(iPhone.width / 2, 1));
    expect(window.center.dy, closeTo(iPhone.height / 2, 1));
    // Big round corners, like an iPhone folder.
    final box = tester.widget<DecoratedBox>(_key('home-quick-pages'));
    final radius = (box.decoration as BoxDecoration).borderRadius!
        .resolve(TextDirection.ltr)
        .topLeft
        .x;
    expect(radius, greaterThanOrEqualTo(window.width * .1));
    // The soap-bubble shine on its edge.
    expect(_key('home-quick-pages-shine'), findsOneWidget);
    expect(tester.getRect(_key('home-quick-pages-shine')), window);
    await shot(tester, 'ny-28-quick-pages-folder-fr');
    await close(tester);
  });

  testWidgets('the background is not darkened and not blurred', (
    tester,
  ) async {
    await pumpHome(tester, language: 'fr');
    await _open(tester);
    for (final barrier in tester.widgetList<ModalBarrier>(
      find.byType(ModalBarrier),
    )) {
      expect(barrier.color?.a ?? 0, 0);
    }
    // No blur wider than the glass itself.
    final window = tester.getRect(_key('home-quick-pages'));
    for (final element in find.byType(BackdropFilter).evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(window.inflate(.5).contains(rect.topLeft), isTrue);
      expect(window.inflate(.5).contains(rect.bottomRight), isTrue);
    }
    await close(tester);
  });

  testWidgets('4 light grey tiles, 2 by 2, black icons and black names', (
    tester,
  ) async {
    await pumpHome(tester, language: 'fr');
    final account = accountSessionOf(tester.element(find.byType(DriverHome)))!;
    account.unreadNotifications.value = 3;
    await _open(tester);
    final rects = [for (final key in _tiles) tester.getRect(_key('$key-tile'))];
    for (final (i, key) in _tiles.indexed) {
      final tile = tester.widget<DecoratedBox>(_key('$key-tile'));
      expect(
        (tile.decoration as BoxDecoration).color,
        const Color(0xFFF1F2F6),
        reason: key,
      );
      final icon = tester.widget<MoveraPageIcon>(
        find.descendant(of: _key(key), matching: find.byType(MoveraPageIcon)),
      );
      expect(icon.color, Colors.black, reason: key);
      expect(rects[i].width, closeTo(rects[i].height, .5), reason: key);
    }
    // 2 by 2: wallet, history above; notifications, scheduled below.
    expect(rects[0].top, closeTo(rects[1].top, .5));
    expect(rects[2].top, closeTo(rects[3].top, .5));
    expect(rects[2].top, greaterThan(rects[0].bottom));
    expect(rects[0].left, closeTo(rects[2].left, .5));
    expect(rects[1].left, greaterThan(rects[0].right));
    final window = tester.getRect(_key('home-quick-pages'));
    for (final rect in rects) {
      expect(window.contains(rect.topLeft), isTrue);
      expect(window.contains(rect.bottomRight), isTrue);
    }
    for (final name in [
      'Portefeuille',
      'Historique',
      'Notifications',
      'Programmées',
    ]) {
      final text = tester.widget<Text>(
        find.descendant(
          of: _key('home-quick-pages'),
          matching: find.text(name),
        ),
      );
      expect(text.style?.color, Colors.black, reason: name);
      final rect = tester.getRect(find.text(name));
      expect(window.contains(rect.bottomRight), isTrue, reason: name);
    }
    // Today's unread badge on the bell.
    expect(
      find.descendant(
        of: _key('home-quick-notifications-badge'),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    await close(tester);
  });

  for (final (name, at) in [
    ('far outside', (Rect w) => const Offset(40, 200)),
    ('on the glass between the tiles', (Rect w) => w.center),
    ('on the glass edge', (Rect w) => w.topLeft + const Offset(6, 6)),
  ]) {
    testWidgets('a touch $name closes the whole pop-up, no page opens', (
      tester,
    ) async {
      await pumpHome(tester, language: 'fr');
      await _open(tester);
      final window = tester.getRect(_key('home-quick-pages'));
      await tester.tapAt(at(window));
      await frames(tester, 6);
      expect(_key('home-quick-pages'), findsNothing);
      expect(find.byType(DeferredScreen), findsNothing);
      await close(tester);
    });
  }

  testWidgets('a tile still opens the same page', (tester) async {
    await pumpHome(tester, language: 'fr');
    await _open(tester);
    await tester.tap(_key('home-quick-wallet'));
    await frames(tester, 10);
    expect(_key('home-quick-pages'), findsNothing);
    expect(find.byType(DeferredScreen), findsWidgets);
    await close(tester);
  });

  testWidgets('a small phone and big text: no overflow', (tester) async {
    await pumpHome(tester, language: 'fr', size: smallPhone, text: 1.3);
    await _open(tester);
    expect(tester.takeException(), isNull);
    final window = tester.getRect(_key('home-quick-pages'));
    expect(window.width, closeTo(smallPhone.width / 2, 1));
    await close(tester);
  });

  test('the shine is a soft rainbow', () {
    final colors = HomeQuickPagesShine.rainbow;
    expect(colors.length, greaterThanOrEqualTo(5));
    final hues = {
      for (final c in colors) HSVColor.fromColor(c).hue ~/ 40,
    };
    expect(hues.length, greaterThanOrEqualTo(4));
    for (final c in colors) {
      expect(c.a, lessThan(.8), reason: 'soft');
    }
  });
}
