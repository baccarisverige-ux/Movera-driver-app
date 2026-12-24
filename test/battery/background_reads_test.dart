// Owner 2026-12-23 (ANSWERS 19:28, 3A item 6): battery and data. While the
// app is hidden (another app in front, the phone locked) the reads that are
// made again anyway when the app comes back must not run on a timer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/core/platform/periodic_on_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/large_text_live_pages.dart' as walk;

int reads = 0;

http.Client client() => MockClient((request) async {
  if (request.url.path.contains('/documents')) reads++;
  final copy = http.Request(request.method, request.url)
    ..headers.addAll(request.headers)
    ..bodyBytes = request.bodyBytes;
  return walk.liveClient().send(copy).then(http.Response.fromStream);
});

Future<void> hide(WidgetTester t) async {
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
  await t.pump();
}

Future<void> show(WidgetTester t) async {
  for (final state in const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
  await t.pump();
}

Future<void> minutes(WidgetTester t, int count) async {
  for (var i = 0; i < count * 6; i++) {
    await t.pump(const Duration(seconds: 10));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    reads = 0;
  });

  testWidgets('Documents open, app hidden 5 minutes: no reads; back: one', (
    t,
  ) async {
    addTearDown(() => show(t));
    final api = ApiClient(
      client: client(),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    final account = DriverAccountSession(
      repository: DriverAccountRepository(api),
    )..replace(walk.liveSession().account!);
    await t.pumpWidget(
      MaterialApp(home: LiveDocumentsScreen(account: account)),
    );
    await t.pump(const Duration(seconds: 2));
    expect(reads, greaterThan(0));
    await hide(t);
    reads = 0;
    await minutes(t, 5);
    expect(reads, 0, reason: 'hidden: the Documents page reads nothing');
    await show(t);
    await t.pump(const Duration(seconds: 2));
    expect(reads, greaterThan(0), reason: 'back on screen: read at once');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('trace switch: hidden 2 hours, no reads; back: one', (t) async {
    addTearDown(() => show(t));
    var asked = 0;
    final reader = TraceSwitchReader(() async {
      asked++;
      return null;
    }, TraceLog());
    reader.start();
    await t.pump();
    expect(asked, 1);
    await hide(t);
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(minutes: 30));
    }
    expect(asked, 1, reason: 'hidden: the switch is not read on the timer');
    await show(t);
    await t.pump();
    expect(asked, 2, reason: 'back on screen: read at once');
    reader.stop();
  });

  testWidgets('the Sentry switch timer (periodicOnScreen): hidden, no tick', (
    t,
  ) async {
    var onScreen = true;
    var ticks = 0;
    final timer = periodicOnScreen(
      const Duration(minutes: 1),
      () => ticks++,
      onScreen: () => onScreen,
    );
    await t.pump(const Duration(minutes: 3));
    expect(ticks, 3);
    onScreen = false;
    await t.pump(const Duration(minutes: 10));
    expect(ticks, 3, reason: 'hidden: no read every minute');
    timer.cancel();
  });
}
