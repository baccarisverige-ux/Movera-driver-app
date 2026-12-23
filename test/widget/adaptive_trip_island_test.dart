import 'dart:io';

import 'package:movera/presentation/driver/accept%20ride/island_waiting_motion.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/navigation_instruction_banner.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';
import 'package:movera/core/island/trip_island_controller.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';

import '../../integration_test/trip_options_way.dart';

Widget surface({
  int? seconds,
  bool waitingAtStop = false,
  VoidCallback? route,
  String waitingMessage = 'Waiting for Angelica',
  double width = 320,
  double textScale = 1,
  String? fontFamily,
  String? arrival,
  bool arrived = false,
  NavigationBanner? banner,
  double progress = .4,
  bool radarVisible = false,
  VoidCallback? radar,
  VoidCallback? menu,
  VoidCallback? search,
}) => MaterialApp(
  theme: ThemeData(fontFamily: fontFamily),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: RepaintBoundary(
      key: const ValueKey('island-visual-proof'),
      child: SizedBox(
        width: width,
        height: 220,
        child: AdaptiveTripIsland(
          banner:
              banner ??
              const NavigationBanner(
                primary: 'Roundabout, exit 3',
                distanceLabel: '150 m',
                symbol: NavigationBannerSymbol.roundabout,
                roadName: 'Sveavägen',
              ),
          status: 'To pickup',
          address: 'Sveavägen 20',
          detail: 'Picking up Angelica',
          eta: '2 min',
          arrival: arrival,
          arrived: arrived,
          progress: progress,
          waitingSeconds: seconds,
          waitingAtStop: waitingAtStop,
          waitingMessage: waitingMessage,
          lastTripLabel: '120 kr',
          radarVisible: radarVisible,
          onRadar: radar ?? () {},
          onMenu: menu ?? () {},
          onSearch: search ?? () {},
          onHistory: () {},
          onRoute: route ?? () {},
          onSafety: () {},
          onWait: () {},
        ),
      ),
    ),
  ),
);

final _black = find.byKey(const ValueKey('ride-top-black'));
final _grey = find.byKey(const ValueKey('ride-top-grey'));

/// The small line above the title ("180 m").
String? _above(WidgetTester tester) {
  final line = find.byKey(const ValueKey('ride-top-above'));
  return line.evaluate().isEmpty ? null : tester.widget<Text>(line).data;
}

/// Decision 318: no touch on the black does anything, wherever it falls.
Future<void> _touchBlackEverywhere(WidgetTester tester) async {
  final box = tester.getRect(_black);
  for (final x in [.08, .3, .5, .7, .95]) {
    for (final y in [.1, .5, .95]) {
      final at = box.topLeft + Offset(box.width * x, box.height * y);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.longPressAt(at);
      await tester.pump(const Duration(milliseconds: 60));
    }
  }
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byKey(const ValueKey('trip-default-island')), findsNothing);
  expect(find.byType(DigitalIslandShell), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
}

void main() {
  _islandFeatures();
  testWidgets('Record rendered guidance and alternating waiting views', (
    tester,
  ) async {
    String? font;
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final file = File(
        '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      );
      if (file.existsSync()) {
        final loader = FontLoader('IslandProof')
          ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        await loader.load();
        font = 'IslandProof';
      }
    }
    Future<void> capture(String name) async {
      await tester.pump();
      // Every frame, also while the grey space opens: one height, the whole
      // width.
      expect(tester.getSize(_black), const Size(320, RideTop.blackHeight));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('island-visual-proof')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/test-evidence/island-$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    final stages = <String, NavigationBanner>{
      '01-pickup': const NavigationBanner(
        primary: 'Toward pickup · 450 m',
        distanceLabel: '',
        symbol: NavigationBannerSymbol.arrive,
      ),
      '02-straight': const NavigationBanner(
        primary: 'Continue ahead · 800 m',
        distanceLabel: '',
        symbol: NavigationBannerSymbol.straight,
      ),
      '03-right': const NavigationBanner(
        primary: 'Turn right · 180 m',
        distanceLabel: '',
        roadName: 'Sveavägen',
        symbol: NavigationBannerSymbol.right,
      ),
      '04-roundabout': const NavigationBanner(
        primary: 'Take 2nd exit',
        distanceLabel: 'Roundabout · 50 m',
        exitNumber: '2',
        exitAngleDegrees: 90,
        symbol: NavigationBannerSymbol.roundabout,
      ),
      '08-trip-started': const NavigationBanner(
        primary: 'Taking Angelica to destination',
        distanceLabel: '',
        symbol: NavigationBannerSymbol.arrive,
      ),
      '09-dropoff': const NavigationBanner(
        primary: 'Keep left · 300 m',
        distanceLabel: '',
        roadName: 'E4 toward Stockholm',
        symbol: NavigationBannerSymbol.slightLeft,
      ),
      '10-stop': const NavigationBanner(
        primary: 'Arriving at stop · 100 m',
        distanceLabel: '',
        symbol: NavigationBannerSymbol.arrive,
      ),
    };
    for (final entry in stages.entries) {
      await tester.pumpWidget(surface(fontFamily: font, banner: entry.value));
      await tester.pump(const Duration(seconds: 1));
      await capture(entry.key);
    }
    await tester.pumpWidget(
      surface(
        fontFamily: font,
        arrival: 'Pickup',
        banner: const NavigationBanner(
          primary: 'Pickup',
          distanceLabel: '',
          symbol: NavigationBannerSymbol.arrive,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await capture('05-arrival-pickup');
    await tester.pumpWidget(surface(seconds: 155, fontFamily: font));
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 33));
      await capture('motion-${frame.toString().padLeft(3, '0')}');
    }
    await capture('06-timer');
    await tester.pumpWidget(surface(seconds: 156, fontFamily: font));
    await tester.pump();
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 33));
      await capture('waiting-motion-${frame.toString().padLeft(3, '0')}');
    }
    for (
      var tick = 0;
      tick < 50 &&
          find.byKey(const ValueKey('island-waiting-name')).evaluate().isEmpty;
      tick++
    ) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Waiting for Angelica'), findsOneWidget);
    await capture('07-rider-message');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      surface(
        seconds: 155,
        fontFamily: font,
        waitingMessage: 'Waiting at stop 2',
        waitingAtStop: true,
      ),
    );
    await capture('10b-stop-timer');
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(seconds: 1));
    await capture('10c-stop-message');
    await tester.pumpWidget(
      surface(
        fontFamily: font,
        arrival: 'Destination',
        banner: const NavigationBanner(
          primary: 'Destination',
          distanceLabel: '',
          symbol: NavigationBannerSymbol.arrive,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 800));
    await capture('11-arrival-destination');
    // Decision 318: the touch that showed the Home island does nothing.
    await _touchBlackEverywhere(tester);
    expect(find.text('Arriving soon'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Route instructions stand in the black part, the distance once', (
    tester,
  ) async {
    await tester.pumpWidget(
      surface(
        banner: const NavigationBanner(
          primary: 'Turn right in 180 m',
          distanceLabel: '180 m',
          roadName: 'Sveavägen',
          symbol: NavigationBannerSymbol.right,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(_black), const Size(320, RideTop.blackHeight));
    // The distance is shown once, above; the instruction without it.
    expect(find.text('Turn right'), findsOneWidget);
    expect(find.text('Sveavägen'), findsOneWidget);
    expect(_above(tester), '180 m');
    expect(_grey, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('No radar button on the ride top; a long press opens nothing', (
    tester,
  ) async {
    var radar = 0;
    await tester.pumpWidget(surface(radarVisible: true, radar: () => radar++));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('trip-guidance-island')), findsOneWidget);
    // driver-u190: a radar button would draw the tools' radar icon.
    expect(find.byIcon(Icons.radar_rounded), findsNothing);
    expect(find.byTooltip('Turn Exclusive offers on'), findsNothing);
    await tester.longPress(_black);
    await tester.pumpAndSettle();
    expect(find.text('Turn Exclusive offers on'), findsNothing);
    openIslandTools(tester);
    await tester.pumpAndSettle();
    // While driving a rider only Exclusive offers come (Q18).
    await tester.tap(find.text('Turn Exclusive offers on'));
    await tester.pumpAndSettle();
    expect(radar, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
  testWidgets('Large number is the distance to the point, never the route', (
    tester,
  ) async {
    String? number() =>
        RegExp(r'[\d.,]+ k?m$').firstMatch(_above(tester) ?? '')?.group(0);

    Future<void> show({
      required NavigationBanner banner,
      String? arrival,
      bool arrived = false,
    }) async {
      await tester.pumpWidget(
        surface(banner: banner, arrival: arrival, arrived: arrived),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(const ValueKey('trip-guidance-island')),
        findsOneWidget,
      );
    }

    // Arriving soon: the distance to the pickup itself.
    await show(
      arrival: 'Pickup',
      banner: const NavigationBanner(
        primary: 'Pickup',
        distanceLabel: 'in 150 m',
        symbol: NavigationBannerSymbol.arrive,
      ),
    );
    expect(_above(tester), 'Arriving soon · 150 m');
    // At the pickup, waiting there, or no distance known: no number.
    await show(
      arrival: 'Pickup',
      arrived: true,
      banner: const NavigationBanner(
        primary: 'Pickup ahead',
        distanceLabel: 'in 30 m',
        symbol: NavigationBannerSymbol.arrive,
      ),
    );
    expect(find.text('Arriving'), findsOneWidget);
    expect(number(), isNull);
    await show(
      banner: const NavigationBanner(
        primary: 'Pickup',
        distanceLabel: 'Waiting for rider',
        symbol: NavigationBannerSymbol.arrive,
      ),
    );
    expect(number(), isNull);
    await show(
      banner: const NavigationBanner(
        primary: 'Navigate to pickup',
        distanceLabel: 'Route updating…',
      ),
    );
    expect(number(), isNull);
    // A turn: the distance to the turn.
    await show(
      banner: const NavigationBanner(
        primary: 'Exit left in 700 m',
        distanceLabel: '700 m',
        symbol: NavigationBannerSymbol.exitLeft,
      ),
    );
    expect(number(), '700 m');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Pure black and one grey: straight, no border, no light line', (
    tester,
  ) async {
    for (final (island, open) in [
      (surface(), false),
      (
        surface(
          banner: const NavigationBanner(
            primary: 'Turn right',
            distanceLabel: '',
            status: 'Recalculating route…',
          ),
        ),
        false,
      ),
      (surface(seconds: 125), true),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(island);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(_black), const Rect.fromLTWH(0, 0, 320, 97));
      final decorations = [
        for (final box in tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(AdaptiveTripIsland),
            matching: find.byType(DecoratedBox),
          ),
        ))
          box.decoration as BoxDecoration,
      ];
      for (final d in decorations) {
        expect(d.border, isNull);
        expect(d.borderRadius, isNull);
        expect(d.gradient, isNull);
        expect(d.image, isNull);
        for (final s in d.boxShadow ?? const <BoxShadow>[]) {
          expect(s.color.withValues(alpha: 1), Colors.black);
        }
      }
      expect(
        [for (final d in decorations) ?d.color],
        [if (open) const Color(0xFF3A3E45), const Color(0xFF000000)],
      );
      expect(_grey, open ? findsOneWidget : findsNothing);
      if (open) {
        expect(tester.getRect(_grey), const Rect.fromLTWH(0, 97, 320, 40));
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
  testWidgets('Same size: only the text changes, no morph', (tester) async {
    const right = NavigationBanner(
      primary: 'Turn right in 180 m',
      distanceLabel: '180 m',
      roadName: 'Sveavägen',
      symbol: NavigationBannerSymbol.right,
    );
    const left = NavigationBanner(
      primary: 'Turn left in 90 m',
      distanceLabel: '90 m',
      roadName: 'Kungsgatan',
      symbol: NavigationBannerSymbol.left,
    );
    await tester.pumpWidget(surface(banner: right));
    await tester.pump(const Duration(seconds: 1));
    final size = tester.getSize(_black);
    await tester.pumpWidget(surface(banner: left));
    await tester.pump();
    // The new text is there at once; the old one is gone, not fading.
    expect(find.text('Turn left'), findsOneWidget);
    expect(find.text('Turn right'), findsNothing);
    expect(tester.getSize(_black), size);
    for (final frame in [16, 100, 250]) {
      await tester.pump(Duration(milliseconds: frame));
      expect(tester.getSize(_black), size);
      expect(find.text('Turn right'), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  for (final width in const [320.0, 390.0]) {
    testWidgets('No Menu, Search or route touch is left on the black at '
        '$width wide, text 130 %', (tester) async {
      var touched = 0;
      await tester.pumpWidget(
        surface(
          width: width,
          textScale: 1.3,
          menu: () => touched++,
          search: () => touched++,
          route: () => touched++,
          radar: () => touched++,
          radarVisible: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await _touchBlackEverywhere(tester);
      expect(touched, 0);
      expect(find.byTooltip('Menu'), findsNothing);
      expect(find.byTooltip('Trip route and options'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('Nothing on the black is a button for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final seconds in [null, 125]) {
      await tester.pumpWidget(surface(seconds: seconds));
      await tester.pump(const Duration(milliseconds: 900));
      var read = 0, buttons = 0;
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        final at = MatrixUtils.transformRect(
          node.transform ?? Matrix4.identity(),
          node.rect,
        );
        if (data.label.contains('Roundabout')) read++;
        if (data.flagsCollection.isButton ||
            data.hasAction(SemanticsAction.tap) ||
            data.hasAction(SemanticsAction.longPress)) {
          buttons++;
          expect(data.label, 'Waiting time, 02:05');
          expect(at.height, 40);
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      expect(read, 1);
      // Only the waiting clock in the grey space.
      expect(buttons, seconds == null ? 0 : 1);
    }
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
  testWidgets('The ride check pill keeps its place under the clock', (
    tester,
  ) async {
    late double top;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(top: 47)),
        child: Builder(
          builder: (context) {
            top = AdaptiveTripIsland.islandTop(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(top, 43);
  });
  testWidgets('One line of grey is 40 high, the black 97', (tester) async {
    await tester.pumpWidget(surface(width: 375));
    expect(tester.getSize(_black), const Size(375, 97));
    await tester.pumpWidget(surface(width: 375, seconds: 155));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(_black), const Size(375, 97));
    expect(tester.getSize(_grey), const Size(375, 40));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Waiting digit ticks keep geometry stable and stop message is distinct',
    (tester) async {
      await tester.pumpWidget(
        surface(seconds: 9, waitingMessage: 'Waiting at stop 2'),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final size = tester.getSize(_grey);
      await tester.pumpWidget(
        surface(seconds: 10, waitingMessage: 'Waiting at stop 2'),
      );
      expect(tester.getSize(_grey), size);
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Waiting at stop 2'), findsOneWidget);
      expect(find.text('Waiting for Angelica'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Long waiting names and larger text fit narrow screens', (
    tester,
  ) async {
    await tester.pumpWidget(
      surface(
        seconds: 125,
        width: 280,
        textScale: 1.6,
        waitingMessage: 'Waiting for Angelica Alexandra',
      ),
    );
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(_grey).width, 280);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('One maneuver is shown and a touch leaves it there', (
    tester,
  ) async {
    var route = 0;
    await tester.pumpWidget(surface(route: () => route++));
    expect(find.text('Roundabout, exit 3'), findsOneWidget);
    // Swedish roundabout: counterclockwise; exit 3 leaves to the left.
    expect(
      find.byKey(const ValueKey('ride-top-icon-roundabout_left')),
      findsOneWidget,
    );
    expect(find.text('Sveavägen 20'), findsNothing);
    expect(find.text('To pickup'), findsNothing);
    expect(find.text('Sveavägen'), findsOneWidget);
    await _touchBlackEverywhere(tester);
    expect(route, 0);
    expect(find.byKey(const ValueKey('trip-guidance-island')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Waiting alternates timer and rider name, then disposes timers', (
    tester,
  ) async {
    await tester.pumpWidget(surface(seconds: 125));
    expect(
      find.byWidgetPredicate(
        (w) => w is IslandRollingClock && w.text == '02:05',
      ),
      findsOneWidget,
    );
    expect(find.text('Waiting for Angelica'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Waiting for Angelica'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is IslandRollingClock && w.text == '02:05',
      ),
      findsNothing,
    );
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(
      find.byWidgetPredicate(
        (w) => w is IslandRollingClock && w.text == '02:05',
      ),
      findsOneWidget,
    );
    expect(find.text('Waiting for Angelica'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    expect(tester.takeException(), isNull);
  });
}

Widget _trip(
  NavigationBanner banner, {
  String? arrival,
  bool arrived = false,
  ArrivalPointKind? point,
  ValueNotifier<double>? sheet,
}) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 400,
      height: 220,
      child: AdaptiveTripIsland(
        banner: banner,
        status: 'To pickup',
        address: 'Kungsgatan 42, Stockholm',
        detail: '',
        eta: '1 min',
        arrival: arrival,
        arrived: arrived,
        pointKind: point,
        progress: .9,
        waitingMessage: 'Waiting for Angelica',
        lastTripLabel: '120 kr',
        sheetPosition: sheet,
        sheetRaisedAt: .5,
        onRadar: () {},
        onMenu: () {},
        onSearch: () {},
        onHistory: () {},
        onRoute: () {},
        onSafety: () {},
        onWait: () {},
      ),
    ),
  ),
);

void _islandFeatures() {
  testWidgets('arriving: a picture of its own for each point', (tester) async {
    for (final (label, word, point, picture) in [
      ('Pickup', '', ArrivalPointKind.pickup, 'pickup'),
      ('Stop 2', ' · Stop 2', ArrivalPointKind.stop, 'stop'),
      ('Destination', '', ArrivalPointKind.destination, 'dropoff'),
    ]) {
      await tester.pumpWidget(
        _trip(
          NavigationBanner(
            primary: label,
            distanceLabel: 'in 150 m',
            symbol: NavigationBannerSymbol.arrive,
          ),
          arrival: label,
          point: point,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(ValueKey('ride-top-icon-arrived_$picture')),
        findsOneWidget,
      );
      expect(_above(tester), 'Arriving soon$word · 150 m');
      expect(find.text('Kungsgatan 42'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('lane row shows the lanes to use', (tester) async {
    RouteLane lane(bool valid) =>
        RouteLane(indications: const ['straight'], valid: valid);
    await tester.pumpWidget(
      _trip(
        NavigationBanner(
          primary: 'Exit right in 400 m',
          distanceLabel: '400 m',
          symbol: NavigationBannerSymbol.exitRight,
          lanes: [lane(false), lane(false), lane(true), lane(true)],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('lane-2-use')), findsOneWidget);
    expect(find.byKey(const ValueKey('lane-3-use')), findsOneWidget);
    expect(find.byKey(const ValueKey('lane-0-other')), findsOneWidget);
    // The words are read out; the picture has only the arrows (318).
    expect(find.bySemanticsLabel('Use the 2 right lanes'), findsOneWidget);
    // After ~6 s the grey space closes.
    await tester.pump(TripStripController.laneTime);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_grey, findsNothing);
    expect(find.byKey(const ValueKey('lane-2-use')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a message opens and closes the grey space; it closes at once '
      'when arriving or when the sheet is up', (tester) async {
    double height() =>
        _grey.evaluate().isEmpty ? 0 : tester.getSize(_grey).height;
    NavigationBanner turn({bool toll = false}) => NavigationBanner(
      primary: 'Turn right in 300 m',
      distanceLabel: '300 m',
      symbol: NavigationBannerSymbol.right,
      toll: toll,
    );
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    final sheet = ValueNotifier<double>(0);
    await tester.pumpWidget(_trip(turn(), sheet: sheet));
    await settle();
    expect(height(), 0);
    // A message: open, 4 s, closed again.
    await tester.pumpWidget(_trip(turn(toll: true), sheet: sheet));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final opening = tester.getRect(
      find.ancestor(of: _grey, matching: find.byType(ClipRect)).first,
    );
    expect(opening.top, 97, reason: 'It comes out from under the black.');
    expect(opening.height, inExclusiveRange(0, 40));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Toll ahead'), findsOneWidget);
    expect(height(), 40);
    expect(tester.getSize(_black).height, 97);
    await tester.pump(const Duration(milliseconds: 3700));
    await settle();
    expect(height(), 0);
    // The sheet up: the message goes.
    await tester.pumpWidget(_trip(turn(), sheet: sheet));
    await tester.pumpWidget(_trip(turn(toll: true), sheet: sheet));
    await settle();
    expect(height(), 40);
    sheet.value = .9;
    await settle();
    expect(height(), 0);
    sheet.value = 0;
    await settle();
    expect(height(), 0);
    // Arriving at the pickup: no road message.
    await tester.pumpWidget(
      _trip(
        const NavigationBanner(
          primary: 'Pickup',
          distanceLabel: 'in 40 m',
          symbol: NavigationBannerSymbol.arrive,
          toll: true,
        ),
        arrival: 'Pickup',
        sheet: sheet,
      ),
    );
    await settle();
    expect(height(), 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
