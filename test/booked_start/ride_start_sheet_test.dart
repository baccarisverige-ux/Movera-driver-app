// Owner 2026-12-25, approved films booked-ride-APPROVED.mp4 and
// normal-ride-13.mp4: the sheet over a ride that starts. On the real ride
// screen. With TOP_SHOTS a folder gets the pictures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/cancel_reasons.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_reason_icons.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/next_booked_ride_card.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_start_sheet.dart';
import 'package:movera/widgets/navigation_transition.dart';

import '../widget/home_top_harness.dart';

class _Tones implements TonePlayer {
  final played = <String>[];

  @override
  Future<void> playOnce(String asset) async => played.add(asset);
  @override
  Future<void> loop(String asset) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

final _booked = find.byKey(const ValueKey<String>('booked-start-sheet'));
final _next = find.byKey(const ValueKey<String>('next-trip-popup'));
final _ok = find.byKey(RideStartSheet.okKey);
final _run = find.byKey(RideStartSheet.runKey);
final _cancel = find.byKey(RideStartSheet.secondKey);
final _reasons = find.byKey(
  const ValueKey<String>('trip-cancellation-reasons-sheet'),
);
final _question = find.byKey(
  const ValueKey<String>('trip-cancellation-confirmation'),
);
Finder _reason(String code) =>
    find.byKey(ValueKey<String>('trip-cancel-reason-$code'));

void main() {
  late _Tones tones;
  late List<List<int>> shakes;
  late NavigatorState nav;

  setUp(() {
    debugDisableShadows = topShots.isEmpty;
    tones = _Tones();
    shakes = [];
    AppTones.debugReset();
    AppTones.debugCreate = () => tones;
    OfferVibration.debugVibrate = shakes.add;
    OfferAlertSettings.reset();
    WaybillStore.reset();
  });
  tearDown(() {
    AppTones.debugCreate = null;
    AppTones.debugReset();
    OfferVibration.debugVibrate = null;
    OfferAlertSettings.reset();
    WaybillStore.reset();
    debugDisableShadows = true;
  });

  AcceptRide ride({
    bool booked = true,
    String rider = 'Anna',
    String? guest,
    MemoryDriverRealtime? realtime,
  }) => AcceptRide(
    tripId: 'trip-1',
    riderName: rider,
    guestName: guest,
    fare: '149,43 kr',
    pickupAddress: 'Odenplan, 113 22 Stockholm, Sweden',
    bookedTime: booked ? '14:30' : null,
    bookedStart: booked,
    activeRideRepository: MemoryActiveRideRepository(),
    realtime: realtime ?? MemoryDriverRealtime(),
  );

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(402, 874),
    double text = 1,
    String language = 'en',
    int wait = 6,
  }) async {
    final (key, _) = await pumpTop(
      tester,
      size: size,
      text: text,
      language: language,
      bottom: 34,
      home: const Scaffold(body: Text('Home stand-in')),
    );
    nav = key.currentState!;
    nav.push(ActiveRideTransition(page)).ignore();
    await tester.pump();
    await topFrames(tester, wait);
  }

  NextTripPopupHost next({String name = 'Anna'}) => NextTripPopupHost(
    next: NextTrip(
      tripId: 'trip-1',
      riderName: name,
      pickupAddress: 'Odenplan, 113 22 Stockholm, Sweden',
    ),
    child: ride(booked: false),
  );

  Future<void> shot(WidgetTester tester, String name) async {
    if (topShots.isEmpty) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate().toList()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final image = await tester
          .renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('shot')),
          )
          .toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  double full(WidgetTester tester) =>
      tester.getSize(_run).width / tester.getSize(_ok).width;

  void straight(WidgetTester tester, Finder sheet) {
    final material = tester.widget<Material>(
      find.descendant(of: sheet, matching: find.byType(Material)).first,
    );
    final shape = material.shape;
    expect(material.borderRadius, isNull);
    expect(
      shape == null ||
          (shape as RoundedRectangleBorder).borderRadius ==
              const BorderRadius.vertical(),
      isTrue,
      reason: 'the top is straight',
    );
  }

  testWidgets('a booked ride: its words, straight, over the dark ride; the '
      'chime once and one short vibration', (tester) async {
    await open(tester, ride(), wait: 0);
    // At the same moment as the ride: in its next picture.
    await tester.pump();
    expect(_booked, findsOneWidget);
    await topFrames(tester, 6);
    expect(find.text('Your booked ride · 14:30'), findsOneWidget);
    expect(find.text('Time to drive to pickup'), findsOneWidget);
    expect(find.text('Anna · Odenplan'), findsOneWidget);
    expect(find.descendant(of: _ok, matching: find.text('OK')), findsOne);
    expect(
      find.descendant(of: _cancel, matching: find.text('Cancel ride')),
      findsOne,
    );
    straight(tester, _booked);
    expect(find.byType(AcceptRide), findsOneWidget);
    final sheet = tester.getRect(_booked);
    expect((sheet.left, sheet.right, sheet.bottom), (0, 402, 874));
    expect(sheet.height, closeTo(277, 6));
    expect(tones.played, ['sounds/booked_ride.mp3']);
    expect(shakes, hasLength(1));
    expect(shakes.single, hasLength(1));
    await shot(tester, 'booked-1');
    await topFrames(tester, 25);
    await shot(tester, 'booked-2');
    await topFrames(tester, 60);
    expect(tones.played, hasLength(1));
    expect(shakes, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the lighter blue moves along OK in five seconds, then the '
      'sheet goes by itself; the sheet itself never moves', (tester) async {
    await open(tester, ride());
    final place = tester.getTopLeft(_booked);
    var before = full(tester);
    expect(before, lessThan(.05));
    for (var second = 1; second <= 4; second++) {
      await topFrames(tester, 10);
      expect(full(tester), closeTo(second / 5, .04));
      expect(full(tester), greaterThan(before));
      expect(tester.getTopLeft(_run), tester.getTopLeft(_ok));
      expect(tester.getTopLeft(_booked), place);
      before = full(tester);
    }
    await topFrames(tester, 8);
    expect(_booked, findsOneWidget);
    await topFrames(tester, 9);
    expect(_booked, findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('OK closes at once; a tap beside the sheet does not', (
    tester,
  ) async {
    await open(tester, ride());
    await tester.tapAt(const Offset(200, 300));
    await topFrames(tester, 6);
    expect(_booked, findsOneWidget);
    await tester.tap(_ok);
    await topFrames(tester, 6);
    expect(_booked, findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Cancel ride: the reasons of a reservation, the time stands '
      'still; Keep trip goes back to the ride', (tester) async {
    await open(tester, ride());
    await topFrames(tester, 10);
    await tester.tap(_cancel);
    await topFrames(tester, 80);
    expect(_reasons, findsOneWidget);
    expect(find.text('Why are you cancelling?'), findsOneWidget);
    straight(tester, _reasons);
    final sheet = tester.widget<CancelReasonsSheet>(_reasons);
    expect(
      [for (final r in sheet.reasons) (r.title, r.icon)],
      [
        ("I can't make it on time", CancelIcon.clock),
        ('Problem with the car', CancelIcon.wrench),
        ('Personal emergency', CancelIcon.personAlert),
        ('Trip details no longer work for me', CancelIcon.flag),
        ('Other reason', CancelIcon.dots),
      ],
    );
    expect(find.textContaining('too far'), findsNothing);
    // As high as in the film.
    expect(
      tester.getSize(_reason('scheduled_vehicle_issue')).height,
      closeTo(62, .5),
    );
    await shot(tester, 'booked-3-reasons');
    await tester.tap(find.byKey(const ValueKey<String>('trip-cancel-keep')));
    await topFrames(tester, 7);
    expect(_reasons, findsNothing);
    expect(_booked, findsNothing);
    expect(_question, findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a reason asks once more; Change shows the same reasons; the '
      'red button cancels with that reason', (tester) async {
    final active = MemoryActiveRideRepository();
    await open(
      tester,
      AcceptRide(
        tripId: 'trip-1',
        riderName: 'Anna',
        fare: '149,43 kr',
        bookedTime: '14:30',
        bookedStart: true,
        activeRideRepository: active,
        realtime: MemoryDriverRealtime(),
      ),
    );
    await tester.tap(_cancel);
    await topFrames(tester, 6);
    await tester.tap(_reason('scheduled_vehicle_issue'));
    await topFrames(tester, 7);
    expect(_reasons, findsNothing);
    expect(_booked, findsNothing);
    expect(_question, findsOneWidget);
    straight(tester, _question);
    expect(
      tester.widget<CancelConfirmSheet>(_question).reason,
      'Problem with the car',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('change-cancel-reason')),
    );
    await topFrames(tester, 7);
    expect(_question, findsNothing);
    expect(tester.widget<CancelReasonsSheet>(_reasons).reasons, hasLength(5));
    await tester.tap(_reason('scheduled_trip_details'));
    await topFrames(tester, 7);
    await tester.tap(
      find.byKey(const ValueKey<String>('confirm-trip-cancellation')),
    );
    await topFrames(tester, 20);
    expect(find.byType(AcceptRide), findsNothing);
    expect(find.text('Home stand-in'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Back is OK', (tester) async {
    await open(tester, ride());
    await tester.binding.handlePopRoute();
    await topFrames(tester, 6);
    expect(_booked, findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a call over it: the sheet goes from under it in its time', (
    tester,
  ) async {
    await open(tester, ride());
    nav
        .push(
          DialogRoute<void>(
            context: nav.context,
            builder: (_) => const Center(child: Text('a call')),
          ),
        )
        .ignore();
    await topFrames(tester, 60);
    expect(find.text('a call'), findsOneWidget);
    expect(_booked, findsNothing);
    nav.pop();
    await topFrames(tester, 4);
    expect(find.byType(AcceptRide), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ride\'s own sheet waits for it, then opens', (tester) async {
    await open(tester, ride());
    final head = find.byKey(const ValueKey<String>('active-ride-sheet'));
    final small = head.evaluate().isEmpty ? null : tester.getTopLeft(head).dy;
    await topFrames(tester, 30);
    expect(_booked, findsOneWidget);
    if (small != null) expect(tester.getTopLeft(head).dy, small);
    await shot(tester, 'booked-4-behind');
    await tester.tap(_ok);
    await topFrames(tester, 20);
    await shot(tester, 'booked-5-after');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('animations off: up at once, still five seconds; read aloud: '
      'it waits for OK', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, ride(), wait: 1);
    expect(tester.getRect(_booked).bottom, 874);
    await topFrames(tester, 44);
    expect(_booked, findsOneWidget);
    await topFrames(tester, 8);
    expect(_booked, findsNothing);
    await tester.pumpWidget(const SizedBox());

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    await open(tester, ride());
    await topFrames(tester, 80);
    expect(_booked, findsOneWidget);
    await tester.tap(_ok);
    await topFrames(tester, 6);
    expect(_booked, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no name: only the place; a guest: the guest', (tester) async {
    await open(tester, ride(rider: tr.rider));
    expect(find.text('Odenplan'), findsWidgets);
    expect(find.textContaining('· Odenplan'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, ride(guest: 'Ali Omar'));
    expect(find.text('Ali Omar · Odenplan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('vibration off in his settings: only the chime', (tester) async {
    OfferAlertSettings.vibrate.value = false;
    await open(tester, ride());
    expect(shakes, isEmpty);
    expect(tones.played, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  test('a call rings: no chime; under the chime no notice tone', () async {
    AppTones.debugSetContext = (_) async {};
    var now = DateTime(2026, 12, 25, 12);
    AppTones.debugClock = () => now;
    addTearDown(() {
      AppTones.debugSetContext = null;
      AppTones.debugClock = null;
    });
    final call = Object();
    AppTones.busy(call, true);
    await AppTones.playBookedRide();
    expect(tones.played, isEmpty);
    AppTones.busy(call, false);
    await AppTones.playBookedRide();
    expect(await AppTones.playNotice(), isFalse);
    now = now.add(const Duration(seconds: 3));
    expect(await AppTones.playNotice(), isTrue);
    expect(tones.played, [AppTones.bookedRide, AppTones.notice]);
  });

  test('the list before the start keeps its six reasons and its words', () {
    expect(
      [
        for (final r in CancelReasons.current.of(CancelReasonGroup.scheduled))
          r.title,
      ],
      [
        'I can no longer make the pickup time',
        'Vehicle issue',
        'Personal emergency',
        'Pickup is too far from me',
        'Trip details no longer work for me',
        'Other reason',
      ],
    );
  });

  test('the place in the line', () {
    expect(
      rideStartPlace('Odenplan 3, 113 22 Stockholm, Sweden'),
      'Odenplan 3',
    );
    expect(
      rideStartPlace('12, Rue de Rivoli, 75001 Paris'),
      startsWith('12, '),
    );
    expect(rideStartPlace(''), '');
    expect(rideStartPlace('Odenplan'), 'Odenplan');
  });

  testWidgets('the next trip after a ride: only OK, no sound, no vibration, '
      'and it goes by itself', (tester) async {
    await open(tester, next());
    expect(_next, findsOneWidget);
    expect(find.text('Your next trip'), findsOneWidget);
    expect(find.text('Anna is waiting'), findsOneWidget);
    expect(find.text('Odenplan. Drive there now.'), findsOneWidget);
    expect(_ok, findsOneWidget);
    expect(_cancel, findsNothing);
    expect(find.text('Cancel ride'), findsNothing);
    straight(tester, _next);
    await shot(tester, 'next-1');
    await topFrames(tester, 25);
    await shot(tester, 'next-2');
    await topFrames(tester, 32);
    expect(_next, findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(tones.played, isEmpty);
    expect(shakes, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  for (final language in ['en', 'sv', 'fr']) {
    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(402, 874), 1.0),
      (Size(402, 874), 3.0),
    ]) {
      testWidgets('$language ${size.width.toInt()} text $text: every word '
          'whole, the buttons on the screen', (tester) async {
        for (final page in [ride(), next()]) {
          await open(tester, page, size: size, text: text, language: language);
          expect(tester.takeException(), isNull);
          final sheet = page is AcceptRide ? _booked : _next;
          expect(tester.getRect(sheet).top, greaterThanOrEqualTo(0));
          for (final button in [_ok, if (page is AcceptRide) _cancel]) {
            final rect = tester.getRect(button);
            expect(rect.bottom, lessThanOrEqualTo(size.height - 16));
            expect(rect.height, greaterThanOrEqualTo(48));
          }
          for (final e
              in find
                  .descendant(of: sheet, matching: find.byType(RichText))
                  .evaluate()) {
            final words = e.renderObject! as RenderParagraph;
            expect(words.didExceedMaxLines, isFalse);
            expect(
              words.size.width + .5,
              greaterThanOrEqualTo(words.getMinIntrinsicWidth(double.infinity)),
              reason: words.text.toPlainText(),
            );
          }
          await shot(
            tester,
            '${page is AcceptRide ? 'booked' : 'next'}-$language-'
            '${size.width.toInt()}-$text',
          );
          await tester.pumpWidget(const SizedBox());
        }
        DriverAppTexts.language = 'en';
      });
    }
  }
}
