// Owner 2026-12-23 (decision 318): every road state of the black part and
// every message of the grey space, in the three languages, on a small and a
// normal phone, with normal and large text. Whole words, one height, his
// own icons. With TOP_SHOTS a folder gets the pictures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/island/trip_island_controller.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/navigation_instruction_banner.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';

import '../large_text_walk/large_text_sweep.dart' show loadRealFonts;
import 'home_top_harness.dart' show topShots;

typedef _Road = ({String icon, String title, Widget island});

AdaptiveTripIsland _island({
  NavigationBanner? banner,
  String status = '',
  String? fault,
  String? arrival,
  bool arrived = false,
  ArrivalPointKind point = ArrivalPointKind.pickup,
  String address = 'Klockarvägen 37, 151 62 Södertälje, Sweden',
}) => AdaptiveTripIsland(
  banner: banner,
  status: status,
  navigationStatus: fault,
  address: address,
  arrival: arrival,
  arrived: arrived,
  pointKind: point,
  detail: '',
  eta: '2 min',
  progress: .4,
  waitingMessage: '',
  lastTripLabel: '',
  onRadar: () {},
  onMenu: () {},
  onSearch: () {},
  onHistory: () {},
  onRoute: () {},
  onSafety: () {},
  onWait: () {},
);

/// All 34 of the approved picture all-black.png, in its order.
List<_Road> _roads() {
  _Road turn(
    String icon,
    NavigationBannerSymbol symbol,
    double meters, {
    String? title,
    String? road,
    double? angle,
    String? exit,
  }) {
    final words = title ?? symbol.cueLabel();
    return (
      icon: icon,
      title: words,
      island: _island(
        banner: NavigationBanner(
          primary: words,
          instruction: words,
          distanceLabel: '',
          distanceMeters: meters,
          symbol: symbol,
          roadName: road,
          exitAngleDegrees: angle,
          exitNumber: exit,
        ),
      ),
    );
  }

  _Road round(String icon, double angle, String exit) => turn(
    'roundabout_$icon',
    NavigationBannerSymbol.roundabout,
    150,
    title: tr.navRoundaboutTakeExit(exit),
    angle: angle,
    exit: exit,
  );
  _Road fault(String icon, String text) =>
      (icon: icon, title: text, island: _island(fault: text));
  _Road way(String icon, String text, ArrivalPointKind point) =>
      (icon: icon, title: text, island: _island(status: text, point: point));
  _Road near(String icon, String label, ArrivalPointKind point) => (
    icon: icon,
    title: 'Klockarvägen 37',
    island: _island(arrival: label, point: point),
  );
  return [
    turn('turn_right', NavigationBannerSymbol.right, 300, road: 'Nygatan'),
    turn('turn_left', NavigationBannerSymbol.left, 300, road: 'Nygatan'),
    turn(
      'slight_right',
      NavigationBannerSymbol.slightRight,
      200,
      road: 'Storgatan',
    ),
    turn(
      'slight_left',
      NavigationBannerSymbol.slightLeft,
      200,
      road: 'Storgatan',
    ),
    turn('sharp_right', NavigationBannerSymbol.sharpRight, 80, road: 'Byvägen'),
    turn('sharp_left', NavigationBannerSymbol.sharpLeft, 80, road: 'Byvägen'),
    turn('straight', NavigationBannerSymbol.straight, 1200),
    turn('u_turn_left', NavigationBannerSymbol.uTurnLeft, 100),
    turn('u_turn_right', NavigationBannerSymbol.uTurnRight, 100),
    round('right', 90, '1'),
    round('slight_right', 45, '1'),
    round('straight', 0, '2'),
    round('slight_left', -45, '3'),
    round('left', -90, '3'),
    round('u_turn', 180, '4'),
    turn(
      'keep_right',
      NavigationBannerSymbol.keepRight,
      800,
      road: 'E4 Stockholm',
    ),
    turn(
      'keep_left',
      NavigationBannerSymbol.keepLeft,
      800,
      road: 'E20 Göteborg',
    ),
    turn('exit_right', NavigationBannerSymbol.exitRight, 600, road: 'Hallunda'),
    turn('exit_left', NavigationBannerSymbol.exitLeft, 600, road: 'Hallunda'),
    turn('merge', NavigationBannerSymbol.merge, 400, road: 'E4'),
    turn('toll', NavigationBannerSymbol.toll, 2000),
    turn('tunnel', NavigationBannerSymbol.tunnel, 1000),
    way('to_pickup', tr.headingToPickup, ArrivalPointKind.pickup),
    way('to_stop', tr.toNextStop, ArrivalPointKind.stop),
    way('to_dropoff', tr.toDropOff, ArrivalPointKind.destination),
    near('arrived_pickup', tr.pickup, ArrivalPointKind.pickup),
    near('arrived_stop', tr.stopNumber(1), ArrivalPointKind.stop),
    near('arrived_dropoff', tr.destination, ArrivalPointKind.destination),
    fault('no_location', tr.locationUpdatingEllipsis),
    fault('no_location', tr.preciseLocationOffShort),
    fault('rerouting', NavigationRouteStatus.updating.text),
    fault('rerouting', NavigationRouteStatus.recalculating.text),
    fault('warning', NavigationRouteStatus.unavailableRetry.text),
    fault('warning', NavigationRouteStatus.unavailableCheckLocation.text),
  ];
}

/// All 28 of the approved picture all-grey.png, in its order.
List<RideTopMessage> _messages() => [
  RideTopMessage.clock(tr.waitingBeforePickup, '−12:00', TripNews.tooEarly),
  RideTopMessage.clock(tr.waitingTime, '02:14', TripNews.waiting),
  RideTopMessage(tr.waitingForFirst('Anna'), TripNews.waiting, waiting: true),
  RideTopMessage(tr.g6AlertPaid, TripNews.paidWaiting),
  RideTopMessage.clock(tr.paidWaiting, '01:05', TripNews.paidWaiting),
  RideTopMessage.clock(tr.waitingAtStop, '03:20', TripNews.waitingAtStop),
  RideTopMessage(tr.g6AlertNoShow, TripNews.noShow),
  RideTopMessage(tr.tripStarted, TripNews.tripStarted),
  RideTopMessage(
    tr.arrivingInEtaMinTimeTime2(8, '22', '41'),
    TripNews.arrivalTime,
  ),
  RideTopMessage(tr.trafficAheadValueMin(4), TripNews.traffic),
  RideTopMessage(tr.tollAhead, TripNews.toll),
  RideTopMessage.lanes(const [
    RouteLane(indications: ['left'], valid: false),
    RouteLane(indications: ['straight'], valid: true),
    RouteLane(indications: ['straight'], valid: true),
    RouteLane(indications: ['right'], valid: false),
  ], 'straight'),
  RideTopMessage(tr.stopNext(tr.stopNumber(1)), TripNews.nextStop),
  RideTopMessage(tr.pickupOnLeftSide, TripNews.pickupLeft),
  RideTopMessage(tr.pickupOnRightSide, TripNews.pickupRight),
  RideTopMessage(tr.riderBags(2), TripNews.bags),
  RideTopMessage(tr.routeUpdated, TripNews.done),
  RideTopMessage(tr.gpsRestored, TripNews.locationBack),
  RideTopMessage(tr.pickupMovedIsland, TripNews.pickupMoved),
  RideTopMessage(tr.g7RouteAcceptedIsland, TripNews.routeAccepted),
  RideTopMessage(tr.g7RouteChanged, TripNews.routeChanged),
  RideTopMessage(tr.g7RouteRefusedIsland, TripNews.routeRefused),
  RideTopMessage(tr.g7RouteExpiredIsland, TripNews.unanswered),
  RideTopMessage(tr.g7RouteWithdrawnIsland, TripNews.routeChanged),
  RideTopMessage(tr.paymentSwitchedToCash('244 kr'), TripNews.cash),
  RideTopMessage(tr.paidByCardCollectNothing, TripNews.paid),
  RideTopMessage(tr.paidInAppCollectNothing, TripNews.paid),
  RideTopMessage(tr.nextTripSecuredNextTripFare('189 kr'), TripNews.nextTrip),
];

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  double width = 402,
  double text = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
  t.view
    ..physicalSize = Size(width, 700)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: KeyedSubtree(key: UniqueKey(), child: child),
        ),
      ),
    ),
  );
  await t.pump(const Duration(seconds: 1));
}

/// Nothing of [box]'s texts is cut, lost or outside of it.
void _expectWhole(WidgetTester t, Finder box, String reason) {
  final frame = t.getRect(box);
  for (final e
      in find.descendant(of: box, matching: find.byType(RichText)).evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    expect(p.didExceedMaxLines, isFalse, reason: '$reason: text is cut');
    final at = MatrixUtils.transformRect(
      p.getTransformTo(null),
      Offset.zero & p.size,
    );
    expect(at.top, greaterThanOrEqualTo(frame.top - .5), reason: reason);
    expect(at.bottom, lessThanOrEqualTo(frame.bottom + .5), reason: reason);
    expect(at.left, greaterThanOrEqualTo(frame.left - .5), reason: reason);
    expect(at.right, lessThanOrEqualTo(frame.right + .5), reason: reason);
  }
  expect(t.takeException(), isNull, reason: reason);
}

void main() {
  setUpAll(loadRealFonts);
  tearDown(DriverAppTexts.reset);

  final black = find.byKey(const ValueKey('ride-top-black'));
  final grey = find.byKey(const ValueKey('ride-top-grey'));

  test('every picture is there, in one folder, not oversized', () {
    final files = Directory(
      RideTopIcons.folder,
    ).listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toSet();
    for (final news in TripNews.values) {
      expect(files, contains('${RideTopIcons.news(news)}.png'));
    }
    for (final symbol in NavigationBannerSymbol.values) {
      if (RideTopIcons.maneuver(symbol) case final name?) {
        expect(files, contains('$name.png'));
      }
    }
    // Three slots of their own: a new drawing replaces one file.
    expect({
      for (final p in ArrivalPointKind.values) RideTopIcons.arrived(p),
    }, hasLength(3));
    for (final p in ArrivalPointKind.values) {
      expect(files, contains('${RideTopIcons.arrived(p)}.png'));
      expect(files, contains('${RideTopIcons.onTheWay(p)}.png'));
    }
  });

  for (final language in const ['en', 'sv', 'fr']) {
    for (final width in const [320.0, 402.0]) {
      for (final text in const [1.0, 1.3, 2.0, 3.12]) {
        testWidgets('$language, $width wide, text $text: all black and grey', (
          t,
        ) async {
          DriverAppTexts.language = language;
          final roads = _roads();
          expect(roads, hasLength(34));
          for (final road in roads) {
            await _pump(t, road.island, width: width, text: text);
            expect(t.getRect(black), Rect.fromLTWH(0, 0, width, 97));
            expect(
              find.byKey(ValueKey('ride-top-icon-${road.icon}')),
              findsOneWidget,
              reason: '${road.icon}: ${road.title}',
            );
            expect(find.text(road.title), findsOneWidget);
            _expectWhole(t, black, road.title);
            expect(grey, findsNothing, reason: 'no message: no grey');
          }
          final messages = _messages();
          expect(messages, hasLength(28));
          for (final m in messages) {
            await _pump(
              t,
              RideTopGrey(message: m, onClock: () {}),
              width: width,
              text: text,
            );
            _expectWhole(t, grey, m.text);
            final height = t.getSize(grey).height;
            if (text == 1) {
              expect(height, anyOf(40, 52), reason: m.text);
              if (width == 402 && language == 'sv' && m.text.length < 40) {
                expect(height, 40, reason: m.text);
              }
            }
            expect(height, inInclusiveRange(40, 100), reason: m.text);
          }
        });
      }
    }
  }

  testWidgets('right to left: the turn keeps its side, the words stay whole', (
    t,
  ) async {
    const address = 'شارع الملك عبد العزيز الطويل جدا 37, الرياض';
    await _pump(
      t,
      _island(arrival: 'Pickup', address: address),
      direction: TextDirection.rtl,
    );
    _expectWhole(t, black, 'arabic');
    expect(find.text('شارع الملك عبد العزيز الطويل جدا 37'), findsOneWidget);
    await _pump(t, _roads().first.island, direction: TextDirection.rtl);
    final flip = t.widget<Transform>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('ride-top-icon-turn_right')),
            matching: find.byType(Transform),
          )
          .first,
    );
    expect(flip.transform.storage[0], 1);
  });

  testWidgets('very long single words are drawn smaller, not cut', (t) async {
    for (final word in const [
      'Fortsätt på Nordvästersjökustartilleriflygspaningsvägen',
      'Continuez sur Avenue du Maréchal-de-Lattre-de-Tassigny',
    ]) {
      for (final width in const [320.0, 402.0]) {
        await _pump(
          t,
          _island(
            banner: NavigationBanner(
              primary: word,
              instruction: word,
              distanceLabel: '',
              distanceMeters: 1200,
            ),
          ),
          width: width,
        );
        _expectWhole(t, black, word);
      }
    }
  });

  testWidgets('a clockwise roundabout is mirrored towards its real exit', (
    t,
  ) async {
    for (final (angle, name) in [(-90.0, 'right'), (90.0, 'left')]) {
      await _pump(
        t,
        _island(
          banner: NavigationBanner(
            primary: 'Roundabout',
            distanceLabel: '',
            distanceMeters: 100,
            symbol: NavigationBannerSymbol.roundaboutClockwise,
            exitAngleDegrees: angle,
          ),
        ),
      );
      final icon = find.byKey(ValueKey('ride-top-icon-roundabout_$name'));
      final flip = t.widget<Transform>(
        find.ancestor(of: icon, matching: find.byType(Transform)).first,
      );
      expect(flip.transform.storage[0], -1);
    }
  });

  testWidgets('pictures beside the approved ones', (t) async {
    if (topShots.isEmpty) return;
    debugDisableShadows = false;
    DriverAppTexts.language = 'sv';
    Future<void> shoot(String name, List<Widget> cells, double h) async {
      final rows = (cells.length / 3).ceil();
      final size = Size(1290, 26 + rows * (h + 14));
      t.view
        ..physicalSize = size * 1.6
        ..devicePixelRatio = 1.6;
      addTearDown(t.view.reset);
      final page = MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto'),
        home: RepaintBoundary(
          key: const ValueKey('gallery'),
          child: Material(
            color: const Color(0xFFD9DBE0),
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Wrap(
                spacing: 16,
                runSpacing: 14,
                children: [
                  for (final cell in cells) SizedBox(width: 402, child: cell),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpWidget(page);
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate().toList()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump(const Duration(seconds: 1));
      await t.runAsync(() async {
        final image = await t
            .renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('gallery')),
            )
            .toImage(pixelRatio: 1.6);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$topShots/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shoot('built-all-black', [for (final r in _roads()) r.island], 97);
    await shoot('built-all-grey', [
      for (final m in _messages()) RideTopGrey(message: m, onClock: () {}),
    ], 52);
    debugDisableShadows = true;
  });
}
