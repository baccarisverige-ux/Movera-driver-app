// The pull at the end on the app's own two sheets: the sheet opens first,
// the buttons at the bottom never move and are never covered.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/pull_up_end.dart';

import '../home_sheet/_home.dart' as home;
import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop, topFrames;

void main() {
  late List<String> felt;

  void feel(WidgetTester tester) {
    felt = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          felt.add('${call.arguments}'.split('.').last);
        }
        return null;
      },
    );
  }

  Future<void> up(WidgetTester tester, TestGesture finger, double way) async {
    for (var done = 0.0; done < way; done += 5) {
      await finger.moveBy(const Offset(0, -5));
      await tester.pump(const Duration(milliseconds: 8));
    }
  }

  testWidgets('the trip sheet, wide open: its content pulls, the sheet and '
      'its buttons stay', (tester) async {
    await pumpSheet(tester, (_) => sheetRide(justAccepted: false));
    await pullSheet(tester);
    // Its last line first.
    final scroll = Scrollable.of(
      tester.element(byKey('current-waybill-shortcut')),
    );
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await topFrames(tester, 2);
    feel(tester);
    final top = sheetTop(tester);
    final foot = tester.getRect(byKey('ride-sheet-foot'));
    final waybill = tester.getRect(byKey('current-waybill-shortcut'));
    final finger = await tester.startGesture(Offset(201, top + 200));
    await up(tester, finger, 150);
    await shoot(tester, 'pull-trip-sheet');
    expect(sheetTop(tester), closeTo(top, .5));
    expect(tester.getRect(byKey('ride-sheet-foot')), foot);
    expect(
      tester.getRect(byKey('current-waybill-shortcut')).top,
      lessThan(waybill.top - 30),
    );
    expect(felt, isNotEmpty);
    await up(tester, finger, 200);
    expect(felt.last, 'mediumImpact');
    await topFrames(tester, 14);
    // By itself, the finger still down.
    expect(tester.getRect(byKey('current-waybill-shortcut')), waybill);
    await finger.up();
    await topFrames(tester, 10);
    expect(sheetTop(tester), closeTo(top, .5));

    // Back at its first line, a new finger still closes it.
    scroll.position.jumpTo(0);
    await topFrames(tester, 2);
    final down = await tester.startGesture(Offset(201, top + 200));
    for (var i = 0; i < 40; i++) {
      await down.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await down.up();
    await topFrames(tester, 15);
    expect(sheetTop(tester), greaterThan(top + 100));
    await endTop(tester);
  });

  testWidgets('the trip sheet not wide open: the finger lifts it, no spring', (
    tester,
  ) async {
    await pumpSheet(tester, (_) => sheetRide(justAccepted: false));
    await openSheet(tester);
    feel(tester);
    final top = sheetTop(tester);
    final finger = await tester.startGesture(Offset(201, top + 200));
    await up(tester, finger, 60);
    expect(sheetTop(tester), lessThan(top - 30));
    expect(felt, isEmpty);
    await finger.up();
    await topFrames(tester, 15);
    await endTop(tester);
  });

  testWidgets('the Home sheet: closed the finger opens it, open it pulls', (
    tester,
  ) async {
    await home.pumpHome(tester);
    feel(tester);
    final panel = home.panel(tester);
    // On the icons, over the phone's own bottom line (owner 26 Dec: a finger
    // that starts on that line is the phone's, not the sheet's).
    var finger = await tester.startGesture(const Offset(80, 800));
    await up(tester, finger, 300);
    expect(panel.panelPosition, greaterThan(.3));
    expect(felt.where((f) => f == 'mediumImpact'), isEmpty);
    await finger.up();
    await home.frames(tester, 15);
    panel.open();
    await home.frames(tester, 15);
    expect(panel.panelPosition, 1);
    felt.clear();
    final list = find.byKey(
      const PageStorageKey<String>('driver-overview-list'),
    );
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    );
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await home.frames(tester, 2);
    final sheet = tester.getRect(list);
    finger = await tester.startGesture(Offset(80, sheet.top + 300));
    await up(tester, finger, 200);
    await home.shot(tester, 'pull-home-sheet');
    // The ring stands above the blue button (T18), never behind it.
    final orb = tester.getRect(
      find.byKey(const ValueKey<String>('home-go-button')),
    );
    final gate = tester.widget<PullUpEndGate>(
      find.ancestor(of: list, matching: find.byType(PullUpEndGate)).first,
    );
    expect(sheet.bottom - gate.covered, lessThanOrEqualTo(orb.top));
    await up(tester, finger, 150);
    expect(felt, contains('mediumImpact'));
    expect(panel.panelPosition, 1);
    expect(tester.getRect(list), sheet);
    await finger.up();
    await home.frames(tester, 15);
    expect(panel.panelPosition, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
