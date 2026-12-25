// Owner 2026-12-25 (approved film pull-up-end-6-ressort-small): pulled
// further up at its end, a page follows with resistance, a ring with a
// spring fills, and at the maximum it goes back by itself.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/movera_scroll_behavior.dart';
import 'package:movera/core/pull_up_end.dart';

void main() {
  late List<String> felt;

  setUp(() {
    felt = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            felt.add('${call.arguments}'.split('.').last);
          }
          return null;
        });
  });

  Widget rows([int count = 30]) => Column(
    children: [
      for (var i = 0; i < count; i++) SizedBox(height: 50, child: Text('r$i')),
    ],
  );

  Future<void> show(
    WidgetTester tester,
    Widget body, {
    bool still = false,
    Widget? bar,
  }) => tester.pumpWidget(
    MaterialApp(
      scrollBehavior: const MoveraScrollBehavior(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: child!,
      ),
      home: Scaffold(body: body, bottomNavigationBar: bar),
    ),
  );

  double top(WidgetTester tester, String row) =>
      tester.getTopLeft(find.text(row)).dy;

  Future<TestGesture> touch(WidgetTester tester, [double y = 500]) =>
      tester.startGesture(Offset(200, y));

  Future<void> up(WidgetTester tester, TestGesture finger, double way) async {
    for (var done = 0.0; done < way; done += 5) {
      await finger.moveBy(const Offset(0, -5));
      await tester.pump();
    }
  }

  test('the numbers of the film', () {
    expect(PullUpFilm.full, closeTo(117.25, .01));
    expect(PullUpFilm.pull(260.5), closeTo(PullUpFilm.full, .5));
    expect(PullUpFilm.fill(PullUpFilm.full), 1);
    expect(PullUpFilm.fill(28.475), closeTo(0, .001));
    // 35 points across at the maximum, as the owner approved it.
    expect(78 * .56 * PullUpFilm.scale, closeTo(36.6, .1));
  });

  testWidgets('it follows, slower and slower; let go early it goes back '
      'without the firm vibration', (tester) async {
    final c = ScrollController();
    await show(tester, ListView(controller: c, children: [rows()]));
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pump();
    final end = c.offset, before = top(tester, 'r29');
    final finger = await touch(tester);
    await up(tester, finger, 60);
    final first = before - top(tester, 'r29');
    expect(first, inInclusiveRange(20, 60));
    await up(tester, finger, 60);
    final second = before - top(tester, 'r29') - first;
    expect(second, inExclusiveRange(5, first));
    expect(c.offset, end, reason: 'the scroll position never passes its end');
    await finger.up();
    await tester.pumpAndSettle();
    expect(top(tester, 'r29'), before);
    expect(felt, everyElement('lightImpact'));
    expect(felt, isNotEmpty);
  });

  testWidgets('at the maximum it goes back by itself, the finger still down, '
      'and does nothing more until a new touch', (tester) async {
    final c = ScrollController();
    await show(tester, ListView(controller: c, children: [rows()]));
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pump();
    final before = top(tester, 'r29');
    final finger = await touch(tester);
    await up(tester, finger, 300);
    expect(felt, ['lightImpact', 'lightImpact', 'lightImpact', 'mediumImpact']);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(top(tester, 'r29'), before);
    await up(tester, finger, 100);
    expect(top(tester, 'r29'), before);
    expect(felt, hasLength(4));
    await finger.up();
    await tester.pumpAndSettle();
    final again = await touch(tester);
    await up(tester, again, 100);
    expect(top(tester, 'r29'), lessThan(before));
    await again.up();
    await tester.pumpAndSettle();
    expect(top(tester, 'r29'), before);
  });

  testWidgets('the finger goes down again: it follows back', (tester) async {
    final c = ScrollController();
    await show(tester, ListView(controller: c, children: [rows()]));
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pump();
    final finger = await touch(tester);
    await up(tester, finger, 100);
    final low = top(tester, 'r29');
    for (var i = 0; i < 150; i++) {
      final was = top(tester, 'r29');
      await finger.moveBy(const Offset(0, 1));
      await tester.pump();
      expect(top(tester, 'r29') - was, inInclusiveRange(0, 1.001));
    }
    // First the pull, then the list, never faster than the finger.
    expect(top(tester, 'r29'), greaterThan(low));
    await finger.up();
    await tester.pumpAndSettle();
    expect(felt, everyElement('lightImpact'));
  });

  testWidgets('a throw that reaches the end does not pull', (tester) async {
    await show(tester, ListView(children: [rows()]));
    await tester.fling(find.text('r5'), const Offset(0, -300), 8000);
    await tester.pumpAndSettle();
    expect(find.text('r29'), findsOneWidget);
    expect(felt, isEmpty);
  });

  for (final primary in [true, false]) {
    testWidgets(
      'a short page too; its top never moves down (${primary ? 'takes' : 'takes no'} finger itself)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        await show(tester, ListView(primary: primary, children: [rows(3)]));
        final before = top(tester, 'r2');
        final finger = await touch(tester, 100);
        await up(tester, finger, 80);
        expect(top(tester, 'r2'), lessThan(before - 20));
        await finger.moveBy(const Offset(0, 300));
        await tester.pump();
        expect(top(tester, 'r2'), before);
        await finger.up();
        await tester.pumpAndSettle();
        expect(top(tester, 'r2'), before);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }

  testWidgets('a sheet with little in it: up pulls, down still closes it', (
    tester,
  ) async {
    await show(tester, const SizedBox());
    showModalBottomSheet<void>(
      context: tester.element(find.byType(Scaffold)),
      builder: (_) => SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(child: rows(5)),
      ),
    );
    await tester.pumpAndSettle();
    final before = top(tester, 'r2');
    var finger = await touch(tester, before + 5);
    await up(tester, finger, 80);
    expect(top(tester, 'r2'), lessThan(before - 20));
    await finger.up();
    await tester.pumpAndSettle();
    expect(top(tester, 'r2'), before);
    finger = await touch(tester, before + 5);
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 200));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('r2'), findsNothing);
  });

  testWidgets('a sheet that can open further opens first', (tester) async {
    final sheet = DraggableScrollableController();
    await show(
      tester,
      DraggableScrollableSheet(
        controller: sheet,
        initialChildSize: .5,
        maxChildSize: .8,
        builder: (_, c) => ListView(controller: c, children: [rows(6)]),
      ),
    );
    final finger = await touch(tester);
    await up(tester, finger, 60);
    expect(sheet.size, greaterThan(.5));
    expect(felt, isEmpty);
    await up(tester, finger, 220);
    expect(sheet.size, closeTo(.8, .001));
    expect(felt, isNotEmpty);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a chat, upside down: its end is at the bottom', (tester) async {
    final c = ScrollController();
    await show(
      tester,
      ListView(controller: c, reverse: true, children: [rows()]),
    );
    final before = top(tester, 'r29');
    var finger = await touch(tester);
    await up(tester, finger, 100);
    expect(top(tester, 'r29'), lessThan(before - 30));
    await finger.up();
    await tester.pumpAndSettle();
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pump();
    final first = top(tester, 'r0');
    finger = await touch(tester, 100);
    await finger.moveBy(const Offset(0, 300));
    await tester.pump();
    expect(top(tester, 'r0'), first, reason: 'its top does not move');
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: nothing moves, the vibrations stay', (
    tester,
  ) async {
    final c = ScrollController();
    await show(
      tester,
      ListView(controller: c, children: [rows()]),
      still: true,
    );
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pump();
    final before = top(tester, 'r29');
    final finger = await touch(tester);
    await up(tester, finger, 300);
    expect(top(tester, 'r29'), before);
    expect(felt.last, 'mediumImpact');
    expect(felt, hasLength(4));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a bottom button stays where it is and is not covered', (
    tester,
  ) async {
    final c = ScrollController();
    await show(
      tester,
      ListView(controller: c, children: [rows()]),
      bar: const SizedBox(key: Key('bar'), height: 60),
    );
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pump();
    final bar = tester.getRect(find.byKey(const Key('bar')));
    final finger = await touch(tester);
    await up(tester, finger, 150);
    expect(tester.getRect(find.byKey(const Key('bar'))), bar);
    expect(tester.getRect(find.byType(PullUpEnd)).bottom, bar.top);
    await finger.up();
    await tester.pumpAndSettle();
  });

  group('never', () {
    Future<void> pullOn(WidgetTester tester, Finder on) async {
      final finger = await tester.startGesture(tester.getCenter(on));
      await up(tester, finger, 200);
      await finger.up();
      await tester.pumpAndSettle();
      expect(felt.where((f) => f == 'mediumImpact'), isEmpty);
    }

    for (final (height, pulls) in const [(159.0, false), (160.0, true)]) {
      testWidgets(
        'a list ${height.toInt()} high: ${pulls ? 'pulls' : 'too low'}'
        ', as in the rider app',
        (tester) async {
          await show(
            tester,
            Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 400,
                height: height,
                child: SingleChildScrollView(child: rows(2)),
              ),
            ),
          );
          final finger = await touch(tester, 130);
          await up(tester, finger, 100);
          expect(felt, pulls ? isNotEmpty : isEmpty);
          await finger.up();
          await tester.pumpAndSettle();
        },
      );
    }

    testWidgets('a wheel', (tester) async {
      await show(
        tester,
        ListWheelScrollView(
          itemExtent: 50,
          children: [for (var i = 0; i < 2; i++) Text('w$i')],
        ),
      );
      await pullOn(tester, find.byType(ListWheelScrollView));
      expect(felt, isEmpty);
    });

    testWidgets('a horizontal list', (tester) async {
      await show(
        tester,
        ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < 3; i++) SizedBox(width: 90, child: Text('h$i')),
          ],
        ),
      );
      final finger = await touch(tester);
      await finger.moveBy(const Offset(-300, 0));
      await tester.pump();
      await up(tester, finger, 200);
      await finger.up();
      await tester.pumpAndSettle();
      expect(felt, isEmpty);
    });

    testWidgets('a text field with many lines', (tester) async {
      await show(
        tester,
        SizedBox(
          height: 200,
          child: TextField(
            expands: true,
            maxLines: null,
            controller: TextEditingController(text: 'a\n' * 30),
          ),
        ),
      );
      await pullOn(tester, find.byType(TextField));
      expect(felt, isEmpty);
    });

    testWidgets('an offer card, or a sheet that is not open yet', (
      tester,
    ) async {
      final open = ValueNotifier(false);
      await show(
        tester,
        PullUpEndGate(
          open: () => open.value,
          child: ListView(children: [rows(3)]),
        ),
      );
      await pullOn(tester, find.text('r1'));
      expect(felt, isEmpty);
      open.value = true;
      final finger = await touch(tester, 100);
      await up(tester, finger, 200);
      expect(felt, isNotEmpty);
      await finger.up();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('Android keeps its own stretch at the top, not at the end', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await show(tester, ListView(children: [rows()]));
    expect(find.byType(StretchingOverscrollIndicator), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
