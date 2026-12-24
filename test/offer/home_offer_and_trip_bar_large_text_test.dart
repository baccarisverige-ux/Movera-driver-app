import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_bottom_bar.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../ride_sheet/ride_letters.dart';

/// L-DRIVER-LARGE-TEXT, job 6: the Home offer sheet's price and minutes,
/// and the trip bar's two lines, at the largest text, with the real font.

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

class _Dispatch implements DispatchRepository {
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();

  final _nearby = StreamController<List<RideOffer>>.broadcast();
  List<RideOffer> offers = const [];

  void publish(List<RideOffer> next) {
    offers = List<RideOffer>.unmodifiable(next);
    _nearby.add(offers);
  }

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream<List<RideOffer>>.multi((sink) {
    final sub = _nearby.stream.listen(sink.addSync);
    sink.onCancel = sub.cancel;
    sink.addSync(offers);
  }, isBroadcast: true);

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      Stream.value(const <RideOffer>[]);

  @override
  void refreshOffers() {}

  @override
  void releaseReservation(String reservationId) {}

  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();

  @override
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();
}

const _card = ValueKey<String>('exclusive-offer-card-home-direct-close');

Future<void> _frames(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

Future<void> _pumpHome(WidgetTester tester, Size size, double text) async {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    LayoutViewport(
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        useInheritedMediaQuery: true,
        builder: (_, __) => MaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: DriverHome(
            sessionController: DriverSessionController(),
            dispatchRepository: _Dispatch(),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  tester
      .widget<GestureDetector>(
        find.byKey(const ValueKey<String>('trip-radar-touch-target')),
      )
      .onTap!
      .call();
  await _frames(tester, const Duration(milliseconds: 1500));
}

/// Pumps single frames until the Exclusive sheet is on screen.
Future<void> _untilSheet(WidgetTester tester) async {
  for (var i = 0; i < 400 && find.byKey(_card).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(find.byKey(_card), findsOneWidget);
}

/// Until the sheet is up (its rise starts on the next frame).
Future<void> _untilUp(WidgetTester tester) async {
  await _untilSheet(tester);
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 450));
}

RenderParagraph _paragraph(WidgetTester t, Finder f) =>
    t.renderObject<RenderParagraph>(
      find.descendant(of: f, matching: find.byType(RichText)).first,
    );

void _oneWholeLine(WidgetTester t, Finder f, String what) {
  final p = _paragraph(t, f);
  expect(p.didExceedMaxLines, isFalse, reason: '$what cut');
  final text = p.text.toPlainText();
  // One line: every piece overlaps every other in height (the price has
  // a big and a small part, with different tops on the same line).
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  final lowestTop = boxes.map((b) => b.top).reduce((a, b) => a > b ? a : b);
  final highestBottom = boxes
      .map((b) => b.bottom)
      .reduce((a, b) => a < b ? a : b);
  expect(
    lowestTop,
    lessThan(highestBottom),
    reason: '$what on more than one line',
  );
}

void _inView(WidgetTester t, Finder f, Size size, String what) {
  final r = t.getRect(f);
  final sheet = t.getRect(find.byKey(_card));
  expect(r.top, greaterThanOrEqualTo(sheet.top - 0.5), reason: what);
  expect(r.bottom, lessThanOrEqualTo(size.height + 0.5), reason: what);
  expect(r.right, lessThanOrEqualTo(size.width + 0.5), reason: what);
}

void main() {
  setUpAll(_fonts);
  setUpAll(loadRideLetters);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
  });
  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await DriverLanguage.choose('en');
  });

  // L-OFFER-TEST-TOLERANT, L-OFFER-MINUTES-SV-FR: in sv, fr and en; any
  // error (an overflow included) fails the test.
  for (final lang in const ['sv', 'fr', 'en']) {
    for (final size in const [Size(320, 568), Size(375, 667), Size(390, 844)]) {
      for (final text in const [2.0, 3.12]) {
        final name =
            '$lang ${size.width.toInt()}x${size.height.toInt()} text $text';
        testWidgets('Home offer $name: whole price, minutes in view', (
          t,
        ) async {
          await DriverLanguage.choose(lang);
          await _pumpHome(t, size, text);
          await _untilUp(t);
          await t.pump(const Duration(milliseconds: 400));
          final fare = find.byKey(const ValueKey<String>('exclusive-fare'));
          _oneWholeLine(t, fare, 'price');
          _inView(t, fare, size, 'price');
          for (final key in const [
            'exclusive-pickup-trailing',
            'exclusive-dropoff-trailing',
          ]) {
            final f = find.byKey(ValueKey<String>(key));
            expect(f, findsOneWidget, reason: key);
            _oneWholeLine(t, f, key);
            _inView(t, f, size, key);
          }
          // The trip minutes are never drawn smaller than at text 1.0 (one
          // line 17 high at 320 x 568).
          expect(
            t
                .getRect(
                  find.byKey(const ValueKey('exclusive-dropoff-trailing')),
                )
                .height,
            greaterThanOrEqualTo(16.5),
            reason: 'trip minutes smaller than at text 1.0',
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        });
      }
    }

    // Job 7b: above text 2.0 the drop-off and the countdown are in view on
    // the small phones too, without a scroll.
    for (final size in const [Size(320, 568), Size(375, 667)]) {
      for (final text in const [2.01, 3.12]) {
        final name =
            '$lang ${size.width.toInt()}x${size.height.toInt()} text $text';
        testWidgets('Home offer $name: drop-off and countdown in view', (
          t,
        ) async {
          await DriverLanguage.choose(lang);
          await _pumpHome(t, size, text);
          await _untilUp(t);
          await t.pump(const Duration(milliseconds: 400));
          for (final key in const ['exclusive-dropoff', 'exclusive-timer']) {
            final r = t.getRect(find.byKey(ValueKey<String>(key)));
            expect(r.top, greaterThanOrEqualTo(0), reason: key);
            expect(r.bottom, lessThanOrEqualTo(size.height), reason: key);
          }
          // The pinned label and timer cover no part of the drop-off.
          expect(
            t.getRect(find.byKey(const ValueKey('exclusive-dropoff'))).bottom,
            lessThanOrEqualTo(
              t.getRect(find.byKey(const ValueKey('exclusive-timer'))).top,
            ),
          );
          _oneWholeLine(
            t,
            find.byKey(const ValueKey('exclusive-fare')),
            'price',
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }

  for (final text in const [1.0, 1.5, 2.0, 3.12]) {
    testWidgets('trip bar at text $text: no overflow, both lines whole', (
      t,
    ) async {
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 568),
              textScaler: TextScaler.linear(text),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: TripBottomBar(
                  instruction: 'Pick up Anna',
                  address: 'Sergels torg',
                  onPreferences: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull, reason: 'bar overflows');
      final bar = t.getRect(find.byKey(const ValueKey('trip-bar-details')));
      if (text <= 1.5) expect(bar.height, 76, reason: 'unchanged at $text');
      for (final key in const [
        'trip-bar-instruction',
        'trip-bar-next-address',
      ]) {
        final r = t.getRect(find.byKey(ValueKey(key)));
        expect(r.top, greaterThanOrEqualTo(bar.top - 0.5), reason: key);
        expect(r.bottom, lessThanOrEqualTo(bar.bottom + 0.5), reason: key);
      }
    });
  }
}
