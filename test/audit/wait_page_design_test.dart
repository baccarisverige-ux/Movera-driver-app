// Owner 24 Dec (wwait9, wwait9b): today's pickup wait page with the blue of
// the new design. The circle and its hand #058CFF; the Wait time card's
// tone when Now #058CFF (the word Now #0079E6) instead of green; Close
// #058CFF; three texts away (the driver's share line, the
// cancelling-counts-as-no-show note, the amounts-can-change line). The
// no-show red, "Rider didn't show", the pickup rule line, the stop wait and
// every state stay. The sheet is as high as its content.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/presentation/driver/accept ride/waiting_time_sheet.dart';

const _blue = Color(0xFF058CFF);
const _nowWord = Color(0xFF0079E6);
const _red = Color(0xFF9E2B33);

const _terms = WaitingTerms(
  freeMinutes: 5,
  perMinute: Money(minorUnits: 1226, currency: 'SEK'),
  noShowAfterMinutes: 5,
  noShowFee: Money(minorUnits: 6500, currency: 'SEK'),
  driverShareNoShowPercent: 80,
  ruleLabels: ['Airport'],
);

Future<void> _open(
  WidgetTester tester,
  int seconds, {
  Size size = const Size(402, 874),
  bool paid = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final nav = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('Trip')),
      ),
    ),
  );
  showWaitingTimeSheet(
    nav.currentContext!,
    readSeconds: () => seconds,
    terms: _terms,
    fullyPaid: paid,
    cancelAfterArrivedIsNoShow: true,
    noShowDriverShare: const Money(minorUnits: 5200, currency: 'SEK'),
    onNoShow: () {},
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// The clock's painter: its ring and hand colour.
Color _ringTone(WidgetTester tester) {
  final paint = tester
      .widgetList<CustomPaint>(
        find.descendant(
          of: find.byKey(const ValueKey('waiting-time-sheet')),
          matching: find.byType(CustomPaint),
        ),
      )
      .map((p) => p.painter)
      .firstWhere((p) => p.runtimeType.toString() == '_ClockPainter');
  return (paint as dynamic).tone as Color;
}

Color _textColor(WidgetTester tester, Finder f) =>
    tester.widget<Text>(f).style!.color!;

void main() {
  for (final (seconds, phase) in const [
    (265, 'included minutes'),
    (370, 'no-show can be applied'),
  ]) {
    testWidgets('the circle and its hand are blue ($phase)', (tester) async {
      await _open(tester, seconds);
      expect(_ringTone(tester), _blue);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Close is blue', (tester) async {
    await _open(tester, 265);
    final close = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text(tr.close).last,
        matching: find.byType(FilledButton),
      ),
    );
    expect(close.style!.backgroundColor!.resolve({}), _blue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('wait time running: its card is blue, the word Now #0079E6; '
      'no-show keeps its red', (tester) async {
    await _open(tester, 370);
    final nows = find.text(tr.now);
    expect(nows, findsNWidgets(2));
    final colours = [
      for (final e in nows.evaluate()) (e.widget as Text).style!.color,
    ];
    expect(colours, containsAll([_nowWord, _red]));
    expect(colours, isNot(contains(const Color(0xFF146B45))));
    expect(find.text(tr.riderDidnTShow), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the three texts are away, the rule line stays', (tester) async {
    // A tall screen: every line of the page is built.
    await _open(tester, 370, size: const Size(402, 2400));
    expect(find.byKey(const ValueKey('waiting-driver-share')), findsNothing);
    expect(
      find.byKey(const ValueKey('waiting-cancel-after-arrived')),
      findsNothing,
    );
    expect(find.text(tr.amountsCanChangeWithTaxesAnd), findsNothing);
    expect(find.text(tr.cancelAfterArrivedNote), findsNothing);
    expect(find.byKey(const ValueKey('waiting-rule')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the sheet is as high as its content', (tester) async {
    // A tall screen, so the content fits: the sheet ends where it ends.
    await _open(tester, 265, size: const Size(402, 1400));
    final sheet = tester.getRect(
      find.byKey(const ValueKey('waiting-time-sheet')),
    );
    expect(sheet.bottom, 1400);
    expect(sheet.height, lessThan(1400 * 0.92 - 100));
    final close = tester.getRect(find.text(tr.close).last);
    expect(sheet.bottom - close.bottom, lessThan(60));
    final list = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const ValueKey('waiting-time-sheet')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(list.position.maxScrollExtent, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the stop wait stays: every minute paid', (tester) async {
    await _open(tester, 90, paid: true);
    expect(find.text(tr.stopWait), findsOneWidget);
    expect(find.text(tr.everyMinuteIsPaid), findsOneWidget);
    expect(_textColor(tester, find.text(tr.stopWait)), isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
