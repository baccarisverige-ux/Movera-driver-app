// ny-eye-fix (owner, TestFlight 118): the eye on the money island shows the
// money, and tapping it again hides it. Tapping the island elsewhere keeps
// today's cycle (hidden, last trip, today).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../harness/island_money_finder.dart';
import '_helpers.dart';

void main() {
  registerCommonSetUp();

  final eye = find.byKey(const ValueKey<String>('island-eye'));
  Finder face(String key) => find.byKey(ValueKey<String>(key));

  testWidgets('Tapping the eye shows the money, tapping it again hides it', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await wakeIsland(tester);

    expect(face('island-hidden'), findsOneWidget);
    expect(islandMoney('•••• kr'), findsOneWidget);
    expect(
      find.descendant(
        of: eye,
        matching: find.byIcon(Icons.visibility_off_rounded),
      ),
      findsOneWidget,
    );

    // A real finger on the eye: the money shows, the eye opens.
    await tester.tapAt(tester.getCenter(eye));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(face('island-hidden'), findsNothing);
    expect(face('island-last-trip'), findsOneWidget);
    expect(
      find.descendant(of: eye, matching: find.byIcon(Icons.visibility_rounded)),
      findsOneWidget,
    );

    // Again: the money hides, the eye closes.
    await tester.tapAt(tester.getCenter(eye));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(face('island-hidden'), findsOneWidget);
    expect(islandMoney('•••• kr'), findsOneWidget);
    expect(
      find.descendant(
        of: eye,
        matching: find.byIcon(Icons.visibility_off_rounded),
      ),
      findsOneWidget,
    );
    expectNoException(tester);
  });

  testWidgets('The eye on Today hides the money in one tap', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await wakeIsland(tester);
    final launcher = find.byKey(const ValueKey<String>('last-trip-launcher'));

    // Island taps away from the eye keep today's cycle.
    await tester.tapAt(
      tester.getCenter(face('island-hidden')) - const Offset(40, 0),
    );
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(face('island-last-trip'), findsOneWidget);
    tester.widget<InkWell>(launcher).onTap!.call();
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(face('island-today'), findsOneWidget);

    await tester.tapAt(tester.getCenter(eye));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(face('island-hidden'), findsOneWidget);
    expectNoException(tester);
  });
}
