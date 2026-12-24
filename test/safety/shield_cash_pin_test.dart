import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/map_control_button.dart';
import '../../integration_test/headless_map_platform.dart';

/// Owner, 24 December 2026, 10:35 UTC: "Remove the third one." The floating
/// shield that lay over the cash collect sheet and the rider's PIN
/// (L-SHIELD-OTHER-SCREENS, 2026-12-22) is gone. One tap on their own way out
/// leads back to the ride's own shield, on the map or in the open sheet, and
/// Call 112. Nothing else on the two may move. `SHIELD_SHOTS=dir` writes
/// pictures.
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

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['SHIELD_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The whole of [f] is on the screen, and a finger anywhere on it (near its
/// edges too) reaches it: nothing lies on top.
bool _free(WidgetTester t, Finder f) {
  if (f.evaluate().length != 1) return false;
  final box = t.renderObject<RenderBox>(f);
  final r = t.getRect(f);
  final screen = Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio);
  if (r.top < screen.top ||
      r.left < screen.left ||
      r.right > screen.right ||
      r.bottom > screen.bottom) {
    return false;
  }
  return [
    r.center,
    r.topCenter + const Offset(0, 5),
    r.bottomCenter - const Offset(0, 5),
    r.centerLeft + const Offset(5, 0),
    r.centerRight - const Offset(5, 0),
  ].every((p) {
    final hit = HitTestResult();
    t.binding.hitTestInView(hit, p, t.view.viewId);
    return hit.path.any((e) => e.target == box);
  });
}

/// The shields a finger reaches now.
List<Finder> _shields(WidgetTester t) => [
  for (final key in const [
    'active-ride-safety-button',
    'active-ride-safety-above-sheet',
    'active-ride-safety-above-offer',
    'ride-sheet-safety',
  ])
    if (_free(t, find.byKey(ValueKey<String>(key))))
      find.byKey(ValueKey<String>(key)),
];

/// Every round safety button that is not the ride page's own: the floating
/// one, whatever its key.
final Finder _floating = find.byWidgetPredicate(
  (w) =>
      w is MapControlButton &&
      w.tooltip == tr.safetyToolkit &&
      w.key != const ValueKey<String>('active-ride-safety-button') &&
      w.key != const ValueKey<String>('active-ride-safety-above-sheet') &&
      w.key != const ValueKey<String>('active-ride-safety-above-offer'),
);

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void main() {
  setUpAll(_fonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
  });

  Future<void> open(
    WidgetTester t,
    Size size,
    double text,
    ActiveRideStage stage,
  ) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 20);
    t.view.viewPadding = const FakeViewPadding(top: 20);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          home: AcceptRide(
            tripId: 't1',
            riderName: 'Alva',
            initialStage: stage,
            activeRideRepository: MemoryActiveRideRepository(),
            realtime: realtime,
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester t) async {
    // Other rows of the page overflow with the largest text; not this test.
    while (t.takeException() != null) {}
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    while (t.takeException() != null) {}
  }

  /// Where every text, button and box of the open sheet is.
  Map<String, Rect> places(WidgetTester t, Type sheet) {
    final all = <String, Rect>{};
    final f = find.descendant(
      of: find.byType(sheet),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Text ||
            w is ButtonStyleButton ||
            w is IconButton ||
            w is TextField ||
            (w.key is ValueKey<String>),
      ),
    );
    for (final (i, e) in f.evaluate().indexed) {
      final box = e.renderObject! as RenderBox;
      final name = e.widget is Text ? (e.widget as Text).data : e.widget.key;
      all['$i ${e.widget.runtimeType} $name'] =
          box.localToGlobal(Offset.zero) & box.size;
    }
    return all;
  }

  Future<void> everyFrame(WidgetTester t, int frames, String when) async {
    for (var i = 0; i < frames; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(_floating, findsNothing, reason: '$when, frame $i');
    }
  }

  Future<void> tapShield(WidgetTester t) async {
    expect(_shields(t), isNotEmpty, reason: 'the ride has no shield');
    await t.tap(_shields(t).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(SafetyToolKits), findsOneWidget);
    expect(_key('safety-sos').hitTestable(), findsOneWidget);
  }

  /// The driver closes the toolkit: the sheet under it is still there.
  Future<void> closeToolkit(WidgetTester t) async {
    Navigator.of(t.element(find.byType(SafetyToolKits))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(SafetyToolKits), findsNothing);
  }

  for (final size in const [
    Size(320, 568),
    Size(320, 640),
    Size(375, 667),
    Size(390, 844),
  ]) {
    for (final text in const [1.0, 3.12]) {
      final name = '${size.width.toInt()}x${size.height.toInt()} text x$text';

      for (final ended in const [false, true]) {
        testWidgets('cash collect${ended ? ', ride ended' : ''}, $name', (
          t,
        ) async {
          await open(t, size, text, ActiveRideStage.onTrip);
          final page = t.element(find.byType(AcceptRide));
          // The sheet as it was, without the shield: the places to keep.
          unawaited(
            showModalBottomSheet<void>(
              context: page,
              isScrollControlled: true,
              builder: (_) => CashCollectSheet(
                fare: '589,00 kr',
                cash: '529,00 kr',
                riderName: 'Alva',
                riderEnded: ended,
              ),
            ),
          );
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          final before = places(t, CashCollectSheet);
          expect(before.length, greaterThan(5));
          Navigator.of(page).pop();
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          expect(find.byType(CashCollectSheet), findsNothing);

          bool? done;
          unawaited(
            showCashCollectSheet(
              page,
              fare: '589,00 kr',
              cash: '529,00 kr',
              riderName: 'Alva',
              riderEnded: ended,
            ).then((v) => done = v),
          );
          await everyFrame(t, 40, 'the sheet comes');
          await _shot(t, 'cash${ended ? '-ended' : ''}-$name');
          expect(places(t, CashCollectSheet), before);
          expect(done, isNull, reason: 'the ride waits for the driver');
          expect(_free(t, _key('cash-complete-ride')), isTrue);
          final back = _key('cash-not-yet').evaluate().isNotEmpty;
          if (back) {
            // One tap back to the ride: its own shield is in reach.
            await t.tap(_key('cash-not-yet'));
            await everyFrame(t, 40, 'back to the ride');
            expect(done, isFalse);
            expect(find.byType(CashCollectSheet), findsNothing);
            await tapShield(t);
            await closeToolkit(t);
            unawaited(
              showCashCollectSheet(
                page,
                fare: '589,00 kr',
                cash: '529,00 kr',
                riderName: 'Alva',
              ).then((v) => done = v),
            );
            await everyFrame(t, 40, 'the sheet comes again');
          }
          await t.tap(_key('cash-complete-ride'));
          await everyFrame(t, 40, 'the sheet leaves');
          expect(done, isTrue);
          expect(find.byType(CashCollectSheet), findsNothing);
          // The ride has ended: the sheet has no way back.
          expect(back, ended ? isFalse : isTrue);
          await close(t);
        });
      }

      for (final keyboard in const [0.0, 253.0]) {
        testWidgets('pickup PIN, keyboard $keyboard, $name', (t) async {
          await open(t, size, text, ActiveRideStage.waitingForRider);
          final page = t.element(find.byType(AcceptRide));
          Future<PickupPinOutcome> submit(String pin) async => pin == '0420'
              ? const PickupPinOutcome.ok()
              : const PickupPinOutcome(PickupPinResult.wrong, attemptsLeft: 3);
          t.view.viewInsets = FakeViewPadding(bottom: keyboard);
          unawaited(
            showGeneralDialog<void>(
              context: page,
              pageBuilder: (_, _, _) => PickupPinSheet(submit: submit),
              transitionDuration: const Duration(milliseconds: 320),
              transitionBuilder: (_, animation, _, child) => SlideTransition(
                position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                    .animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              ),
            ),
          );
          // Until the field has scrolled above the keyboard.
          for (var i = 0; i < 40; i++) {
            await t.pump(const Duration(milliseconds: 16));
          }
          final before = places(t, PickupPinSheet);
          expect(before.length, greaterThan(8));
          Navigator.of(page).pop();
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          expect(find.byType(PickupPinSheet), findsNothing);

          bool? done;
          unawaited(
            showPickupPinSheet(page, submit: submit).then((v) => done = v),
          );
          await everyFrame(t, 40, 'the PIN comes');
          await _shot(t, 'pin-keyboard-${keyboard.toInt()}-$name');
          expect(places(t, PickupPinSheet), before);
          // One tap back to the ride: its own shield is in reach.
          await t.tap(_key('pickup-pin-close'));
          await t.pump();
          t.view.viewInsets = FakeViewPadding.zero;
          await everyFrame(t, 40, 'back to the ride');
          expect(done, isFalse);
          expect(find.byType(PickupPinSheet), findsNothing);
          await tapShield(t);
          await closeToolkit(t);
          done = null;
          t.view.viewInsets = FakeViewPadding(bottom: keyboard);
          unawaited(
            showPickupPinSheet(page, submit: submit).then((v) => done = v),
          );
          await everyFrame(t, 40, 'the PIN comes again');
          expect(done, isNull);
          await t.enterText(_key('pickup-pin-field'), '1111');
          await everyFrame(t, 40, 'a wrong code');
          expect(done, isNull);
          await t.enterText(_key('pickup-pin-field'), '0420');
          await t.pump();
          // The entry lets the keyboard go.
          t.view.viewInsets = FakeViewPadding.zero;
          await everyFrame(t, 40, 'the right code');
          expect(done, isTrue);
          expect(find.byType(PickupPinSheet), findsNothing);
          await close(t);
        });
      }
    }
  }

  testWidgets('the code is right while the toolkit lies on the PIN: the ride '
      'starts, the toolkit stays', (t) async {
    await open(t, const Size(375, 667), 1, ActiveRideStage.waitingForRider);
    final answer = Completer<PickupPinOutcome>();
    bool? done;
    unawaited(
      showPickupPinSheet(
        t.element(find.byType(AcceptRide)),
        submit: (_) => answer.future,
      ).then((v) => done = v),
    );
    await everyFrame(t, 40, 'the PIN comes');
    await t.enterText(_key('pickup-pin-field'), '0420');
    await t.pump();
    unawaited(
      showSafetyToolKitSheet<void>(
        t.element(find.byType(AcceptRide)),
        duringTrip: true,
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(SafetyToolKits), findsOneWidget);
    answer.complete(const PickupPinOutcome.ok());
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(done, isTrue);
    expect(find.byType(PickupPinSheet), findsNothing);
    expect(find.byType(SafetyToolKits), findsOneWidget);
    await close(t);
  });
}
