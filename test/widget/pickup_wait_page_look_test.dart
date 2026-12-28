import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/presentation/driver/accept%20ride/waiting_time_sheet.dart';

import '../plan/_logo_map.dart';
import '../price_display/live_fake.dart';

/// PICKUP WAIT PAGE (approved by the owner 2026-12-24, wwait9.png and
/// wwait9b.png): today's page; the circle with its hand, the Wait time card
/// when it runs and Close are blue, three texts are not shown, and the sheet
/// is as high as its content.
const _blue = Color(0xFF058CFF);
const _ink = Color(0xFF1C242C);
const _red = Color(0xFF9E2B33);

const _terms = WaitingTerms(
  freeMinutes: 5,
  perMinute: Money(minorUnits: 1226, currency: 'SEK'),
  noShowAfterMinutes: 6,
  noShowFee: Money(minorUnits: 6500, currency: 'SEK'),
  driverShareNoShowPercent: 80,
);

final _shot = GlobalKey();
final _sheet = find.byKey(const ValueKey<String>('waiting-time-sheet'));

Future<void> _open(
  WidgetTester tester,
  int seconds, {
  bool stop = false,
  Size size = const Size(402, 874),
  double text = 1,
  double home = 34,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = FakeViewPadding(top: 59, bottom: home)
    ..viewPadding = FakeViewPadding(top: 59, bottom: home);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  late BuildContext page;
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.light(useMaterial3: true),
        home: Builder(
          builder: (context) {
            page = context;
            return const ColoredBox(color: Color(0xFF8FA39A));
          },
        ),
      ),
    ),
  );
  showWaitingTimeSheet(
    page,
    readSeconds: () => seconds,
    fullyPaid: stop,
    terms: _terms,
    cancelAfterArrivedIsNoShow: !stop,
    noShowAt: stop ? null : DateTime.utc(2026, 12, 24, 10, 46),
    noShowDriverShare: const Money(minorUnits: 5200, currency: 'SEK'),
    onNoShow: stop ? null : () {},
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _picture(WidgetTester tester, String name) async {
  final box =
      _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/wait_page/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _end(WidgetTester tester) => tester.pumpWidget(const SizedBox());

/// The outline of the card with this title.
Color _outline(WidgetTester tester, String title) {
  final box = tester.widget<Container>(
    find.ancestor(of: find.text(title), matching: find.byType(Container)).first,
  );
  return ((box.decoration! as BoxDecoration).border! as Border).top.color;
}

List<Color?> _now(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.text(tr.now))) t.style?.color,
];

Finder get _clock => find.descendant(
  of: find.byType(WaitingClock),
  matching: find.byType(CustomPaint),
);

void main() {
  setUpAll(loadRealFonts);
  setUp(installLive);
  tearDown(uninstallLive);

  for (final (name, seconds, stop, digits) in const [
    ('included', 265, false, '4:25'),
    ('waiting', 330, false, '5:30'),
    ('no_show', 370, false, '6:10'),
    ('stop_wait', 95, true, '1:35'),
  ]) {
    testWidgets('$name: circle and hand blue, the time in ink', (tester) async {
      await _open(tester, seconds, stop: stop);
      await _picture(tester, name);
      expect(
        _clock,
        paints
          ..circle(color: const Color(0xFFE6E8EA))
          ..arc(color: _blue)
          ..line(color: _blue.withValues(alpha: 0.9)),
      );
      expect(tester.widget<Text>(find.text(digits)).style?.color, _ink);
      await _end(tester);
    });

    testWidgets('$name: Close is blue and the three texts are not shown', (
      tester,
    ) async {
      await _open(tester, seconds, stop: stop);
      final close = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(close.style?.backgroundColor?.resolve({}), _blue);
      expect(find.byKey(const ValueKey('waiting-driver-share')), findsNothing);
      expect(
        find.byKey(const ValueKey('waiting-cancel-after-arrived')),
        findsNothing,
      );
      expect(find.text(tr.amountsCanChangeWithTaxesAnd), findsNothing);
      await _end(tester);
    });

    testWidgets('$name: as high as its content, Close above the home line', (
      tester,
    ) async {
      await _open(tester, seconds, stop: stop);
      final sheet = tester.getRect(_sheet);
      final close = tester.getRect(find.byType(FilledButton));
      expect(sheet.bottom, 874);
      expect(sheet.bottom - close.bottom, 34);
      final list = tester.state<ScrollableState>(
        find.descendant(of: _sheet, matching: find.byType(Scrollable)),
      );
      expect(list.position.maxScrollExtent, 0, reason: 'all of it is seen');
      expect(sheet.height, lessThan(874 * 0.92 - 1));
      // No empty room between the last card and the buttons.
      final last = tester.getRect(find.text(stop ? tr.waitTime : tr.noShow));
      final first = seconds >= 360
          ? tester.getRect(find.byType(OutlinedButton))
          : close;
      expect(first.top - last.bottom, lessThan(70));
      await _end(tester);
    });
  }

  testWidgets('the cards: black, then blue; no-show stays red', (tester) async {
    await _open(tester, 265);
    expect(_outline(tester, tr.includedTime), _ink);
    expect(_now(tester), [_ink]);
    await _end(tester);
    await _open(tester, 330);
    expect(_outline(tester, tr.waitTime), _blue);
    expect(_now(tester), [const Color(0xFF0079E6)]);
    await _end(tester);
    await _open(tester, 370);
    expect(_outline(tester, tr.waitTime), _blue);
    expect(_outline(tester, tr.noShow), _red);
    expect(_now(tester), [const Color(0xFF0079E6), _red]);
    expect(find.text(tr.riderDidnTShow), findsOneWidget);
    await _end(tester);
  });

  testWidgets('small phone and large text: scrolls, Close is always there', (
    tester,
  ) async {
    for (final (name, size, text) in const [
      ('small_320', Size(320, 568), 1.0),
      ('text_2', Size(402, 874), 2.0),
      ('small_text_3', Size(320, 568), 3.12),
    ]) {
      await _open(tester, 370, size: size, text: text, home: 0);
      await _picture(tester, name);
      expect(tester.takeException(), isNull, reason: name);
      // The whole time inside its circle, on one line.
      final time = tester.getRect(find.text('6:10'));
      final ring = tester.getRect(find.byType(WaitingClock));
      expect(ring.contains(time.topLeft), isTrue, reason: name);
      expect(ring.contains(time.bottomRight), isTrue, reason: name);
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(
                of: find.text('6:10'),
                matching: find.byType(RichText),
              ),
            )
            .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 4),
            )
            .map((b) => b.top)
            .toSet(),
        hasLength(1),
        reason: name,
      );
      final close = tester.getRect(find.byType(FilledButton));
      expect(close.bottom, size.height - 16, reason: name);
      expect(
        tester.getRect(_sheet).height,
        lessThanOrEqualTo(size.height * .92),
      );
      await tester.scrollUntilVisible(
        find.text(tr.noShow),
        40,
        scrollable: find.descendant(
          of: _sheet,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pump();
      expect(find.text(tr.noShow).hitTestable(), findsOneWidget, reason: name);
      await _picture(tester, '${name}_end');
      await _end(tester);
    }
  });

  testWidgets('the finished "Included time" card is grey, title, amount and '
      'Done; while it runs it is ink', (tester) async {
    Color? of(String text) =>
        tester.widget<Text>(find.text(text).first).style?.color;
    const grey = Color(0xFF7D898F);
    await _open(tester, 330);
    expect(of(tr.includedTime), grey);
    expect(of('5 min'), grey);
    expect(of(tr.done), grey);
    await _end(tester);
    await _open(tester, 265);
    expect(of(tr.includedTime), _ink);
    expect(of('5 min'), _ink);
    await _end(tester);
  });
}
