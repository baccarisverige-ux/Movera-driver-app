// Owner 2026-12-25 (driver-offline-popup-4.png, "Yes, build it like this"):
// "Du är offline" is a reminder in the Home sheet, which opens by itself; no
// pop-up of its own. "Kontrollera min telefon" shows the four checks under
// it, "OK" closes it, the radar stands at the bottom as always.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/phone/phone_checks.dart';
import 'package:movera/presentation/driver/home/components/home_offline_card.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';

import '_home.dart';

class _Checks extends PhoneChecks {
  final answers = <PhoneCheckKind, PhoneCheckResult>{};
  @override
  Future<PhoneCheckResult> check(PhoneCheckKind kind) async =>
      answers[kind] ?? PhoneCheckResult.ok(kind);
  @override
  Future<void> fix(PhoneCheckResult result) async =>
      answers.remove(result.kind);
}

/// A phone whose location is switched off.
class _LocationOff implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async =>
      throw const DriverLocationException('Location services are turned off.');
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// A phone that gives only a rough place.
class _Rough implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 1500,
    measuredAt: DateTime.now(),
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

final _reminder = find.byKey(const ValueKey<String>('home-offline-card'));
final _check = find.byKey(const ValueKey<String>('offline-card-check'));
final _ok = find.byKey(const ValueKey<String>('offline-card-ok'));
final _good = find.byKey(const ValueKey<String>('offline-check-good'));
final _radar = find.byType(HomeGoButton);
final _notice = DriverSetOfflineNotice.instance;

double _sheet(WidgetTester tester) => panel(tester).panelPosition;
Finder _line(PhoneCheckKind kind, String state) =>
    find.byKey(ValueKey<String>('offline-check-${kind.name}-$state'));

/// Scrolled by hand until it is clear of the radar.
Future<void> seen(WidgetTester tester, Finder at) async {
  final radar = tester.getTopLeft(_radar).dy;
  for (var i = 0; i < 20 && tester.getBottomLeft(at).dy > radar; i++) {
    await tester.dragFrom(Offset(60, radar - 60), const Offset(0, -60));
    await frames(tester, 5);
  }
  expect(tester.getBottomLeft(at).dy, lessThanOrEqualTo(radar));
}

void main() {
  final before = PhoneChecks.current;
  late _Checks checks;
  setUp(() {
    _notice.clear();
    PhoneChecks.current = checks = _Checks();
  });
  tearDown(() {
    _notice.clear();
    PhoneChecks.current = before;
  });

  Future<void> offline(
    WidgetTester tester, {
    DriverOfflineReason reason = DriverOfflineReason.noPosition,
    String? note,
  }) async {
    _notice.show(
      reason: reason,
      count: reason == DriverOfflineReason.noPosition ? 5 : null,
      note: note,
    );
    await frames(tester, 20);
  }

  testWidgets('the sheet opens by itself with the reminder under "Important '
      'reminders (1)"; the radar stands where it always stands', (
    tester,
  ) async {
    await pumpHome(tester);
    final usual = tester.getRect(_radar);
    await offline(tester);
    expect(_sheet(tester), greaterThan(0.99));
    expect(find.text(tr.remTitle(1)).hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-reminders')),
        matching: _reminder,
      ),
      findsOneWidget,
    );
    expect(find.text('Du är offline').hitTestable(), findsOneWidget);
    expect(
      find.text('Telefonen skickade ingen position på 5 min').hitTestable(),
      findsOneWidget,
    );
    expect(_check.hitTestable(), findsOneWidget);
    expect(_ok, findsNothing);
    expect(_radar, findsOneWidget);
    expect(tester.getRect(_radar).center, usual.center);
    // Closed, there is no pop-up: the usual Home, the reminder in its sheet.
    await tester.tap(find.byKey(const ValueKey('home-sheet-close')));
    await frames(tester, 20);
    expect(_sheet(tester), lessThan(0.01));
    expect(tester.getRect(_radar), usual);
    expect(find.text('Du är offline').hitTestable(), findsNothing);
    await close(tester);
  });

  testWidgets('sizes of the approved picture', (tester) async {
    await pumpHome(tester);
    await offline(tester);
    final blue = tester.getRect(
      find.descendant(of: _check, matching: find.byType(HomeSheetButton)),
    );
    expect(blue.left, closeTo(37 * 393 / 920, 1));
    expect(blue.right, closeTo(393 - 37 * 393 / 920, 1));
    checks.answers[PhoneCheckKind.batterySaver] = const PhoneCheckResult(
      PhoneCheckKind.batterySaver,
      PhoneCheckState.problem,
      fix: PhoneCheckFix.openSettings,
    );
    await tester.tap(_check);
    await frames(tester, 5);
    final lines = [
      _line(PhoneCheckKind.location, 'ok'),
      _line(PhoneCheckKind.internet, 'ok'),
      _line(PhoneCheckKind.batterySaver, 'problem'),
      _line(PhoneCheckKind.notifications, 'ok'),
    ];
    for (final (i, line) in lines.indexed) {
      expect(tester.getSize(line).height, greaterThanOrEqualTo(44));
      if (i > 0) {
        expect(
          tester.getTopLeft(line).dy,
          greaterThan(tester.getTopLeft(lines[i - 1]).dy),
        );
      }
    }
    // The wrong line has its button and no mark; the others a green check.
    expect(
      find.descendant(of: lines[2], matching: find.text('Öppna inställningar')),
      findsOneWidget,
    );
    expect(_good, findsNWidgets(3));
    expect(
      (tester.widget(_good.first) as dynamic).color,
      const Color(0xFF25A862),
    );
    expect(_check, findsNothing);
    expect(_ok.hitTestable(), findsOneWidget);
    expect(
      tester
          .getSize(
            find.descendant(of: _ok, matching: find.byType(HomeSheetButton)),
          )
          .height,
      closeTo(100 * 393 / 920, 1.5),
    );
    await close(tester);
  });

  testWidgets('a repaired line gets its check; OK closes the reminder, the '
      'driver stays offline', (tester) async {
    final session = await pumpHome(tester);
    checks.answers[PhoneCheckKind.notifications] = const PhoneCheckResult(
      PhoneCheckKind.notifications,
      PhoneCheckState.problem,
      fix: PhoneCheckFix.turnOn,
    );
    await offline(tester);
    await tester.tap(_check);
    await frames(tester, 5);
    await tester.tap(find.text('Slå på'));
    await frames(tester, 5);
    expect(_line(PhoneCheckKind.notifications, 'ok'), findsOneWidget);
    await tester.tap(_ok);
    await frames(tester, 5);
    expect(_reminder, findsNothing);
    expect(find.byKey(const ValueKey('home-reminders')), findsNothing);
    expect(_notice.value, isFalse);
    expect(session.isOnline || session.isGoingOnline, isFalse);
    await close(tester);
  });

  testWidgets('once per time he was set offline: closed it stays closed, the '
      'next time it opens again', (tester) async {
    await pumpHome(tester);
    await offline(tester);
    await tester.tap(find.byKey(const ValueKey('home-sheet-close')));
    await frames(tester, 40);
    expect(_sheet(tester), lessThan(0.01));
    // The reminder is still there when he opens the sheet himself.
    await open(tester);
    expect(_reminder, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-sheet-close')));
    await frames(tester, 20);
    await offline(tester, reason: DriverOfflineReason.missedOffers);
    expect(_sheet(tester), greaterThan(0.99));
    await close(tester);
  });

  testWidgets('a new Home does not open the sheet again for the same time', (
    tester,
  ) async {
    await pumpHome(tester);
    await offline(tester);
    expect(_sheet(tester), greaterThan(0.99));
    await tester.pumpWidget(const SizedBox());
    await frames(tester, 5);
    await pumpHome(tester);
    await frames(tester, 20);
    expect(_notice.value, isTrue);
    expect(_sheet(tester), lessThan(0.01));
    await close(tester);
  });

  testWidgets('never during a ride; offline after it, the sheet opens', (
    tester,
  ) async {
    final session = await pumpHome(tester);
    session.beginTrip('t1');
    await frames(tester, 3);
    await offline(tester);
    expect(_sheet(tester), lessThan(0.01));
    expect(_reminder, findsNothing);
    session.endTrip();
    session.setOnline(false);
    await frames(tester, 20);
    expect(_sheet(tester), lessThan(0.01));
    await offline(tester, reason: DriverOfflineReason.afterTrip);
    expect(_sheet(tester), greaterThan(0.99));
    expect(_reminder, findsOneWidget);
    await close(tester);
  });

  testWidgets('never over another page: it waits until Home is in front', (
    tester,
  ) async {
    await pumpHome(tester);
    final context = tester.element(_radar);
    final navigator = Navigator.of(context);
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('p'))),
    );
    await frames(tester, 10);
    _notice.show();
    await frames(tester, 10);
    navigator.pop();
    await frames(tester, 25);
    expect(_sheet(tester), greaterThan(0.99));
    await close(tester);
  });

  testWidgets('online again (the radar, or another way) or after 2 minutes '
      'it is gone', (tester) async {
    final session = await pumpHome(tester);
    await offline(tester);
    await tester.tap(_radar);
    await frames(tester, 3);
    expect(session.isGoingOnline || session.isOnline, isTrue);
    expect(_reminder, findsNothing);
    await frames(tester, 30);
    session.setOnline(false);
    await frames(tester, 5);
    await offline(tester);
    expect(_reminder, findsOneWidget);
    await tester.pump(const Duration(seconds: 110));
    expect(_reminder, findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await frames(tester, 3);
    expect(_reminder, findsNothing);
    await close(tester);
  });

  // Owner 2026-12-25: it goes when he is online again, from any button.
  testWidgets('online by another way: gone for good, also when he then goes '
      'offline himself', (tester) async {
    final session = await pumpHome(tester);
    await offline(tester);
    expect(_reminder, findsOneWidget);
    session.setOnline(true);
    await frames(tester, 10);
    expect(_reminder, findsNothing);
    expect(_notice.value, isFalse);
    session.setOnline(false);
    await frames(tester, 20);
    expect(_reminder, findsNothing);
    // Set offline again: a new reminder.
    await offline(tester);
    expect(_reminder, findsOneWidget);
    await close(tester);
  });

  testWidgets('several reminders: all are counted; location stands first, '
      'then offline, then the server\'s; each keeps its own button', (
    tester,
  ) async {
    await pumpHome(tester, reminders: email, location: _LocationOff());
    await offline(tester);
    expect(find.text(tr.remTitle(3)), findsOneWidget);
    double y(Finder at) => tester.getTopLeft(at).dy;
    final phone = find.byKey(const ValueKey('home-reminder-phone'));
    final mail = find.byKey(const ValueKey('home-reminder-0'));
    expect(y(phone), lessThan(y(_reminder)));
    expect(y(_reminder), lessThan(y(mail)));
    expect(find.byType(HomeSheetButton), findsNWidgets(3));
    await tester.tap(_check);
    await frames(tester, 5);
    expect(_line(PhoneCheckKind.location, 'ok'), findsOneWidget);
    await shot(tester, 'off-several-checked-sv');
    // Closed by hand it does not open again for the second one.
    await tester.tap(find.byKey(const ValueKey('home-sheet-close')));
    await frames(tester, 30);
    expect(_sheet(tester), lessThan(0.01));
    await close(tester);
  });

  testWidgets('a rough place keeps its own rules', (tester) async {
    await pumpHome(tester, location: _Rough());
    await offline(tester);
    expect(_reminder, findsOneWidget);
    expect(find.byKey(const ValueKey('home-reminder-phone')), findsNothing);
    await close(tester);
  });

  testWidgets('a screen reader hears it when it comes, and each line with its '
      'state', (tester) async {
    final semantics = tester.ensureSemantics();
    checks.answers[PhoneCheckKind.batterySaver] =
        const PhoneCheckResult.unknown(PhoneCheckKind.batterySaver);
    await pumpHome(tester);
    await offline(tester);
    expect(find.bySemanticsLabel(RegExp('Du är offline')), findsWidgets);
    expect(
      tester.getSemantics(_check),
      isSemantics(
        label: 'Kontrollera min telefon',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(_check);
    await frames(tester, 5);
    expect(find.text('Kan inte kontrolleras här'), findsOneWidget);
    semantics.dispose();
    await close(tester);
  });

  testWidgets('reduce motion: nothing turns while the phone is checked', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpHome(tester);
    await offline(tester);
    PhoneChecks.current = _Slow();
    await tester.tap(_check);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Kontrollerar…'), findsNWidgets(4));
    expect(
      find.descendant(
        of: _reminder,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    await frames(tester, 20);
    expect(_good, findsNWidgets(4));
    await close(tester);
  });

  testWidgets('all nine reasons in sv, fr, en, large text and on a small '
      'phone: whole words, nothing cut', (tester) async {
    for (final (at, language, size, text) in [
      ('sv', 'sv', iPhone, 1.0),
      ('fr', 'fr', iPhone, 1.0),
      ('en', 'en', iPhone, 1.0),
      ('small-sv', 'sv', smallPhone, 1.0),
      ('small-200-fr', 'fr', smallPhone, 2.0),
      ('large-sv', 'sv', iPhone, 1.6),
    ]) {
      for (final reason in DriverOfflineReason.values) {
        final name = '${reason.name} $at';
        await pumpHome(tester, language: language, size: size, text: text);
        await offline(
          tester,
          reason: reason,
          note: reason == DriverOfflineReason.vehicleBlocked
              ? 'Bromsljuset är trasigt'
              : null,
        );
        expect(_sheet(tester), greaterThan(0.99), reason: name);
        expect(find.text(tr.offlineCardTitle), findsOneWidget, reason: name);
        expect(
          find.text(offlineReasonText(_notice)),
          findsOneWidget,
          reason: name,
        );
        await shot(tester, 'off-${reason.name}-$at');
        checks.answers[PhoneCheckKind.batterySaver] = const PhoneCheckResult(
          PhoneCheckKind.batterySaver,
          PhoneCheckState.problem,
          fix: PhoneCheckFix.openSettings,
        );
        await seen(tester, _check);
        await tester.pump();
        await tester.tap(_check);
        await frames(tester, 5);
        expect(_ok, findsOneWidget, reason: name);
        if (reason == DriverOfflineReason.noPosition) {
          await shot(tester, 'off-wrong-$at');
          checks.answers.clear();
          await seen(
            tester,
            find.byKey(const ValueKey('offline-check-batterySaver-fix')),
          );
          await tester.pump();
          await tester.tap(
            find.byKey(const ValueKey('offline-check-batterySaver-fix')),
          );
          await frames(tester, 5);
          await shot(tester, 'off-good-$at');
        }
        expect(tester.takeException(), isNull, reason: name);
        _notice.clear();
        await close(tester);
      }
    }
  });
}

class _Slow extends PhoneChecks {
  @override
  Future<PhoneCheckResult> check(PhoneCheckKind kind) => Future.delayed(
    const Duration(seconds: 1),
    () => PhoneCheckResult.ok(kind),
  );
  @override
  Future<void> fix(PhoneCheckResult result) async {}
}
