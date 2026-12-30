// New Year design, designs 1 to 18 (owner 29 Dec 2026, Rules
// plan/NEW-YEAR-DESIGN.md): the white island's messages and money faces.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/components/island_waiting.dart';

/// Loads Inter (the pictures' font) as the test's default font.
Future<void> loadInter(WidgetTester tester) => tester.runAsync(() async {
  final inter = FontLoader('Roboto');
  for (final w in ['400', '500', '600', '700']) {
    final bytes = File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync();
    inter.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await inter.load();
  final icons = File(
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
    'material_fonts/MaterialIcons-Regular.otf',
  ).readAsBytesSync();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.sublistView(icons)))).load();
});

Future<void> _pump(
  WidgetTester tester,
  Widget Function() build, {
  String lang = 'fr',
}) async {
  DriverAppTexts.language = lang;
  addTearDown(() => DriverAppTexts.language = 'en');
  await loadInter(tester);
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = const Size(402, 120) * 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFF2F2F2),
        body: Center(child: build()),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

/// The island as Home draws it, at its design width.
class _Island extends StatelessWidget {
  const _Island(this.message);
  final IslandMessage message;

  @override
  Widget build(BuildContext context) {
    final width = NoticeLook.widthFor(context, message);
    return RepaintBoundary(
      key: const ValueKey<String>('shot'),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: HomeIslandShell(
          width: width,
          offers: false,
          fill: NoticeLook.fillOf(message),
          touch: (island) => island,
          child: HomeFaceSwitcher(
            width: width,
            child: IslandNoticeFace(
              key: const ValueKey<String>('face'),
              message: message,
            ),
          ),
        ),
      ),
    );
  }
}

double _islandWidth(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey<String>('home-island'))).width;

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  group('designs 2 to 18: the looks of the messages', () {
    test('every look and colour as the designs say', () {
      expect(HomeIslandNotices.online.underline, 0xFF17A25B);
      expect(HomeIslandNotices.offline.underline, 0xFFEF4444);
      expect(HomeIslandNotices.offline.iconColor, 0xFFEF4444);
      expect(HomeIslandNotices.newReservation.underline, 0xFF2A69ED);
      for (final m in [
        HomeIslandNotices.accepting,
        HomeIslandNotices.matching,
        HomeIslandNotices.reservationMatching,
      ]) {
        expect(m.look, IslandLook.accepting);
      }
      expect(HomeIslandNotices.matched.look, IslandLook.accepted);
      expect(HomeIslandNotices.takenByOther.look, IslandLook.kept);
      expect(HomeIslandNotices.takenByOther.width, 238);
      final suspended = HomeIslandNotices.holdSuspended(() {});
      expect(suspended.look, IslandLook.reversedRed);
      expect(suspended.width, 250);
      expect(suspended.semiBold, isTrue);
      final inactive = HomeIslandNotices.holdNotActive(() {});
      expect(inactive.look, IslandLook.reversedRed);
      expect(inactive.width, 250);
      expect(inactive.semiBold, isFalse);
      expect(
        HomeIslandNotices.reservationAcceptedAt('14:30').look,
        IslandLook.kept,
      );
      expect(
        HomeIslandNotices.documentExpired('Permis').look,
        IslandLook.reversedRed,
      );
      expect(HomeIslandNotices.lateReassigned(5).look, IslandLook.reversedRed);
      expect(
        HomeIslandNotices.leaveNow('14:30').look,
        IslandLook.reversedGreen,
      );
      expect(
        NoticeLook.fillOf(HomeIslandNotices.leaveNow('14:30')),
        const Color(0xFF17A25B),
      );
      expect(NoticeLook.fillOf(suspended), const Color(0xFFFF5A4E));
      // Design 18: everything else fitted, as today's words and icons.
      for (final m in [
        HomeIslandNotices.tripUnavailable,
        HomeIslandNotices.noConnection,
        HomeIslandNotices.accountOnHold,
        HomeIslandNotices.exclusiveRide,
        HomeIslandNotices.exclusiveReservation,
        HomeIslandNotices.reservationAccepted,
        HomeIslandNotices.reservationUnavailable,
        HomeIslandNotices.givenToBackup,
        HomeIslandNotices.restUntil('15:00'),
      ]) {
        expect(m.look, IslandLook.fitted, reason: m.title);
        expect(m.width, isNull, reason: m.title);
      }
    });

    test('the two shorter texts (design 18 exceptions)', () {
      for (final (lang, late, leave) in [
        ('fr', 'Réattribuée · 5 min de retard', 'Partez pour 14:30'),
        ('sv', 'Omtilldelad · 5 min sen', 'Åk till 14:30'),
        ('en', 'Reassigned · 5 min late', 'Leave for 14:30'),
      ]) {
        DriverAppTexts.language = lang;
        expect(HomeIslandNotices.lateReassigned(5).title, late);
        expect(HomeIslandNotices.leaveNow('14:30').title, leave);
      }
    });

    test('design 1: rider cancelled, the fee on its own line', () {
      DriverAppTexts.language = 'fr';
      final m = HomeIslandNotices.riderCancelledWithFee(
        const Money(minorUnits: 450, currency: 'EUR'),
      );
      expect(m.look, IslandLook.riderCancelled);
      expect(m.title, 'Le passager a annulé');
      expect(m.detail, startsWith('+4,50'));
      expect(m.forRide('x').detail, m.detail, reason: 'kept per ride');
      // No fee: one line, as before, with the owner's red icon.
      final none = HomeIslandNotices.riderCancelledWithFee(
        const Money(minorUnits: 0, currency: 'EUR'),
      );
      expect(none.detail, isNull);
      expect(none.title, contains(' · '));
      // On the trip: the words of today.
      final onTrip = HomeIslandNotices.riderCancelledWithFee(
        const Money(minorUnits: 450, currency: 'EUR'),
        onTrip: true,
      );
      expect(onTrip.look, IslandLook.fitted);
      expect(onTrip.detail, isNull);
    });
  });

  group('sizes in the pictures', () {
    testWidgets('fitted: icon 19, words 13.5 semi-bold, island to the words', (
      tester,
    ) async {
      await _pump(tester, () => _Island(HomeIslandNotices.online));
      final words = tester.widget<Text>(find.text('Radar en ligne'));
      expect(words.style!.fontSize, 13.5);
      expect(words.style!.fontWeight, FontWeight.w600);
      expect(tester.getSize(find.byType(Image)).width, 19, reason: 'icon 19');
      // island-online-line-fr.png: 159 wide.
      expect(_islandWidth(tester), closeTo(159, 3));
      expect(find.byKey(const ValueKey<String>('island-line')), findsOneWidget);
    });

    testWidgets('accepted is exactly as wide as accepting (163 in fr)', (
      tester,
    ) async {
      await _pump(tester, () => _Island(HomeIslandNotices.accepting));
      final accepting = _islandWidth(tester);
      expect(find.text('Acceptation'), findsOneWidget, reason: 'own dots');
      expect(find.byKey(const ValueKey<String>('island-dots')), findsOneWidget);
      await _pump(tester, () => _Island(HomeIslandNotices.matched));
      expect(_islandWidth(tester), closeTo(accepting, .01));
      expect(accepting, closeTo(163, 3));
    });

    testWidgets('taken by another driver: 238; holds 250, red', (tester) async {
      await _pump(tester, () => _Island(HomeIslandNotices.takenByOther));
      expect(_islandWidth(tester), 238);
      await _pump(
        tester,
        () => _Island(HomeIslandNotices.holdSuspended(() {})),
      );
      expect(_islandWidth(tester), 250);
      final text = tester.widget<Text>(
        find.text('Compte suspendu · Contacter l’assistance'),
      );
      expect(text.style!.color, Colors.white);
      expect(text.style!.fontWeight, FontWeight.w600);
      expect(
        find.byKey(const ValueKey<String>('island-icon-reversed')),
        findsOneWidget,
      );
    });

    testWidgets('searching: radar icon, own dots, text-fit + 12 %', (
      tester,
    ) async {
      DriverAppTexts.language = 'fr';
      await _pump(
        tester,
        () => Builder(
          builder: (context) {
            final width = DigitalWaitingFace.widthFor(
              context,
              tr.findingTrips,
              dots: true,
            );
            return HomeIslandShell(
              width: width,
              offers: false,
              touch: (i) => i,
              child: HomeFaceSwitcher(
                width: width,
                child: const DigitalWaitingFace.finding(
                  key: ValueKey<String>('f'),
                ),
              ),
            );
          },
        ),
      );
      expect(find.byType(IslandRadarIcon), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('island-finding-dots')),
        findsOneWidget,
      );
      // island-searching-anim14-blue-fr.gif: 219 wide.
      expect(_islandWidth(tester), closeTo(219, 3));
      final words = tester.widget<Text>(find.text('Recherche en cours'));
      expect(words.style!.fontSize, 13.5);
    });

    testWidgets('design 1: money faces with the eye button', (tester) async {
      await _pump(
        tester,
        () => const SizedBox(
          width: IslandMoneyFace.width,
          height: 39.3,
          child: IslandMoneyFace(
            label: 'DERNIÈRE COURSE',
            value: '',
            unit: '€',
            islandWidth: IslandMoneyFace.width,
            hidden: true,
          ),
        ),
      );
      expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);
      expect(find.text('€'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('island-unit-line')),
        findsOneWidget,
      );
      await _pump(
        tester,
        () => const SizedBox(
          width: IslandMoneyFace.width,
          height: 39.3,
          child: IslandMoneyFace(
            label: 'DERNIÈRE COURSE',
            value: '100,06 €',
            unit: '€',
            islandWidth: IslandMoneyFace.width,
          ),
        ),
      );
      expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
      expect(find.text('100,06'), findsOneWidget);
      expect(find.text('€'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
