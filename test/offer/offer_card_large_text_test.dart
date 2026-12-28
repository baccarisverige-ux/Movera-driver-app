import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L-DRIVER-LARGE-TEXT, the offer card on a trip: with large text the whole
/// price with its currency is on one line, the pickup and trip minutes are in
/// view, and "Accept" and "Deny" are whole, on one line, free to tap.
class _Loc implements DriverLocationRepository {
  final updates = StreamController<DriverLocation>.broadcast();
  @override
  Future<DriverLocation> getCurrentPosition() async => _fix();
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      updates.stream;
}

DriverLocation _fix() => DriverLocation(
  point: const GeoPoint(59.3279, 18.0615),
  measuredAt: DateTime.now(),
  accuracyMeters: 5,
);

/// The real Roboto: the test font is far wider and would cut everything.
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

Future<_Loc> _openOffer(
  WidgetTester t,
  Size size,
  double text, [
  String lang = 'en',
]) async {
  await DriverLanguage.choose(lang);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final location = _Loc();
  await t.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        navigatorObservers: [driverRouteObserver],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: AcceptRide(
          locationRepository: location,
          initialStage: ActiveRideStage.onTrip,
          waitNow: () => t.binding.clock.now(),
        ),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  await t.pump(const Duration(milliseconds: 2600));
  expect(find.byKey(_card), findsOneWidget);
  return location;
}

Future<void> _close(WidgetTester t, _Loc location) async {
  await t.pumpWidget(const SizedBox.shrink());
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  await location.updates.close();
}

const _card = ValueKey<String>('on-trip-radar-offer-button');

/// The one paragraph inside the card whose text starts with [start].
RenderParagraph _paragraph(WidgetTester t, bool Function(String) match) {
  final found = find
      .descendant(of: find.byKey(_card), matching: find.byType(RichText))
      .evaluate()
      .map((e) => e.renderObject! as RenderParagraph)
      .where((p) => match(p.text.toPlainText()))
      .toList();
  expect(found, hasLength(1));
  return found.single;
}

/// Whole, on one line: not cut, not wrapped.
void _oneWholeLine(RenderParagraph p) {
  expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
  final lines = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
  );
  final tops = lines.map((b) => b.top.round()).toSet();
  expect(tops, hasLength(1), reason: '${p.text.toPlainText()} wraps');
}

/// [f] lies wholly on screen and inside the card.
void _inView(WidgetTester t, Finder f, Size size, String what) {
  final r = t.getRect(f);
  // What scrolls is seen only through the scroll view's window.
  final window = find.ancestor(
    of: f,
    matching: find.byType(SingleChildScrollView),
  );
  final card = window.evaluate().isEmpty
      ? t.getRect(find.byKey(_card))
      : t.getRect(window.first);
  expect(r.top, greaterThanOrEqualTo(card.top - 0.5), reason: what);
  expect(r.bottom, lessThanOrEqualTo(card.bottom + 0.5), reason: what);
  // The Accept bar now reaches the phone's edge (wnext1): the same half
  // point for rounding as the two lines above.
  expect(r.bottom, lessThanOrEqualTo(size.height + 0.5), reason: what);
}

void main() {
  setUpAll(_fonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    WaybillStore.reset();
    ExclusiveAnswers.instance.reset();
    DriverOfferRules.current = const DriverOfferRules(autoOffline: false);
  });
  tearDown(() {
    WaybillStore.reset();
    DriverOfferRules.current = const DriverOfferRules();
  });

  // L-OFFER-TEST-TOLERANT, L-ACCEPT-BREAKS-SV-FR, L-OFFER-MINUTES-SV-FR:
  // in sv, fr and en; any error (an overflow included) fails the test.
  double labelHeight(WidgetTester t, String key) => t
      .renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(ValueKey<String>(key)),
          matching: find.byType(RichText),
        ),
      )
      .size
      .height;

  for (final lang in const ['sv', 'fr', 'en']) {
    for (final size in const [Size(320, 568), Size(375, 667), Size(390, 844)]) {
      for (final text in const [1.95, 2.0, 3.12]) {
        final name =
            '$lang ${size.width.toInt()}x${size.height.toInt()} text $text';
        testWidgets('$name: whole price, minutes in view, buttons whole', (
          t,
        ) async {
          // The button words at text 1.0: never drawn smaller than that.
          var location = await _openOffer(t, size, 1.0, lang);
          // Owner 24 Dec (wnext1): Deny is the × at the top right, no
          // words; Accept is the blue bar.
          final normal = {
            'on-trip-radar-match-next': labelHeight(
              t,
              'on-trip-radar-match-next',
            ),
          };
          expect(t.takeException(), isNull);
          await _close(t, location);
          location = await _openOffer(t, size, text, lang);
          final price = _paragraph(
            t,
            (s) => RegExp(r'^\d[\d\s.,]*\s?kr$').hasMatch(s.trim()),
          );
          _oneWholeLine(price);
          // Both minute lines: whole (the number never cut off), in view.
          final minutes = find.descendant(
            of: find.byKey(_card),
            matching: find.byWidgetPredicate(
              (w) => w is Text && RegExp(r'\d+\s?min').hasMatch(w.data ?? ''),
            ),
          );
          expect(minutes, findsAtLeastNWidgets(2));
          for (final m in minutes.evaluate().take(2)) {
            final f = find.byWidget(m.widget);
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: f, matching: find.byType(RichText)),
            );
            final words = (m.widget as Text).data!;
            expect(p.didExceedMaxLines, isFalse, reason: '$words cut');
            // In view from text 2.0 up (job 4); at 1.95 the card scrolls
            // as on live, but the number is never cut.
            if (text >= 2.0) _inView(t, f, size, words);
          }
          for (final key in normal.keys) {
            final button = find.byKey(ValueKey<String>(key));
            _inView(t, button, size, key);
            final label = t.renderObject<RenderParagraph>(
              find.descendant(of: button, matching: find.byType(RichText)),
            );
            _oneWholeLine(label);
            final drawn = t
                .getRect(
                  find.descendant(of: button, matching: find.byType(RichText)),
                )
                .height;
            expect(
              drawn,
              greaterThanOrEqualTo(normal[key]! - 0.5),
              reason: '$key smaller than at text 1.0',
            );
            expect(
              t
                  .hitTestOnBinding(t.getCenter(button))
                  .path
                  .any((e) => e.target == t.renderObject(button)),
              isTrue,
              reason: '$key free to tap',
            );
          }
          // The × (Deny): in view, 48 pt to touch, free to tap.
          final deny = find.byKey(const ValueKey('on-trip-radar-deny'));
          _inView(t, deny, size, 'deny');
          expect(t.getSize(deny), const Size.square(48));
          expect(
            t
                .hitTestOnBinding(t.getCenter(deny))
                .path
                .any((e) => e.target == t.renderObject(deny)),
            isTrue,
            reason: 'deny free to tap',
          );
          expect(t.takeException(), isNull);
          await _close(t, location);
        });
      }
    }
  }

  // Job 19 (a): at 320 x 568 between text 1.5 and 2.0 both minute lines
  // are in sight without a scroll; the price and the buttons stay whole.
  for (final lang in const ['sv', 'fr', 'en']) {
    for (final text in const [1.6, 1.8, 1.95]) {
      testWidgets('job 19 (a) $lang 320x568 text $text: minutes in sight', (
        t,
      ) async {
        const size = Size(320, 568);
        final location = await _openOffer(t, size, text, lang);
        _oneWholeLine(
          _paragraph(
            t,
            (s) => RegExp(r'^\d[\d\s.,]*\s?kr$').hasMatch(s.trim()),
          ),
        );
        final minutes = find.descendant(
          of: find.byKey(_card),
          matching: find.byWidgetPredicate(
            (w) => w is Text && RegExp(r'\d+\s?min').hasMatch(w.data ?? ''),
          ),
        );
        expect(minutes, findsAtLeastNWidgets(2));
        for (final m in minutes.evaluate().take(2)) {
          _inView(t, find.byWidget(m.widget), size, (m.widget as Text).data!);
        }
        final accept = find.byKey(const ValueKey('on-trip-radar-match-next'));
        _inView(t, accept, size, 'accept');
        _oneWholeLine(
          t.renderObject<RenderParagraph>(
            find.descendant(of: accept, matching: find.byType(RichText)),
          ),
        );
        final deny = find.byKey(const ValueKey('on-trip-radar-deny'));
        _inView(t, deny, size, 'deny');
        expect(t.getSize(deny), const Size.square(48));
        expect(t.takeException(), isNull);
        await _close(t, location);
      });
    }
  }

  // Job 19 (b): French at 390 wide from text 2.0: the trip minutes keep
  // their number and unit together ("16" and "min" never on two lines).
  for (final text in const [2.0, 2.5, 3.12]) {
    testWidgets('job 19 (b) fr 390x844 text $text: "16 min" stays together', (
      t,
    ) async {
      final location = await _openOffer(t, const Size(390, 844), text, 'fr');
      // Owner 24 Dec (wnext1): "Drop-off" with "16 min" at its end.
      final p = _paragraph(t, (s) => s.trim() == '16 min');
      _oneWholeLine(p);
      final s = p.text.toPlainText();
      final unit = RegExp(r'(\d+)\s(min)').firstMatch(s)!;
      final number = p.getBoxesForSelection(
        TextSelection(baseOffset: unit.start, extentOffset: unit.end - 4),
      );
      final word = p.getBoxesForSelection(
        TextSelection(baseOffset: unit.end - 3, extentOffset: unit.end),
      );
      expect(number.last.top.round(), word.first.top.round(), reason: s);
      expect(t.takeException(), isNull);
      await _close(t, location);
    });
  }

  // Job 19 (c): the black top of the ride (decision 318: one part) at text
  // 3.12 never cuts its own text.
  for (final lang in const ['sv', 'fr', 'en']) {
    testWidgets('job 19 (c) $lang 390x844 text 3.12: the black top is whole', (
      t,
    ) async {
      final location = await _openOffer(t, const Size(390, 844), 3.12, lang);
      final strip = find.byKey(const ValueKey('ride-top-black'));
      expect(strip, findsOneWidget);
      final texts = find
          .descendant(of: strip, matching: find.byType(RichText))
          .evaluate()
          .map((e) => e.renderObject! as RenderParagraph)
          .where((p) => p.attached && p.text.toPlainText().trim().isNotEmpty)
          .toList();
      expect(texts, isNotEmpty);
      for (final p in texts) {
        final need = p.getMinIntrinsicHeight(p.size.width);
        expect(
          p.size.height,
          greaterThanOrEqualTo(need - 0.5),
          reason: '${p.text.toPlainText()} cut',
        );
        expect(p.didExceedMaxLines, isFalse);
      }
      expect(t.takeException(), isNull);
      await _close(t, location);
    });
  }
}
