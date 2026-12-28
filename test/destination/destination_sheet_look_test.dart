// Owner 2026-12-25 (Rules plan/pictures/driver-home/driver-destination-3.png,
// "Yes, build it like this"): the page Destination opens as a sheet in the
// look of the on trip sheet. Same words, keys and behaviour as before.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ride_sheet/ride_letters.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

DestinationPlace _place(String name, String rest, [int i = 0]) =>
    DestinationPlace(
      id: 'p-$name',
      name: name,
      address: rest.isEmpty ? name : '$name, $rest',
      position: GeoPoint(59.3 + i / 100, 18),
    );

final _found = [
  _place('Sergels torg 1', '111 57 Stockholm, Sverige'),
  _place('Sergelgatan', '111 57 Stockholm, Sverige', 1),
  _place('Sergels väg', '217 57 Malmö, Sverige', 2),
];

class _Search implements DestinationSearch {
  _Search({this.places, this.fails = false, this.answer, this.resolved});

  final List<DestinationPlace>? places;
  final bool fails;
  final Completer<List<DestinationPlace>>? answer;
  final Completer<DestinationPlace?>? resolved;

  @override
  Future<List<DestinationPlace>> search(String query, {GeoPoint? near}) async {
    if (fails) throw StateError('no network');
    return answer?.future ?? places ?? _found;
  }

  @override
  Future<DestinationPlace?> resolve(DestinationPlace place) async =>
      resolved == null ? place : resolved!.future;
}

class _Opened {
  DriverDestinationResult? result;
  bool closed = false;
}

/// A page with one button; the picker opens over it as the app opens it.
Future<_Opened> _open(
  WidgetTester tester, {
  DestinationSearch? search,
  Size size = const Size(402, 874),
  double top = 59,
  double bottom = 34,
  double text = 1,
  bool still = false,
  List<DestinationPlace> recent = const [],
}) async {
  SharedPreferences.setMockInitialValues({
    if (recent.isNotEmpty)
      RecentDestinations.key: jsonEncode([for (final r in recent) r.toJson()]),
  });
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = FakeViewPadding(top: top, bottom: bottom)
    ..viewPadding = FakeViewPadding(top: top, bottom: bottom);
  addTearDown(tester.view.reset);
  final opened = _Opened();
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [driverRouteObserver],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(text),
          disableAnimations: still,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                opened.result = await DriverDestinationPicker.open(
                  context,
                  search: search ?? _Search(),
                );
                opened.closed = true;
              },
              child: const Text('the page behind'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('the page behind'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  return opened;
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(_key('destination-search'), words);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

void main() {
  setUpAll(loadRideLetters);
  setUp(() => DriverAppTexts.language = 'sv');
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('a sheet over the dimmed page: handle, round back button, the '
      'title in the middle with its line under it', (tester) async {
    await _open(tester);
    // The page behind stays, dimmed.
    expect(find.text('the page behind'), findsOneWidget);
    final sheet = tester.getRect(_key('destination-sheet'));
    expect(sheet.top, inInclusiveRange(59, 72));
    expect(sheet.bottom, 874);
    final handle = tester.getRect(_key('destination-sheet-handle'));
    expect(handle.center.dx, closeTo(201, .5));
    expect(handle.top - sheet.top, closeTo(8.7, .5));

    final title = tester.getRect(find.text('Destination'));
    final under = tester.getRect(find.text('Välj en adress'));
    expect(title.center.dx, closeTo(201, .5));
    expect(under.center.dx, closeTo(201, .5));
    expect(under.top, greaterThanOrEqualTo(title.bottom - 1));
    final back = tester.getRect(_key('destination-picker-back'));
    expect(back.shortestSide, greaterThanOrEqualTo(44));
    expect(back.left, lessThan(20));

    // White head on the grey ground, white round field.
    expect(
      tester.widget<Material>(_key('destination-sheet')).color,
      RideSheet.grey,
    );
    final field = tester.getRect(_key('destination-search-field'));
    expect(field.height, closeTo(49, 1));
    expect(field.left, closeTo(16.2, .3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pulling the handle down closes it with nothing chosen; a short '
      'pull comes back', (tester) async {
    final opened = await _open(tester);
    final before = tester.getTopLeft(_key('destination-sheet'));
    await tester.timedDrag(
      _key('destination-sheet-handle'),
      const Offset(0, 90),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(opened.closed, isFalse);
    expect(tester.getTopLeft(_key('destination-sheet')), before);

    await tester.timedDrag(
      _key('destination-sheet-handle'),
      const Offset(0, 520),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(opened.closed, isTrue);
    expect(opened.result, isNull);
    expect(find.byType(DriverDestinationPicker), findsNothing);
    expect(find.text('the page behind'), findsOneWidget);
  });

  testWidgets('a quick flick on the handle closes it too', (tester) async {
    final opened = await _open(tester);
    await tester.fling(
      _key('destination-sheet-handle'),
      const Offset(0, 120),
      1500,
    );
    await tester.pumpAndSettle();
    expect(opened.closed, isTrue);
  });

  for (final way in ['button', 'system']) {
    testWidgets('back ($way) closes it, as before', (tester) async {
      final opened = await _open(tester);
      if (way == 'button') {
        await tester.tap(_key('destination-picker-back'));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(opened.closed, isTrue);
      expect(opened.result, isNull);
    });
  }

  testWidgets('it still counts as a full screen: Home and the ride pause under '
      'it and an Exclusive offer can close it', (tester) async {
    final heard = <String>[];
    final cover = PageCover(
      covered: () => heard.add('covered'),
      uncovered: () => heard.add('uncovered'),
    );
    await _open(tester);
    await tester.tap(_key('destination-picker-back'));
    await tester.pumpAndSettle();
    final page = ModalRoute.of(tester.element(find.text('the page behind')))!;
    driverRouteObserver.pages.subscribe(cover, page);
    addTearDown(() => driverRouteObserver.pages.unsubscribe(cover));
    heard.clear();
    await tester.tap(find.text('the page behind'));
    await tester.pumpAndSettle();
    expect(heard, ['covered']);
    await tester.tap(_key('destination-picker-back'));
    await tester.pumpAndSettle();
    expect(heard, ['covered', 'uncovered']);
  });

  testWidgets('his recent places: one white card, the clock, and the address '
      'does not say the name twice', (tester) async {
    await _open(
      tester,
      recent: [_place('Arlanda Airport (ARN)', 'Stockholm-Arlanda, Sverige')],
    );
    expect(find.text('Dina senaste destinationer'), findsOneWidget);
    expect(find.text('Arlanda Airport (ARN)'), findsOneWidget);
    expect(find.text('Stockholm-Arlanda, Sverige'), findsOneWidget);
    expect(_key('destination-card'), findsOneWidget);
    expect(_key('destination-icon-recent'), findsOneWidget);
    // The small line with the trip sheet's arrow, only while nothing is typed.
    expect(find.text('Resor åt ditt håll'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == RideSheet.car,
      ),
      findsOneWidget,
    );
    await _type(tester, 'Sergels');
    expect(find.text('Resor åt ditt håll'), findsNothing);
  });

  testWidgets('results: the count, one card, a pin on every row; the whole '
      'address goes back as before', (tester) async {
    final opened = await _open(tester);
    await _type(tester, 'Sergels');
    expect(find.text('Resultat'), findsOneWidget);
    expect(find.text('3 träffar'), findsOneWidget);
    expect(_key('destination-card'), findsOneWidget);
    expect(_key('destination-icon-place'), findsNWidgets(3));
    expect(find.text('111 57 Stockholm, Sverige'), findsNWidgets(2));
    await tester.tap(find.text('Sergels torg 1'));
    await tester.pumpAndSettle();
    expect(opened.result?.name, 'Sergels torg 1');
    expect(opened.result?.address, 'Sergels torg 1, 111 57 Stockholm, Sverige');
    expect(
      (await RecentDestinations.load()).single.address,
      'Sergels torg 1, 111 57 Stockholm, Sverige',
    );
  });

  testWidgets('a place whose address is only its name has one line', (
    tester,
  ) async {
    await _open(tester, search: _Search(places: [_place('Södertälje', '')]));
    await _type(tester, 'söd');
    expect(find.text('Södertälje'), findsOneWidget);
  });

  testWidgets('empty, nothing found, no connection, loading: today\'s words '
      'in the card', (tester) async {
    await _open(tester);
    expect(find.text('Sök efter en adress'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('destination-card'),
        matching: find.text('Sök efter en adress'),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await _open(tester, search: _Search(places: const []));
    await _type(tester, 'xyz');
    expect(find.text('Ingen adress hittades'), findsOneWidget);
    expect(find.text('0 träffar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, search: _Search(fails: true));
    await _type(tester, 'xyz');
    expect(find.text('Adressökningen fungerar inte just nu'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final answer = Completer<List<DestinationPlace>>();
    await _open(tester, search: _Search(answer: answer));
    await _type(tester, 'xyz');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    answer.complete(const []);
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('back while a place is still looked up: the late answer never '
      'closes the page behind', (tester) async {
    final late = Completer<DestinationPlace?>();
    final opened = await _open(tester, search: _Search(resolved: late));
    await _type(tester, 'Sergels');
    await tester.tap(find.text('Sergelgatan'));
    await tester.pump();
    await tester.tap(_key('destination-picker-back'));
    await tester.pump();
    late.complete(_found[1]); // the sheet is still on its way down
    await tester.pumpAndSettle();
    expect(opened.result, isNull);
    expect(find.text('the page behind'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduce motion: it is there and gone at once', (tester) async {
    final opened = await _open(tester, still: true);
    await tester.tap(_key('destination-picker-back'));
    await tester.pump();
    await tester.pump();
    expect(opened.closed, isTrue);
    expect(find.byType(DriverDestinationPicker), findsNothing);
  });

  for (final language in ['en', 'sv', 'fr']) {
    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(402, 874), 1.3),
      (Size(402, 874), 3.0),
    ]) {
      testWidgets('$language ${size.width} text $text with the keyboard open: '
          'nothing overflows, the last place comes above the keyboard', (
        tester,
      ) async {
        DriverAppTexts.language = language;
        await _open(tester, size: size, text: text, top: 20, bottom: 0);
        expect(tester.takeException(), isNull);
        await _type(tester, 'Sergels');
        tester.view.viewInsets = const FakeViewPadding(bottom: 253);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final last = find.text('Sergels väg');
        await tester.scrollUntilVisible(
          last,
          60,
          scrollable: find
              .descendant(
                of: _key('destination-scroll'),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(
          tester.getRect(last).bottom,
          lessThanOrEqualTo(size.height - 253),
        );
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the clear button empties the field', (tester) async {
    await _open(tester);
    await _type(tester, 'Sergels');
    await tester.tap(_key('destination-search-clear'));
    await tester.pump();
    expect(find.text('Sergels torg 1'), findsNothing);
    expect(find.text('Resor åt ditt håll'), findsOneWidget);
  });

  testWidgets('the time and battery are light over the dark part', (
    tester,
  ) async {
    await _open(tester);
    final style = tester
        .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.ancestor(
            of: _key('destination-sheet'),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        )
        .first
        .value;
    expect(style.statusBarIconBrightness, Brightness.light);
  });
}
