// Owner 2026-12-25 (Rules plan/pictures/driver-old-look/
// virtual-session-waiting.png): the virtual session says "Waiting for
// approval" and nothing else; the admin approves it as before.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/documents/document_line.dart';
import 'package:movera/presentation/driver/documents/virtual_session_sheet.dart';

import '../home_sheet/_home.dart' as home;
import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop, topFonts, topFrames;

final _sheet = byKey('virtual-session');

Future<void> _open(
  WidgetTester tester, {
  String status = 'waiting_for_movera',
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
}) async {
  useShadows();
  final small = size.width < 330;
  await pumpSheet(
    tester,
    (_) => sheetRide(stage: ActiveRideStage.onTrip),
    size: size,
    top: small ? 20 : 62,
    bottom: small ? 0 : 34,
    language: language,
    text: text,
  );
  unawaited(
    showVirtualSession(
      tester.element(byKey('ride-sheet-head')),
      status: status,
    ),
  );
  await topFrames(tester, 14);
  expect(_sheet, findsOneWidget);
}

Future<void> _end(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  debugDisableShadows = true;
  await endTop(tester);
}

void main() {
  testWidgets('as the approved picture; OK closes it', (tester) async {
    await _open(tester);
    await shoot(tester, 'session/402-en');
    final at = tester.getRect(_sheet);
    expect((at.left, at.right, at.bottom), (0, 402, 874));
    expect(at.top, closeTo(660, 3));
    expect(find.text('Virtual session'), findsOneWidget);
    expect(find.text('Waiting for approval'), findsOneWidget);
    await tester.tap(byKey('virtual-session-ok'));
    await topFrames(tester, 8);
    expect(_sheet, findsNothing);
    await _end(tester);
  });

  testWidgets('approved by Movera: it says so', (tester) async {
    await _open(tester, status: 'approved');
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Waiting for approval'), findsNothing);
    await _end(tester);
  });

  testWidgets('its reminder on Home opens it, no booking words', (
    tester,
  ) async {
    await home.pumpHome(
      tester,
      language: 'en',
      reminders: [
        {
          'kind': 'info_session_waiting',
          'level': 'waiting',
          'documentType': 'info_session',
          'status': 'waiting_for_movera',
          'fix': {'target': 'info_session'},
        },
      ],
    );
    unawaited(home.panel(tester).animatePanelToPosition(1));
    await home.frames(tester, 12);
    expect(find.text('Virtual session'), findsOneWidget);
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('How to book'), findsNothing);
    await tester.tap(find.text('Virtual session'));
    await home.frames(tester, 12);
    expect(_sheet, findsOneWidget);
    expect(byKey('info-session'), findsNothing);
    await tester.tap(byKey('virtual-session-ok'));
    await home.frames(tester, 8);
    expect(_sheet, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 3));
  });

  for (final size in [const Size(402, 874), const Size(320, 568)]) {
    for (final text in [1.0, 1.5, 3.12]) {
      for (final language in ['sv', 'fr', 'en']) {
        testWidgets('the row in Documents fits ${size.width.round()} $text '
            '$language', (tester) async {
          useShadows();
          final before = DriverAppTexts.language;
          DriverAppTexts.language = language;
          addTearDown(() => DriverAppTexts.language = before);
          await topFonts(tester);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(text),
                ),
                child: RepaintBoundary(
                  key: const ValueKey<String>('shot'),
                  child: Scaffold(
                    body: ListView(
                      children: [
                        DocumentLine(
                          type: 'info_session',
                          title: OnboardingSettings.shownName(
                            'info_session',
                            language,
                          ),
                          status: 'waiting_for_movera',
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await shoot(
            tester,
            'session/row-${size.width.round()}-$text-$language',
          );
          expect(tester.takeException(), isNull);
          debugDisableShadows = true;
        });
      }
    }
  }

  test("the admin's own name for it still stands", () {
    String name(String? server) =>
        OnboardingSettings.shownName('info_session', 'en', fromServer: server);
    expect(name(null), 'Virtual session');
    expect(name('Virtual information session'), 'Virtual session');
    expect(name('Movera welcome'), 'Movera welcome');
    expect(
      OnboardingSettings.shownName('driving_license', 'en', fromServer: 'A'),
      'A',
    );
  });

  for (final (size, text) in [
    (const Size(402, 874), 2.0),
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 3.12),
  ]) {
    for (final language in ['sv', 'fr', 'en']) {
      final name = '${size.width.round()}-$text-$language';
      testWidgets('it can be read and closed $name', (tester) async {
        await _open(tester, size: size, text: text, language: language);
        await shoot(tester, 'session/long-$name');
        final ok = tester.getRect(byKey('virtual-session-ok'));
        expect(ok.bottom, lessThanOrEqualTo(size.height));
        expect(ok.height, greaterThanOrEqualTo(48));
        await _end(tester);
      });
    }
  }
}
