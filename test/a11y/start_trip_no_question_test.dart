// Job 30, the owner's own wish (decision 95): "Start trip" pressed by a
// screen reader or the keyboard starts at once, without the pop-up
// "Confirm this trip action?". One press sends one start; a second press
// while it runs sends nothing. ONLY Start trip: the other slides
// ("arrived" and so on) keep the question.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts the start writes; can hold them to keep the start running.
class _Repo extends MemoryActiveRideRepository {
  int starts = 0;
  Completer<void>? hold;
  ActiveRideStage? _last;

  @override
  Future<void> save(PersistedActiveRide ride) async {
    if (ride.stage == ActiveRideStage.onTrip &&
        _last != ActiveRideStage.onTrip) {
      starts++;
      final wait = hold;
      if (wait != null) await wait.future;
    }
    _last = ride.stage;
    await super.save(ride);
  }
}

Future<void> _mount(
  WidgetTester tester,
  ActiveRideRepository repo,
  ActiveRideStage stage,
) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        home: AcceptRide(
          tripId: 'start-no-question',
          initialStage: stage,
          activeRideRepository: repo,
        ),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
  tester
      .widget<SlidingUpPanel>(find.byType(SlidingUpPanel).last)
      .controller!
      .animatePanelToSnapPoint();
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final _slide = find.byKey(const ValueKey<String>('active-ride-primary-action'));

/// The screen reader's double tap on the slide.
void _readerPress(WidgetTester tester) {
  final node = tester.getSemantics(
    find.descendant(
      of: _slide,
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.onTap != null,
      ),
    ),
  );
  node.owner!.performAction(node.id, SemanticsAction.tap);
}

/// Enter or space on the focused slide.
void _keyPress(WidgetTester tester) {
  final inside = find.descendant(
    of: _slide,
    matching: find.byType(GestureDetector),
  );
  Actions.invoke(tester.element(inside.first), const ActivateIntent());
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (how, press) in [
    ('screen reader', _readerPress),
    ('keyboard', _keyPress),
  ]) {
    testWidgets('Start trip by $how starts at once, with no question', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final repo = _Repo();
      await _mount(tester, repo, ActiveRideStage.waitingForRider);
      await tester.ensureVisible(_slide);
      await tester.pump();
      press(tester);
      await _settle(tester);
      expect(find.text(tr.confirmThisTripActionQuestion), findsNothing);
      expect(repo.starts, 1);
      expect((await repo.read())!.stage, ActiveRideStage.onTrip);
      handle.dispose();
    });
  }

  testWidgets('a second press while the start runs sends nothing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final repo = _Repo()..hold = Completer<void>();
    await _mount(tester, repo, ActiveRideStage.waitingForRider);
    await tester.ensureVisible(_slide);
    await tester.pump();
    _keyPress(tester);
    await tester.pump(const Duration(milliseconds: 50));
    _keyPress(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(tr.confirmThisTripActionQuestion), findsNothing);
    repo.hold!.complete();
    await _settle(tester);
    expect(repo.starts, 1);
    expect((await repo.read())!.stage, ActiveRideStage.onTrip);
    handle.dispose();
  });

  testWidgets('the other slide ("go on" after a paid stop wait) by screen '
      'reader still asks first', (tester) async {
    final handle = tester.ensureSemantics();
    final repo = _Repo();
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: AcceptRide(
            tripId: 'stop-trip',
            initialStage: ActiveRideStage.onTrip,
            activeRideRepository: repo,
            stopAddresses: const ['First stop', 'Second stop'],
            stopPositions: const [
              LatLng(59.3279, 18.0615),
              LatLng(59.3279, 18.0615),
            ],
            restoredSnapshot: const PersistedActiveRide(
              tripId: 'stop-trip',
              stage: ActiveRideStage.onTrip,
              stopIndex: 0,
              paidStopWait: true,
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel).last)
        .controller!
        .animatePanelToSnapPoint();
    await _settle(tester);
    await tester.ensureVisible(_slide);
    await tester.pump();
    _readerPress(tester);
    await _settle(tester);
    expect(find.text(tr.confirmThisTripActionQuestion), findsOneWidget);
    handle.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await _settle(tester);
  });
}
