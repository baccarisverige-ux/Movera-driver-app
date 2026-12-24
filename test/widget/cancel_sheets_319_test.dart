// Owner 2026-12-23 (decision 319, approved cancel-reasons-4.png and
// cancel-popups-4.png), on the real ride screen of a live build: the four
// moments with their own reasons, words and pictures; "Change" goes back to
// the reasons; the blue button keeps the trip; the red one cancels once.
// With TOP_SHOTS a folder gets the pictures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_reason_icons.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';
import 'package:movera/widgets/navigation_transition.dart';

import '../../integration_test/trip_options_way.dart';
import 'home_top_harness.dart';

typedef _Row = (String, CancelIcon);

const _toPickup = <_Row>[
  ('rider_requested_cancel', CancelIcon.personCross),
  ('unsafe_pickup', CancelIcon.shield),
  ('vehicle_issue_before_start', CancelIcon.car),
  ('driver_emergency_before_start', CancelIcon.person),
  ('other_before_start', CancelIcon.dots),
];
const _waiting = <_Row>[
  ('rider_no_show', CancelIcon.personCross),
  ('rider_requested_cancel', CancelIcon.chatCross),
  ('rider_not_at_pickup', CancelIcon.person),
  ('unsafe_pickup', CancelIcon.shield),
  ('vehicle_issue_before_start', CancelIcon.car),
  ('driver_emergency_before_start', CancelIcon.personAlert),
  ('other_before_start', CancelIcon.dots),
];
const _onTrip = <_Row>[
  ('rider_requested_early_end', CancelIcon.chatCross),
  ('safety_concern_on_trip', CancelIcon.shield),
  ('vehicle_issue_on_trip', CancelIcon.wrench),
  ('accident_or_road_emergency', CancelIcon.carAlert),
  ('rider_behavior', CancelIcon.personAlert),
  ('trip_or_destination_issue', CancelIcon.flag),
  ('other_on_trip', CancelIcon.dots),
];
const _nextTrip = <_Row>[
  ('next_trip_current_running_late', CancelIcon.clock),
  ('next_trip_pickup_too_far', CancelIcon.pin),
  ('next_trip_rider_requested', CancelIcon.chatCross),
  ('next_trip_vehicle_issue', CancelIcon.wrench),
  ('next_trip_driver_emergency', CancelIcon.personAlert),
  ('next_trip_other', CancelIcon.dots),
];

enum _Moment { toPickup, waiting, onTrip, nextTrip }

List<_Row> _rowsOf(_Moment moment) => switch (moment) {
  _Moment.toPickup => _toPickup,
  _Moment.waiting => _waiting,
  _Moment.onTrip => _onTrip,
  _Moment.nextTrip => _nextTrip,
};

const _tripId = 'trip-319';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Finder _reasons(_Moment moment) => _key(
  moment == _Moment.nextTrip
      ? 'next-trip-cancellation-reasons-sheet'
      : 'trip-cancellation-reasons-sheet',
);
final _popup = _key('trip-cancellation-confirmation');
final _ride = find.byType(AcceptRide);

/// The ride over a page of its own, at [moment].
Future<void> _pump(
  WidgetTester tester,
  _Moment moment, {
  String language = 'en',
}) async {
  WaybillStore.reset();
  addTearDown(WaybillStore.reset);
  final (nav, _) = await pumpTop(
    tester,
    language: language,
    home: const Scaffold(body: Text('Home stand-in')),
  );
  tester.view
    ..padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3)
    ..viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  final realtime = MemoryDriverRealtime();
  addTearDown(realtime.dispose);
  nav.currentState!
      .push(
        ActiveRideTransition(
          AcceptRide(
            tripId: _tripId,
            riderName: 'Anna',
            fare: '111,02 kr',
            initialStage: switch (moment) {
              _Moment.toPickup => ActiveRideStage.headingToPickup,
              _Moment.waiting => ActiveRideStage.waitingForRider,
              _ => ActiveRideStage.onTrip,
            },
            initialWaitSeconds: moment == _Moment.waiting ? 6 * 60 : 0,
            activeRideRepository: MemoryActiveRideRepository(),
            realtime: realtime,
            pickupAddress: 'Klockarvägen 37, 151 62 Södertälje, Sweden',
          ),
        ),
      )
      .ignore();
  await topFrames(tester, 12);
  if (moment == _Moment.waiting) {
    Map<String, Object> money(int minor) => {
      'amountMinor': minor,
      'currency': 'SEK',
    };
    final now = DateTime.now().toUtc();
    String ago(int minutes) =>
        now.subtract(Duration(minutes: minutes)).toIso8601String();
    realtime.emit(
      tripId: _tripId,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.arrived,
      projection: {
        'tripId': _tripId,
        'version': 4,
        'status': 'arrived',
        'waiting': {
          'arrivedAt': ago(6),
          'waitFrom': ago(6),
          'freeUntil': ago(1),
          'noShowAt': ago(1),
          'noShowFee': money(15000),
          'noShowDriverShare': money(12000),
        },
      },
    );
    await topFrames(tester, 4);
  }
  if (moment == _Moment.nextTrip) {
    await topFrames(tester, 24);
    final match = _key('on-trip-radar-match-next');
    await tester.ensureVisible(match);
    await tester.tap(match);
    await topFrames(tester, 16);
  }
}

Future<void> _openReasons(WidgetTester tester, _Moment moment) async {
  if (moment == _Moment.nextTrip) {
    // The way to the options brings the sheet up; the next trip has its own.
    await openTripOptions(tester);
    await topFrames(tester, 4);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await topFrames(tester, 4);
    await tester.ensureVisible(_key('next-trip-more'));
    await tester.tap(_key('next-trip-more'));
    await topFrames(tester, 4);
    await tester.ensureVisible(_key('next-trip-cancel-option'));
    await tester.tap(_key('next-trip-cancel-option'));
  } else {
    await openTripOptions(tester);
    await topFrames(tester, 4);
    await tester.ensureVisible(_key('active-ride-cancel-option'));
    await topFrames(tester, 1);
    await tester.tap(_key('active-ride-cancel-option'));
  }
  await topFrames(tester, 4);
  expect(_reasons(moment), findsOneWidget);
}

Future<void> _pick(WidgetTester tester, String code) async {
  final row = _key('trip-cancel-reason-$code');
  await tester.ensureVisible(row);
  await topFrames(tester, 1);
  await tester.tap(row);
  await topFrames(tester, 4);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await topFrames(tester, 4);
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (topShots.isEmpty) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(_key('shot'))
        .toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// Every text of [sheet] is whole, no word is broken inside, and the sheet
/// ends under the ride's black part.
void _expectWhole(WidgetTester tester, Finder sheet, double top) {
  expect(tester.takeException(), isNull);
  expect(
    tester.getTopLeft(sheet).dy,
    greaterThanOrEqualTo(top + RideTop.blackHeight - .01),
  );
  for (final e
      in find
          .descendant(of: sheet, matching: find.byType(RichText))
          .evaluate()) {
    final paragraph = e.renderObject! as RenderParagraph;
    expect(paragraph.didExceedMaxLines, isFalse);
    final words = paragraph.text.toPlainText();
    expect(
      paragraph.size.width + .5,
      greaterThanOrEqualTo(paragraph.getMinIntrinsicWidth(double.infinity)),
      reason: 'a word is broken: $words',
    );
  }
}

void main() {
  setUp(() {
    debugDisableShadows = topShots.isEmpty;
    DriverOfferRules.current = const DriverOfferRules(autoOffline: false);
    ExclusiveAnswers.instance.reset();
  });
  tearDown(() => DriverOfferRules.current = const DriverOfferRules());

  for (final moment in _Moment.values) {
    testWidgets('${moment.name}: its reasons, Change, keep, cancel once', (
      tester,
    ) async {
      await _pump(tester, moment);
      await _openReasons(tester, moment);

      // The right reasons, in order, each with its own picture.
      final sheet = tester.widget<CancelReasonsSheet>(_reasons(moment));
      expect([
        for (final r in sheet.reasons) (r.code, r.icon),
      ], _rowsOf(moment));
      expect(
        [
          for (final r in sheet.reasons)
            if (r.notCounted) r.code,
        ],
        [if (moment == _Moment.waiting) 'rider_no_show'],
      );
      final (title, subtitle) = switch (moment) {
        _Moment.toPickup => (
          'Why are you cancelling?',
          'Pick the reason that fits best',
        ),
        _Moment.waiting => (
          'Why are you cancelling?',
          'You have waited 6 min at the pickup',
        ),
        _Moment.onTrip => (
          'Why are you ending the trip?',
          'Stop in a safe place first',
        ),
        _Moment.nextTrip => (
          'Why are you cancelling the next trip?',
          'Your current trip continues',
        ),
      };
      expect(find.text(title), findsOneWidget);
      expect(find.text(subtitle), findsOneWidget);

      // "Keep trip" closes the reasons.
      await _tap(tester, 'trip-cancel-keep');
      expect(_reasons(moment), findsNothing);
      expect(_ride, findsOneWidget);

      // A reason opens the pop-up with that reason.
      await _openReasons(tester, moment);
      final first = _rowsOf(moment).firstWhere((r) => r.$1 != 'rider_no_show');
      final last = _rowsOf(moment).last;
      await _pick(tester, first.$1);
      expect(_reasons(moment), findsNothing);
      var shown = tester.widget<CancelConfirmSheet>(_popup);
      expect(shown.icon, first.$2);
      expect(find.text(shown.reason), findsOneWidget);
      expect(find.text('Reason'), findsOneWidget);
      final (question, note, red) = switch (moment) {
        _Moment.toPickup || _Moment.waiting => (
          'Cancel this ride?',
          'Every cancel counts, whatever the reason.\n'
              'The ride is sent to another driver.',
          'Cancel trip',
        ),
        _Moment.onTrip => (
          'End this trip early?',
          tr.onlyEndTripAfterYouHave,
          'End early',
        ),
        _Moment.nextTrip => (
          'Cancel the next trip?',
          'Your current trip continues.',
          'Cancel next trip',
        ),
      };
      expect(find.text(question), findsOneWidget);
      expect(find.text(note), findsOneWidget);
      // The ride's sheet behind has a "Cancel trip" of its own.
      for (final words in [red, 'Keep trip']) {
        expect(
          find.descendant(of: _popup, matching: find.text(words)),
          findsOneWidget,
        );
      }

      // "Change": the reasons again; another one takes its place.
      await _tap(tester, 'change-cancel-reason');
      expect(_popup, findsNothing);
      expect(_reasons(moment), findsOneWidget);
      expect(_ride, findsOneWidget);
      await _pick(tester, last.$1);
      shown = tester.widget<CancelConfirmSheet>(_popup);
      expect(shown.icon, last.$2);
      expect(shown.reason, 'Other reason');

      // Blue: nothing happens to the trip.
      await _tap(tester, 'keep-trip-cancellation');
      expect(_popup, findsNothing);
      expect(_ride, findsOneWidget);
      expect(WaybillStore.current?.tripId, _tripId);
      if (moment == _Moment.nextTrip) expect(WaybillStore.next, isNotNull);

      // Red, touched twice: one cancel.
      await _openReasons(tester, moment);
      await _pick(tester, last.$1);
      final confirm = tester.getCenter(_key('confirm-trip-cancellation'));
      await tester.tapAt(confirm);
      await tester.tapAt(confirm);
      await topFrames(tester, 20);
      expect(_popup, findsNothing);
      if (moment == _Moment.nextTrip) {
        expect(WaybillStore.next, isNull);
        expect(WaybillStore.current?.tripId, _tripId);
        expect(_ride, findsOneWidget);
      } else {
        expect(_ride, findsNothing);
        expect(find.text('Home stand-in'), findsOneWidget);
        final kept = await tester.runAsync(
          () => PrefsTripHistoryRepository().list(),
        );
        expect([for (final e in kept!) e.tripId], [_tripId]);
        expect(kept.single.cancellationReasonCode, last.$1);
      }
      expect(tester.takeException(), isNull);
      await endTop(tester);
      debugDisableShadows = true;
    });
  }

  testWidgets('no-show: the server\'s two amounts, no reason, no Change', (
    tester,
  ) async {
    await _pump(tester, _Moment.waiting);
    await _openReasons(tester, _Moment.waiting);
    expect(_key('cancel-reason-not-counted'), findsOneWidget);
    await _pick(tester, 'rider_no_show');
    expect(find.text('Mark as no-show?'), findsOneWidget);
    final amounts = _key('no-show-amounts');
    for (final words in ['No-show fee', '150,00 kr', 'You get', '120,00 kr']) {
      expect(
        find.descendant(of: amounts, matching: find.text(words)),
        findsOneWidget,
        reason: words,
      );
    }
    expect(_key('change-cancel-reason'), findsNothing);
    expect(
      find.text('Does not count on your cancellation rate.'),
      findsOneWidget,
    );
    expect(find.text('Mark no-show'), findsOneWidget);
    await _tap(tester, 'keep-trip-cancellation');
    expect(_ride, findsOneWidget);
    await endTop(tester);
    debugDisableShadows = true;
  });

  test('a reason admin added is a row with the dots', () {
    expect(cancelIconOf('something_new'), CancelIcon.dots);
  });

  testWidgets('read out: a button a row, a header, touch areas of 44', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _Moment.waiting);
    await _openReasons(tester, _Moment.waiting);
    expect(
      tester.getSemantics(_key('trip-cancel-reason-rider_no_show')),
      matchesSemantics(
        label:
            'Rider did not arrive\nDoesn’t count\n'
            'The no-show time has passed and the rider is not here',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Why are you cancelling?')),
      isSemantics(isHeader: true),
    );
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await _pick(tester, 'unsafe_pickup');
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
    await endTop(tester);
    debugDisableShadows = true;
  });

  for (final (size, text) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(430, 932), 2.0),
    if (topShots.isNotEmpty) ...[
      (const Size(402, 874), 1.0),
      (const Size(430, 932), 1.0),
    ],
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      testWidgets('whole words, ${size.width.toInt()} wide, text $text, '
          '$language', (tester) async {
        for (final moment in _Moment.values) {
          await _pump(tester, moment, language: language);
          await _openReasons(tester, moment);
          // The phone's own size and text now: only the sheets are looked at.
          final small = size.height < 700;
          final inset = FakeViewPadding(
            top: (small ? 20 : 62) * 3,
            bottom: small ? 0 : 34 * 3,
          );
          tester.view
            ..physicalSize = size * 3
            ..padding = inset
            ..viewPadding = inset;
          tester.platformDispatcher.textScaleFactorTestValue = text;
          await topFrames(tester, 3);
          // What the ride under the sheet does at this size is not ours.
          tester.takeException();
          final top = small ? 20.0 : 62.0;
          final name =
              'cancel-${size.width.toInt()}-$language-${text.toInt()}x-'
              '${moment.index + 1}-${moment.name}';
          _expectWhole(tester, _reasons(moment), top);
          await _shot(tester, '$name-reasons');
          final rows = [
            for (final (code, _) in _rowsOf(moment))
              if (code != 'rider_no_show') code,
            if (moment == _Moment.waiting) 'rider_no_show',
          ];
          for (final code in rows) {
            await _pick(tester, code);
            _expectWhole(tester, _popup, top);
            if (code == rows.first || code == 'rider_no_show') {
              await _shot(tester, '$name-popup-$code');
            }
            if (code == 'rider_no_show') break;
            await tester.ensureVisible(_key('change-cancel-reason'));
            await tester.pump();
            await _tap(tester, 'change-cancel-reason');
          }
          await endTop(tester);
        }
        debugDisableShadows = true;
      });
    }
  }
}
