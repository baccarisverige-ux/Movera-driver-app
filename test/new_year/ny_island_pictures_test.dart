// New Year design 1 to 18: a picture of every island, for the side-by-side
// check with the approved pictures (Rules plan/pictures/mockups). Writes
// PNGs only when NY_SHOTS names a folder; otherwise it only builds every
// island once and checks nothing overflows.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/components/island_waiting.dart';

import 'ny_islands_test.dart' show loadInter;

final String _shots = Platform.environment['NY_SHOTS'] ?? '';

/// Every island of designs 1 to 18, by the picture's name.
Map<String, Widget Function(BuildContext)> _islands() {
  Widget notice(IslandMessage m) => Builder(
    builder: (context) {
      final width = NoticeLook.widthFor(context, m);
      return _shell(
        width,
        IslandNoticeFace(message: m),
        fill: NoticeLook.fillOf(m),
      );
    },
  );
  Widget money(String label, String value, {bool hidden = false}) => _shell(
    IslandMoneyFace.width,
    IslandMoneyFace(
      label: label,
      value: value,
      unit: '€',
      islandWidth: IslandMoneyFace.width,
      hidden: hidden,
    ),
  );
  final n = HomeIslandNotices.notice;
  return {
    '01-last-trip': (_) => money(tr.lastTrip, '100,06 €'),
    '01-last-trip-hidden': (_) => money(tr.lastTrip, '', hidden: true),
    '01-today': (_) => money(tr.todayCaps, '465,85 €'),
    '01-rider-cancelled': (_) => notice(
      HomeIslandNotices.riderCancelledWithFee(
        const Money(minorUnits: 450, currency: 'EUR'),
      ),
    ),
    '02-accepting': (_) => notice(HomeIslandNotices.accepting),
    '03-accepted': (_) => notice(HomeIslandNotices.matched),
    '04-taken': (_) => notice(HomeIslandNotices.takenByOther),
    '05-unavailable': (_) => notice(HomeIslandNotices.tripUnavailable),
    '06-searching': (context) {
      final width = DigitalWaitingFace.widthFor(
        context,
        tr.findingTrips,
        dots: true,
      );
      return _shell(width, const DigitalWaitingFace.finding());
    },
    '07-online': (_) => notice(HomeIslandNotices.online),
    '08-offline': (_) => notice(HomeIslandNotices.offline),
    '09-no-connection': (_) => notice(HomeIslandNotices.noConnection),
    '10-support': (_) => notice(HomeIslandNotices.accountOnHold),
    '11-suspended': (_) => notice(HomeIslandNotices.holdSuspended(() {})),
    '12-not-active': (_) => notice(HomeIslandNotices.holdNotActive(() {})),
    '13-new-reservation': (_) => notice(HomeIslandNotices.newReservation),
    '14-exclusive': (_) => notice(HomeIslandNotices.exclusiveRide),
    '15-exclusive-reservation': (_) =>
        notice(HomeIslandNotices.exclusiveReservation),
    '16-reservation-accepted': (_) =>
        notice(HomeIslandNotices.reservationAccepted),
    '17-accepted-at': (_) =>
        notice(HomeIslandNotices.reservationAcceptedAt('14:30')),
    '18-01-no-longer': (_) => notice(HomeIslandNotices.reservationUnavailable),
    '18-02-assigned': (_) => notice(HomeIslandNotices.assignedRide),
    '18-03-assignment-accepted': (_) =>
        notice(HomeIslandNotices.assignmentAccepted),
    '18-04-assignment-not-accepted': (_) =>
        notice(HomeIslandNotices.assignmentNotAccepted),
    '18-05-pickup-in': (_) =>
        notice(HomeIslandNotices.scheduledReminder('14:30', '20 min')),
    '18-06-go-online-for': (_) =>
        notice(HomeIslandNotices.goOnlineFor('14:30')),
    '18-07-leave-now': (_) => notice(HomeIslandNotices.leaveNow('14:30')),
    '18-08-head-to-pickup': (_) =>
        notice(HomeIslandNotices.headToPickup('14:30')),
    '18-09-given-to-backup': (_) => notice(HomeIslandNotices.givenToBackup),
    '18-10-late-reassigned': (_) => notice(HomeIslandNotices.lateReassigned(5)),
    '18-11-cash-on': (_) => notice(HomeIslandNotices.cashOn),
    '18-12-cash-off': (_) => notice(HomeIslandNotices.cashOff),
    '18-13-offline-missed': (_) =>
        notice(HomeIslandNotices.offlineAfterMissed(3)),
    '18-14-driving-left': (_) => notice(HomeIslandNotices.drivingLeft(30)),
    '18-15-rest-until': (_) => notice(HomeIslandNotices.restUntil('15:00')),
    '18-17-document-expired': (_) =>
        notice(HomeIslandNotices.documentExpired('Permis')),
    '18-18-document-in-review': (_) =>
        notice(HomeIslandNotices.documentInReview),
    '18-19-saved-trip-open': (_) => notice(HomeIslandNotices.recoveryPending),
    '18-20-newer-trip-kept': (_) => notice(HomeIslandNotices.newerTripKept),
    '18-21-record-set-aside': (_) => notice(HomeIslandNotices.recordSetAside),
    '18-22-recovery-failed': (_) => notice(HomeIslandNotices.recoveryFailed),
    '18-23-trip-not-closed': (_) =>
        notice(HomeIslandNotices.savedTripNotClosed),
    '18-24-close-saved-trip': (_) =>
        notice(HomeIslandNotices.unreadableTripOpen),
    '18-25-see-earnings': (_) => notice(HomeIslandNotices.earningsHint(() {})),
    '18-26-destinations-used': (_) =>
        notice(HomeIslandNotices.destinationsUsed),
    '18-27-destination-off': (_) => notice(HomeIslandNotices.destinationOff),
    '18-28-destination-ended': (_) =>
        notice(HomeIslandNotices.destinationEnded),
    '18-29-rider-ended': (_) => notice(HomeIslandNotices.riderEndedTrip),
    '18-30-trip-removed': (_) => notice(HomeIslandNotices.tripRemoved),
    '18-31-reservation-cancelled': (_) => notice(
      HomeIslandNotices.reservationCancelled(
        '14:30',
        const Money(minorUnits: 0, currency: 'EUR'),
      ),
    ),
    '18-32-offer-gone': (_) => notice(HomeIslandNotices.offerGone),
    '18-33-notice': (_) =>
        notice(n('Document approuvé', tone: IslandTone.success)),
  };
}

Widget _shell(double width, Widget face, {Color? fill}) => HomeIslandShell(
  width: width,
  offers: false,
  fill: fill,
  touch: (island) => island,
  child: HomeFaceSwitcher(width: width, child: face),
);

void main() {
  for (final MapEntry(key: name, value: build) in _islands().entries) {
    testWidgets('fr: $name', (tester) async {
      // Real shadows in the pictures only.
      debugDisableShadows = _shots.isEmpty;
      DriverAppTexts.language = 'fr';
      addTearDown(() => DriverAppTexts.language = 'en');
      await loadInter(tester);
      tester.view
        ..devicePixelRatio = 3
        ..physicalSize = const Size(402, 80) * 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: const Color(0xFFF2F2F2),
            body: Center(
              child: RepaintBoundary(
                key: const ValueKey<String>('shot'),
                child: ColoredBox(
                  color: const Color(0xFFF2F2F2),
                  child: SizedBox(
                    width: 402,
                    height: 70,
                    child: Center(child: Builder(builder: build)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate().toList()) {
          if ((e.widget as Image).image case final AssetImage image) {
            await precacheImage(image, e);
          }
        }
      });
      // The words written in, the dots in their resting place.
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      if (_shots.isEmpty) return;
      await _write(tester, name);
      await tester.pumpWidget(const SizedBox());
      debugDisableShadows = true;
    });
  }
}

Future<void> _write(WidgetTester tester, String name) =>
    tester.runAsync(() async {
      final shot = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey<String>('shot')),
      );
      final image = await shot.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
