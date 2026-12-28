// Owner 2026-12-25 (Rules plan/pictures/driver-old-look/
// must-update-in-sheet-2.png): an app below the minimum is told so as the
// first reminder of the Home sheet; he cannot go online or accept, the rest
// of the app is in reach.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/content/driver_content.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/home_update_reminder.dart';
import 'package:movera/presentation/driver/home/components/important_reminders.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

import '_home.dart';

final _row = find.byKey(const ValueKey<String>('home-reminder-update'));

void _radarTap(WidgetTester tester) => tester
    .widget<GestureDetector>(
      find.byKey(const ValueKey<String>('trip-radar-touch-target')),
    )
    .onTap!
    .call();

void main() {
  setUp(() {
    MinAppVersion.reset();
    MinAppVersion.running = const AppVersion(1, 4, 0);
    MinAppVersion.platform = 'android';
  });
  tearDown(MinAppVersion.reset);

  testWidgets('the sheet opens on it, first of the reminders', (tester) async {
    await pumpHome(tester, language: 'en', reminders: email);
    expect(_row, findsNothing);
    MinAppVersion.mustUpdate.value = true;
    await frames(tester, 20);
    expect(panel(tester).panelPosition, greaterThan(.5));
    expect(find.text('Important reminders (2)'), findsOneWidget);
    expect(find.text('Update Movera to continue'), findsWidgets);
    expect(find.text('This version of the app is too old'), findsOneWidget);
    expect(
      tester.getTopLeft(_row).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('home-reminder-0'))).dy,
      ),
    );
    await shot(tester, 'update/two-en');
    // Fine again: it goes.
    MinAppVersion.mustUpdate.value = false;
    await frames(tester, 5);
    expect(_row, findsNothing);
    await close(tester);
  });

  testWidgets('Go online: he stays offline and the sheet opens again', (
    tester,
  ) async {
    final session = await pumpHome(tester, language: 'en');
    MinAppVersion.mustUpdate.value = true;
    await frames(tester, 20);
    await shot(tester, 'update/one-en');
    unawaited(panel(tester).close());
    await frames(tester, 20);
    expect(panel(tester).panelPosition, lessThan(.1));
    _radarTap(tester);
    await frames(tester, 25);
    expect(session.status, DriverOnlineStatus.offline);
    expect(panel(tester).panelPosition, greaterThan(.5));
    expect(_row, findsOneWidget);
    await close(tester);
  });

  testWidgets('online when the minimum rises: he goes offline', (tester) async {
    final session = await pumpHome(tester, language: 'en');
    session.setOnline(true);
    await frames(tester, 5);
    expect(session.isOnline, isTrue);
    MinAppVersion.mustUpdate.value = true;
    await frames(tester, 20);
    expect(session.isOnline, isFalse);
    expect(_row, findsOneWidget);
    await close(tester);
  });

  test('a booked ride is not taken, and the server is not asked', () async {
    var asked = 0;
    final live = LiveReservations(
      api: ApiClient(
        client: MockClient((_) async {
          asked++;
          return http.Response('{}', 200);
        }),
        baseUri: Uri.parse('https://api.test.movera.invalid'),
        tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
      ),
    );
    MinAppVersion.mustUpdate.value = true;
    final answer = await claimBookedRide(live, 'trip_1');
    expect(answer.won, isFalse);
    expect(answer.open, isTrue);
    expect(answer.words, 'Update Movera to continue');
    expect(asked, 0);
  });

  for (final single in [true, false]) {
    for (final language in ['sv', 'fr', 'en']) {
      for (final (size, text) in [
        (const Size(393, 852), 1.0),
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 3.12),
      ]) {
        testWidgets('Update opens the store; it does not open: the words '
            '$single $language ${size.width.round()} $text', (tester) async {
          DriverAppTexts.language = language;
          addTearDown(() => DriverAppTexts.language = 'en');
          MinAppVersion.accept({
            'minVersion': {'android': '1.5.0'},
            'storeUrls': {'android': 'https://store.example/movera'},
          });
          final opened = <Uri>[];
          var opens = true;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = text;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: ImportantRemindersBox(
                    store: DriverRemindersStore()
                      ..replace(
                        single
                            ? DriverReminderList.empty
                            : DriverReminderList.fromJson({'items': email}),
                      ),
                    update: HomeUpdateReminder(
                      openStore: (uri) async {
                        opened.add(uri);
                        return opens;
                      },
                    ),
                    onFix: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.tap(_row);
          await tester.pump();
          expect(opened, [Uri.parse('https://store.example/movera')]);
          const failed = {
            'sv': 'Butiken kunde inte öppnas.',
            'fr': "Le store n'a pas pu être ouvert.",
            'en': 'The store could not be opened.',
          };
          expect(find.text(failed[language]!), findsNothing);
          opens = false;
          await tester.tap(_row);
          await tester.pump();
          await tester.pump();
          expect(find.text(failed[language]!), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
