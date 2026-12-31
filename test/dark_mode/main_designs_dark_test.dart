import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/components/island_waiting.dart';
import 'package:movera/styles/movera_map_palette.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page_style.dart';

import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';

/// Main's designs merged on 30 Dec (driver main 5da613e: New Year Go
/// button and islands), in both modes. Light: main's look exactly. Dark:
/// every island face takes the one island fill (MoveraTokens.islandFill),
/// words read; the fixed colours stay fixed and are named:
/// - HomeGoLook.onGreen 22C55E with its white outline ("ON", on the blue
///   button, the same in both modes: the button is not a surface);
/// - HomeGoLook.stopRed (the red stop button) and the white hand;
/// - NoticeLook.radarGreen 22C55E (the island's radar, 6.9:1 on the night
///   fill, 2.3:1 on white by day as main has it);
/// - NoticeLook.red / green (the reversed red and green islands, with white
///   words, as main has them; the red one is 3.08:1 in both modes, the
///   owner's New Year design, the same by night).
/// DARK_SHOTS=(a folder) writes one light | dark picture per kind.
void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  setUpAll(() async {
    await loadDesignFonts();
    final roboto = FontLoader('Roboto');
    for (final w in ['400', '500', '600', '700']) {
      final file = File('assets/fonts/inter/Inter-$w.ttf');
      roboto.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await roboto.load();
  });

  Future<void> pumpBoth(
    WidgetTester t,
    String name,
    Widget Function() piece, {
    double width = 820,
    double height = 110,
    Color? ground,
  }) async {
    t.view.physicalSize = Size(width, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Widget side(ThemeData theme, Color land, String which) => Expanded(
      child: Theme(
        data: theme,
        child: ColoredBox(
          key: ValueKey<String>('side-$which'),
          color: ground ?? land,
          // As on Home (inside a Scaffold): the theme's text style.
          child: Material(
            type: MaterialType.transparency,
            child: Center(child: piece()),
          ),
        ),
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: moveraLightTheme(),
        home: RepaintBoundary(
          key: key,
          child: Row(
            children: [
              side(moveraLightTheme(), MoveraMapPalette.land, 'day'),
              side(moveraDarkTheme(), MoveraMapPalette.nightLand, 'night'),
            ],
          ),
        ),
      ),
    );
    // The island's icons are pictures: loaded first, as main's picture
    // test does (test/new_year/ny_island_pictures_test.dart).
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate().toList()) {
        if ((e.widget as Image).image case final AssetImage image) {
          await precacheImage(image, e);
        }
      }
    });
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
    if (shots == null) return;
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/main-$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Finder on(String which, Finder f) => find.descendant(
    of: find.byKey(ValueKey<String>('side-$which')),
    matching: f,
  );

  Color? face(WidgetTester t, String which) =>
      (t
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: on(which, find.byType(HomeTopSurface)),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration)
          .color;

  group('Go button (New Year designs 21, 26, 29)', () {
    testWidgets('"ON": green 22C55E with a white outline, the same in both '
        'modes (fixed, on the blue button)', (t) async {
      await pumpBoth(
        t,
        'go-on',
        () =>
            const HomeGoButton(face: HomeGoStatus('ON', on: true), light: true),
        width: 320,
        height: 160,
      );
      for (final which in ['day', 'night']) {
        final word = t.widget<Text>(
          on(which, find.byKey(const ValueKey<String>('home-go-status'))),
        );
        expect(word.style!.color, HomeGoLook.onGreen);
        expect(HomeGoLook.onGreen, const Color(0xFF22C55E));
        final outline =
            t
                    .widget<RichText>(
                      on(
                        which,
                        find.byKey(
                          const ValueKey<String>('home-go-status-outline'),
                        ),
                      ),
                    )
                    .text
                as TextSpan;
        expect(outline.style!.foreground!.color, Colors.white);
        final disc =
            t
                    .widget<DecoratedBox>(
                      on(
                        which,
                        find.byKey(const ValueKey<String>('home-go-blue')),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        expect(disc.color, HomeGoLook.blue);
      }
    });

    testWidgets('"OFF" with the hand: the red stop button, fixed in both '
        'modes', (t) async {
      await pumpBoth(
        t,
        'go-off',
        () => const HomeGoButton(
          face: HomeGoStatus('OFF', hand: true),
          light: true,
        ),
        width: 320,
        height: 160,
      );
      for (final which in ['day', 'night']) {
        final disc =
            t
                    .widget<DecoratedBox>(
                      on(
                        which,
                        find.byKey(const ValueKey<String>('home-go-blue')),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        expect(disc.color, HomeGoLook.stopRed);
      }
    });
  });

  /// Main's island faces (New Year designs 1 to 18), on the island.
  final faces = <String, IslandMessage>{
    'online': HomeIslandNotices.online,
    'offline': HomeIslandNotices.offline,
    'accepting': HomeIslandNotices.accepting,
    'no-connection': HomeIslandNotices.noConnection,
    'exclusive': HomeIslandNotices.exclusiveRide,
    'reservation-accepted-at': HomeIslandNotices.reservationAcceptedAt('14:30'),
    'rider-cancelled-fee': HomeIslandNotices.riderCancelledWithFee(
      const Money(minorUnits: 450, currency: 'EUR'),
    ),
    'suspended': HomeIslandNotices.holdSuspended(() {}),
    'cash-on': HomeIslandNotices.cashOn,
    'document-expired': HomeIslandNotices.documentExpired('Permis'),
  };

  Widget notice(IslandMessage m) => Builder(
    builder: (context) {
      final width = NoticeLook.widthFor(context, m);
      return HomeIslandShell(
        width: width,
        offers: false,
        fill: NoticeLook.fillOf(m),
        touch: (island) => island,
        child: HomeFaceSwitcher(
          width: width,
          child: IslandNoticeFace(message: m),
        ),
      );
    },
  );

  for (final MapEntry(key: name, value: m) in faces.entries) {
    testWidgets('island "$name": the one night fill (or its fixed tone '
        'fill), the words read in both modes', (t) async {
      await pumpBoth(t, 'island-$name', () => notice(m));
      final tone = NoticeLook.fillOf(m);
      for (final (which, fill) in [
        ('day', tone ?? MoveraTokens.light.islandFill),
        ('night', tone ?? MoveraTokens.dark.islandFill),
      ]) {
        expect(face(t, which), fill, reason: '$which fill');
      }
      final issues = await contrastIssuesInBothModes(
        t,
        (_) => Center(child: notice(m)),
        light: moveraLightTheme(),
        dark: moveraDarkTheme(),
        settle: (t) => t.pump(const Duration(seconds: 2)),
      );
      // Allowed in dark only what is the same in light (a fixed tone
      // island: main's reversed red NoticeLook.red FF5A4E with white words,
      // 3.08:1 in both modes, New Year designs 11, 12, 18).
      bool sameByDay(ContrastIssue d) => issues.any(
        (l) =>
            l.mode == ThemeMode.light &&
            l.text == d.text &&
            l.ink == d.ink &&
            l.under == d.under,
      );
      final dark = [
        for (final i in issues)
          if (i.mode == ThemeMode.dark && !(tone != null && sameByDay(i))) i,
      ];
      expect(dark, isEmpty, reason: dark.join('\n'));
    });
  }

  testWidgets('the searching island (the radar, NoticeLook.radarGreen): the '
      'night fill, the radar green fixed', (t) async {
    await pumpBoth(t, 'island-searching', () {
      return Builder(
        builder: (context) {
          final width = DigitalWaitingFace.widthFor(
            context,
            'Finding trips',
            dots: true,
          );
          return HomeIslandShell(
            width: width,
            offers: false,
            touch: (island) => island,
            child: HomeFaceSwitcher(
              width: width,
              child: const DigitalWaitingFace.finding(),
            ),
          );
        },
      );
    });
    expect(NoticeLook.radarGreen, const Color(0xFF22C55E));
    for (final (which, fill) in [
      ('day', MoveraTokens.light.islandFill),
      ('night', MoveraTokens.dark.islandFill),
    ]) {
      expect(face(t, which), fill);
      expect(on(which, find.byType(IslandRadarIcon)), findsOneWidget);
    }
  });
}
