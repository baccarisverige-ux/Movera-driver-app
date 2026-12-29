// The top of Home (owner 2026-12-23): two round buttons, a nearly white
// island between them, and the map up to the top edge of the screen.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';

import 'home_top_harness.dart';

const _island = ValueKey<String>('home-island');
const _middle = ValueKey<String>('last-trip-launcher');
const _search = ValueKey<String>('destination-mode-open');

final _menuTap = find.ancestor(
  of: find.byType(HomeMenuIcon),
  matching: find.byType(InkWell),
);

/// The painted height of the island and the buttons.
const _high = 39.3;

/// A round button with this top-left corner.
Matcher _near(double left, double top) => isA<Rect>()
    .having((r) => r.left, 'left', closeTo(left, .01))
    .having((r) => r.top, 'top', closeTo(top, .01))
    .having((r) => r.width, 'width', closeTo(_high, .01))
    .having((r) => r.height, 'height', closeTo(_high, .01));

/// What is painted of a button.
Rect _painted(WidgetTester tester, Finder tap) => tester.getRect(
  find.descendant(of: tap, matching: find.byType(HomeTopSurface)),
);

Future<void> _show(WidgetTester tester, IslandMessage message) async {
  IslandMessages.show(message);
  await topFrames(tester, 10);
}

bool _hits(WidgetTester tester, Finder target, Offset at) {
  final box = tester.renderObject(target);
  return tester.hitTestOnBinding(at).path.any((e) => e.target == box);
}

/// The longest of the messages that vary most in length.
IslandMessage _longest() {
  final all = [
    HomeIslandNotices.holdSuspended(() {}),
    HomeIslandNotices.holdNotActive(() {}),
    HomeIslandNotices.lateReassigned(16),
    HomeIslandNotices.documentExpired('Taxiförarlegitimation'),
    HomeIslandNotices.offlineAfterMissed(12),
    HomeIslandNotices.leaveNow('14:30', riderName: 'Alexandra'),
    HomeIslandNotices.unreadableTripNotClosed,
    HomeIslandNotices.riderCancelledWithFee(
      const Money(minorUnits: 3500, currency: 'SEK'),
    ),
  ]..sort((a, b) => b.title.length.compareTo(a.title.length));
  return all.first;
}

void main() {
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);

  // Owner 26 Dec: 39.3 high (was 35). New Year design 1 (owner 29 Dec
  // 2026, island-approved-4-white-fr.png): the money island 152 wide.
  testWidgets('sizes: 39.3 high buttons 16 from the sides, island 152', (
    tester,
  ) async {
    await pumpTop(tester);
    final island = tester.getRect(find.byKey(_island));
    expect(island.width, closeTo(IslandMoneyFace.width, .01));
    expect(island.height, closeTo(_high, .01));
    expect(island.center.dx, 201);
    expect(island.top, 76);
    expect(_painted(tester, _menuTap), _near(16, 76));
    expect(_painted(tester, find.byKey(_search)), _near(402 - 16 - _high, 76));
    await endTop(tester);
  });

  for (final language in ['en', 'sv', 'fr']) {
    for (final width in [320.0, 375.0, 390.0, 402.0, 430.0]) {
      testWidgets('the longest message leaves both buttons free: $language '
          '$width', (tester) async {
        for (final text in [1.0, 1.6, 3.0]) {
          await pumpTop(
            tester,
            size: Size(width, 780),
            text: text,
            language: language,
          );
          final message = _longest();
          await _show(tester, message);
          final island = tester.getRect(find.byKey(_island));
          final menu = _painted(tester, _menuTap);
          final search = _painted(tester, find.byKey(_search));
          expect(menu, _near(16, 76));
          expect(search, _near(width - 16 - _high, 76));
          expect(island.left - menu.right, greaterThanOrEqualTo(7.999));
          expect(search.left - island.right, greaterThanOrEqualTo(7.999));
          expect(island.height, closeTo(_high, .01));
          // Whole, inside the island.
          final words = find.descendant(
            of: find.byType(IslandNoticeFace),
            matching: find.text(message.title),
          );
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: words, matching: find.byType(RichText)),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: message.title);
          expect(paragraph.text.style!.fontSize, greaterThanOrEqualTo(9));
          final box = tester.getRect(words);
          expect(island.contains(box.topLeft), isTrue);
          expect(island.contains(box.bottomRight), isTrue);
          // Each touch goes to the right one, 48 x 48 for the buttons.
          for (final (target, at) in [
            (_menuTap, menu),
            (find.byKey(_search), search),
          ]) {
            final touch = at.inflate((48 - _high) / 2);
            expect(
              tester.getRect(target),
              rectMoreOrLessEquals(touch, epsilon: .01),
            );
            for (final corner in [
              touch.topLeft + const Offset(.5, .5),
              touch.bottomRight - const Offset(.5, .5),
            ]) {
              expect(_hits(tester, target, corner), isTrue);
              expect(_hits(tester, find.byKey(_middle), corner), isFalse);
            }
          }
          for (final at in [
            island.centerLeft + const Offset(.5, 0),
            island.center,
            island.centerRight - const Offset(.5, 0),
          ]) {
            expect(_hits(tester, find.byKey(_middle), at), isTrue);
          }
          expect(tester.takeException(), isNull);
          await endTop(tester);
        }
      });
    }
  }

  testWidgets('menu, search and island each answer their own tap', (
    tester,
  ) async {
    await pumpTop(tester);
    await tester.tapAt(const Offset(201, 92));
    await topFrames(tester, 8);
    expect(find.text('LAST TRIP'), findsOneWidget);
    // The 48 x 48 touch area's top-left corner around the 39.3 pt button.
    await tester.tapAt(const Offset(12.5, 72.5));
    await topFrames(tester, 6);
    expect(find.byKey(const ValueKey('driver-side-menu')), findsOneWidget);
    await endTop(tester);
  });

  for (final (size, top) in const [
    (Size(393, 852), 59.0),
    (Size(402, 874), 62.0),
    (Size(375, 667), 20.0),
    (Size(412, 915), 24.0),
  ]) {
    testWidgets('no black behind the time, status text dark: inset $top', (
      tester,
    ) async {
      final (nav, session) = await pumpTop(tester, size: size, top: top);
      final map = find.byKey(const ValueKey('painted-map'));
      void home() {
        expect(find.byType(DriverOnlineStrip), findsNothing);
        expect(tester.getRect(map).top, 0);
        expect(tester.getRect(map).bottom, size.height);
        expect(tester.getRect(find.byKey(_island)).top, top + 14);
        expect(statusIcons(), Brightness.dark);
      }

      home();
      late ui.Image image;
      late ByteData bytes;
      await tester.runAsync(() async {
        image = await tester
            .renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('shot')),
            )
            .toImage();
        bytes = (await image.toByteData())!;
      });
      for (var y = 0; y < top; y++) {
        for (var x = 0; x < image.width; x += 5) {
          final at = (y * image.width + x) * 4;
          expect(bytes.getUint8(at), greaterThan(190), reason: '$x, $y');
        }
      }
      image.dispose();

      // Online: the same.
      session.setOnline(true);
      await topFrames(tester, 3);
      home();
      session.setOnline(false);
      await topFrames(tester, 3);

      // A dialog over Home leaves it so.
      final before = tester.getRect(map);
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const AlertDialog(title: Text('Question')),
      ).ignore();
      await topFrames(tester, 5);
      home();
      nav.currentState!.pop();
      await topFrames(tester, 5);

      // Another screen has no black strip either (owner 24 Dec): its own
      // colour up to the edge, dark text; Home's map is not resized under it,
      // and comes back as it was.
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Trip')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getRect(map).size, before.size);
      expect(tester.getRect(map).top, before.top);
      await topFrames(tester, 8);
      expect(find.byType(DriverOnlineStrip), findsNothing);
      expect(tester.getTopLeft(find.text('Trip')).dy, 0);
      expect(
        MediaQuery.paddingOf(tester.element(find.text('Trip'))).top,
        top,
        reason: 'the inset is given back to the page',
      );
      expect(statusIcons(), Brightness.dark);
      nav.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getTopLeft(find.text('Trip')).dy, 0);
      await topFrames(tester, 8);
      home();
      await endTop(tester);
    });
  }

  testWidgets('a full-height sheet over Home ends under the time', (
    tester,
  ) async {
    final (nav, _) = await pumpTop(tester);
    showModalBottomSheet<void>(
      context: nav.currentContext!,
      isScrollControlled: true,
      builder: (_) => const SizedBox(height: 2000, key: ValueKey('tall')),
    ).ignore();
    await topFrames(tester, 6);
    expect(tester.getTopLeft(find.byKey(const ValueKey('tall'))).dy, 62);
    await endTop(tester);
  });

  testWidgets('"Your position is old" takes the status bar in its colour', (
    tester,
  ) async {
    await pumpTop(tester);
    StalePositionWarning.instance.stale.value = true;
    addTearDown(() => StalePositionWarning.instance.stale.value = false);
    await topFrames(tester, 3);
    final banner = tester.getRect(
      find.byKey(const ValueKey('stale-position-banner')),
    );
    expect(banner.top, 0);
    expect(banner.height, greaterThanOrEqualTo(62 + 44));
    expect(tester.getRect(find.byKey(_island)).top, banner.bottom + 14);
    expect(statusIcons(), Brightness.dark);
    StalePositionWarning.instance.stale.value = false;
    await endTop(tester);
  });

  test('every text and mark on white has a contrast of 4.5 or more', () {
    const white = Color(0xFFFBFAF8);
    for (final color in [
      HomeIslandLook.ink,
      HomeIslandLook.icons,
      HomeIslandLook.grey,
      HomeIslandLook.green,
      HomeIslandLook.blue,
    ]) {
      expect(
        (white.computeLuminance() + .05) / (color.computeLuminance() + .05),
        greaterThanOrEqualTo(4.5),
        reason: '$color',
      );
    }
  });

  testWidgets('pictures: at rest, good, problem and the longest message', (
    tester,
  ) async {
    // The soft shadows, as on a phone.
    debugDisableShadows = false;
    await pumpTop(tester);
    Future<void> shot(String name) async {
      final screen = find.byKey(const ValueKey('shot'));
      if (topShots.isEmpty) {
        await expectLater(
          screen,
          matchesGoldenFile('home_top_shots/$name.png'),
        );
        return;
      }
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(screen)
            .toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$topShots/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shot('rest');
    for (final (name, message) in [
      (
        'good',
        const IslandMessage(title: 'Resa matchad', tone: IslandTone.success),
      ),
      ('problem', HomeIslandNotices.riderCancelled),
      ('longest', _longest()),
    ]) {
      IslandMessages.reset();
      await topFrames(tester, 50);
      await _show(tester, message);
      await shot(name);
    }
    debugDisableShadows = true;
    await endTop(tester);
  });
}
