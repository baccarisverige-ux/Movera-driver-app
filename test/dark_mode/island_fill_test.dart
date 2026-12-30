import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/destination_island.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/reservation_island_face.dart';
import 'package:movera/styles/movera_map_palette.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page_style.dart';

import '../design/design_pages_harness.dart';

/// TestFlight 123, owner (option B, 30 Dec): by night EVERY island face,
/// the offer pills and Home's round buttons take the ONE fill
/// MoveraTokens.islandFill; the thin brand-blue edge (1.5 px) only where
/// an edge was already (the offer pills' ring); an edge of another kind
/// keeps its kind in its dark token colour (the 0.5 px grey edge and the
/// trip island's contour: MoveraTokens.line). Words light, pill icons light
/// blue. By day exactly as before. DARK_SHOTS=(a folder) writes one
/// light | dark picture per kind.
void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  setUpAll(() async {
    await loadDesignFonts();
    // The island's words fall back to Roboto in a test: draw it with Inter
    // (pictures only; the checks read colours and widths).
    final roboto = FontLoader('Roboto');
    for (final w in ['400', '500', '600', '700']) {
      final file = File('assets/fonts/inter/Inter-$w.ttf');
      if (file.existsSync()) {
        roboto.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await roboto.load();
  });

  const lightFill = Color(0xFFFFFFFF);
  const darkFill = Color(0xFF1C242C);

  /// The same piece by day (left) and by night (right).
  Future<GlobalKey> pumpBoth(
    WidgetTester t,
    String name,
    Widget Function() piece, {
    double width = 520,
    double height = 90,
  }) async {
    t.view.physicalSize = Size(width, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Widget side(ThemeData theme, Color ground, String which) => Expanded(
      child: Theme(
        data: theme,
        child: ColoredBox(
          key: ValueKey<String>('side-$which'),
          color: ground,
          child: Center(child: piece()),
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
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 700));
    }
    if (shots != null) {
      final render =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/island-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    return key;
  }

  Finder on(String which, Finder f) => find.descendant(
    of: find.byKey(ValueKey<String>('side-$which')),
    matching: f,
  );

  BoxDecoration surface(WidgetTester t, String which) =>
      t
              .widget<DecoratedBox>(
                find
                    .descendant(
                      of: on(which, find.byType(HomeTopSurface)),
                      matching: find.byType(DecoratedBox),
                    )
                    .first,
              )
              .decoration
          as BoxDecoration;

  void expectSurface(WidgetTester t) {
    final day = surface(t, 'day');
    final night = surface(t, 'night');
    expect(day.color, lightFill, reason: 'day: today white');
    expect(night.color, darkFill, reason: 'night: the one fill');
    expect(MoveraTokens.dark.islandFill, darkFill);
    expect(MoveraTokens.light.islandFill, lightFill);
    // The thin grey edge: the same kind (0.5) in its dark colour.
    final dayEdge = (day.border! as Border).top;
    final nightEdge = (night.border! as Border).top;
    expect(dayEdge.width, .5);
    expect(dayEdge.color, HomeIslandLook.edge);
    expect(nightEdge.width, .5);
    expect(nightEdge.color, MoveraTokens.dark.line);
  }

  IslandRingPainter? ring(WidgetTester t, String which) {
    for (final paint in t.widgetList<CustomPaint>(
      on(which, find.byType(CustomPaint)),
    )) {
      final painter = paint.foregroundPainter;
      if (painter is IslandRingPainter) return painter;
    }
    return null;
  }

  Color? iconColour(WidgetTester t, String which, String key) {
    final svg = t.widget<SvgPicture>(on(which, find.byKey(ValueKey(key))));
    return svg.colorFilter == null ? null : _filterColour(svg.colorFilter!);
  }

  Color? wordsColour(WidgetTester t, String which, String key) =>
      (t
                  .widget<RichText>(
                    find.descendant(
                      of: on(which, find.byKey(ValueKey(key))),
                      matching: find.byType(RichText),
                    ),
                  )
                  .text
              as TextSpan)
          .children!
          .first
          .style!
          .color;

  Widget island(Widget face, {bool offers = false, bool exclusive = false}) =>
      HomeIslandShell(
        width: 240,
        offers: offers,
        exclusive: exclusive,
        touch: (child) => child,
        child: face,
      );

  testWidgets('radar offers pill: the one fill, 2 px ring by day, 1.5 by '
      'night, light words, light-blue icon', (t) async {
    await pumpBoth(
      t,
      'pill-radar',
      () => island(const DigitalRadarOffersFace(count: 1), offers: true),
    );
    expectSurface(t);
    expect(ring(t, 'day')!.width, 2);
    expect(ring(t, 'night')!.width, 1.5);
    expect(ring(t, 'day')!.ring, HomeIslandShell.offerRing);
    expect(ring(t, 'night')!.ring, HomeIslandShell.offerRing);
    expect(
      iconColour(t, 'day', 'island-radar-offers-icon'),
      DigitalRadarOffersFace.sign,
    );
    expect(
      iconColour(t, 'night', 'island-radar-offers-icon'),
      MoveraTokens.dark.islandBlue,
    );
    expect(wordsColour(t, 'day', 'island-radar-offers'), HomeIslandLook.ink);
    expect(
      wordsColour(t, 'night', 'island-radar-offers'),
      MoveraTokens.dark.text,
    );
  });

  testWidgets('Exclusive pill: the same', (t) async {
    await pumpBoth(
      t,
      'pill-exclusive',
      () =>
          island(const DigitalExclusiveFace(pickupMinutes: 1), exclusive: true),
    );
    expectSurface(t);
    expect(ring(t, 'day')!.width, 2);
    expect(ring(t, 'night')!.width, 1.5);
    expect(
      iconColour(t, 'day', 'island-exclusive-icon'),
      DigitalExclusiveFace.tick,
    );
    expect(
      iconColour(t, 'night', 'island-exclusive-icon'),
      MoveraTokens.dark.islandBlue,
    );
    expect(wordsColour(t, 'night', 'island-exclusive'), MoveraTokens.dark.text);
  });

  testWidgets('reservation pill: the one fill, no ring (none today), '
      'light-blue icon by night', (t) async {
    await pumpBoth(
      t,
      'pill-reservation',
      () => island(const DigitalReservationFace(when: 'Tonight 21:00')),
    );
    expectSurface(t);
    expect(ring(t, 'day'), isNull);
    expect(ring(t, 'night'), isNull, reason: 'no edge added');
  });

  testWidgets('the money island (LAST TRIP): the one fill, LAST TRIP '
      'readable by night', (t) async {
    await pumpBoth(
      t,
      'money-last-trip',
      () => island(
        const IslandMoneyFace(
          label: 'LAST TRIP',
          value: '100,06 €',
          unit: '€',
          islandWidth: 240,
        ),
      ),
    );
    expectSurface(t);
    expect(ring(t, 'night'), isNull);
    final label = t.widget<Text>(on('night', find.text('LAST TRIP')));
    expect(label.style!.color, MoveraTokens.dark.textMuted);
    expect(MoveraTokens.dark.textMuted, const Color(0xFF8E939C));
  });

  testWidgets('destination island: the one fill', (t) async {
    await pumpBoth(
      t,
      'destination',
      () => island(
        const DigitalDestinationFace(place: 'Odenplan', eta: '12 min'),
      ),
    );
    expectSurface(t);
    expect(ring(t, 'night'), isNull);
  });

  testWidgets("Home's round buttons: the same fill and edge kind", (t) async {
    await pumpBoth(
      t,
      'round-buttons',
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HomeTopButton(onTap: () {}, child: const HomeMenuIcon()),
          HomeTopButton(
            onTap: () {},
            child: const Icon(Icons.search_rounded, size: 20),
          ),
        ],
      ),
    );
    expectSurface(t);
    expect(ring(t, 'night'), isNull);
  });

  testWidgets('the trip island: black by day as before, the one fill by '
      'night, its contour in the dark line colour', (t) async {
    await pumpBoth(
      t,
      'trip',
      () => DigitalIslandShell(
        width: 300,
        height: 50,
        calm: true,
        child: DigitalIslandParts.hiddenFace(label: 'LAST TRIP'),
      ),
      width: 700,
      height: 90,
    );
    BoxDecoration shell(String which, {bool fore = false}) {
      final box = t.widget<AnimatedContainer>(
        find
            .descendant(
              of: on(which, find.byType(DigitalIslandShell)),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (fore ? box.foregroundDecoration : box.decoration)!
          as BoxDecoration;
    }

    expect((shell('day').gradient! as LinearGradient).colors, const [
      Color(0xFF111316),
      DigitalIslandShell.screen,
    ]);
    expect((shell('night').gradient! as LinearGradient).colors, const [
      darkFill,
      darkFill,
    ]);
    expect(
      (shell('day', fore: true).border! as Border).top.color,
      Colors.white,
    );
    expect(
      (shell('night', fore: true).border! as Border).top.color,
      MoveraTokens.dark.line,
    );
  });
}

Color _filterColour(ColorFilter filter) {
  // ColorFilter.mode(colour, srcIn) prints as "ColorFilter.mode(Color(...),
  // BlendMode.srcIn)"; equality is the honest check.
  for (final c in [
    MoveraTokens.dark.islandBlue,
    DigitalRadarOffersFace.sign,
    DigitalExclusiveFace.tick,
    HomeIslandLook.icons,
    MoveraTokens.dark.text,
  ]) {
    if (filter == ColorFilter.mode(c, BlendMode.srcIn)) return c;
  }
  return const Color(0x00000000);
}
