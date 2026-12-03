// Job C (2026-12-01): driver crash "Null check operator used on a null
// value" in RenderSliverMultiBoxAdaptor.childMainAxisPosition, reached from
// KeepAboveKeyboard.reveal() -> Scrollable.ensureVisible on a lazy list
// (audits/driver-sliver-crash-2026-12-01.md). The crash needs a list child
// that was not laid out in the last pass (layoutOffset == null); the tests
// put the list in exactly that state BY HAND (they force it; a real
// keyboard is not needed), then let reveal() run.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';

Widget _page({ScrollController? controller}) {
  final children = <Widget>[
    const TextField(key: ValueKey('first')),
    for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('row $i')),
    const TextField(key: ValueKey('last')),
    KeepAboveKeyboard(
      child: ElevatedButton(onPressed: () {}, child: const Text('Go')),
    ),
  ];
  return MaterialApp(
    home: Scaffold(
      body: ListView(controller: controller, children: children),
    ),
  );
}

/// Forgets the last layout of the list child holding [finder], as the
/// framework does for a child that is recycled or not laid out yet.
void _forgetLayout(WidgetTester tester, Finder finder) {
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    final data = node.parentData;
    if (data is SliverMultiBoxAdaptorParentData) {
      data.layoutOffset = null;
      // As in the app, the next frame lays the list out again.
      node.parent!.markNeedsLayout();
      return;
    }
    node = node.parent;
  }
  fail('no lazy list child above $finder');
}

void _reveal(WidgetTester tester) {
  final state =
      tester.state(find.byType(KeepAboveKeyboard, skipOffstage: false))
          as dynamic;
  state.reveal();
}

void main() {
  testWidgets('focused field not laid out: reveal() does not throw', (
    tester,
  ) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    final controller = ScrollController();
    await tester.pumpWidget(_page(controller: controller));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    await tester.showKeyboard(find.byKey(const ValueKey('last')));
    await tester.pumpAndSettle();
    _forgetLayout(tester, find.byKey(const ValueKey('last')));
    _reveal(tester);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('button not laid out: reveal() does not throw', (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    final controller = ScrollController();
    await tester.pumpWidget(_page(controller: controller));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    await tester.showKeyboard(find.byKey(const ValueKey('last')));
    await tester.pumpAndSettle();
    _forgetLayout(tester, find.byType(KeepAboveKeyboard, skipOffstage: false));
    _reveal(tester);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  // Regression guard: passes on the old code too (not a failing-first test).
  testWidgets(
    'guard: keyboard grows while the focused field is kept alive offscreen',
    (tester) async {
      final controller = ScrollController();
      await tester.pumpWidget(_page(controller: controller));
      await tester.showKeyboard(find.byKey(const ValueKey('first')));
      await tester.pump();
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Still works: the page moved so the focused field is visible again.
      expect(find.byKey(const ValueKey('first')).hitTestable(), findsOneWidget);
    },
  );
}
