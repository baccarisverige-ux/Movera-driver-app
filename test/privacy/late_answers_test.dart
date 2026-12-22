// Job 40 (L-LATE-ANSWERS-ALL): the rider app had a live fault: an answer on
// its way at the sign-out filled the memory again, and the next person on
// the same phone could see it. Each store the driver app clears at a
// sign-out is asked here: an answer asked BEFORE the clear, that arrives
// AFTER it, must not be written. Two reads at once must keep working.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/history/today_earnings.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/scheduled/preferred_areas.dart';

const _lastDriver = DriverAccount(
  driverId: 'drv_last',
  accountStatus: 'active',
  firstName: 'Eva',
  version: 3,
);

const _reminders = DriverReminderList([
  DriverReminder(kind: 'document_needed', level: ReminderLevel.blocksOnline),
]);

/// A server whose answers wait until the test lets them go.
class _HeldServer {
  final waiting = <Completer<http.Response>>[];
  int asked = 0;

  ApiClient api() => ApiClient(
    client: MockClient((_) {
      asked++;
      final answer = Completer<http.Response>();
      waiting.add(answer);
      return answer.future;
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  void answerAll(Object body) {
    for (final answer in waiting) {
      answer.complete(http.Response(jsonEncode(body), 200));
    }
    waiting.clear();
  }
}

void main() {
  group('driver account (profile and bell)', () {
    test('a profile asked before the sign-out is not kept after it', () async {
      final session = DriverAccountSession(
        repository: DriverAccountRepository(_HeldServer().api()),
      );
      final answer = Completer<DriverAccount>();
      final read = session.readProfileWith(() => answer.future, (a) => a);
      session.clear();
      answer.complete(_lastDriver);
      await read.then((_) {}, onError: (_) {});
      expect(session.account, isNull);
    });

    test('the bell count asked before the sign-out is not kept', () async {
      final server = _HeldServer();
      final session = DriverAccountSession(
        repository: DriverAccountRepository(server.api()),
      );
      final read = session.refreshUnread();
      await pumpEventQueue();
      session.clear();
      server.answerAll({'total': 4, 'important': 4});
      await read;
      expect(session.unreadNotifications.value, 0);
      expect(session.unreadCounts.value, isNull);
    });

    test('two reads at once share one answer and both get it', () async {
      final server = _HeldServer();
      final session = DriverAccountSession(
        repository: DriverAccountRepository(server.api()),
      );
      final a = session.refreshUnread();
      final b = session.refreshUnread();
      await pumpEventQueue();
      server.answerAll({'total': 2, 'important': 2});
      expect(await a, 2);
      expect(await b, 2);
      expect(server.asked, 1);
    });
  });

  group('reminders', () {
    test('a list asked before the sign-out is not kept', () async {
      final store = DriverRemindersStore();
      final answer = Completer<DriverReminderList>();
      final read = store.refresh(() => answer.future);
      store.clear();
      answer.complete(_reminders);
      await read.then((_) {}, onError: (_) {});
      expect(store.items, isEmpty);
      expect(store.loaded, isFalse);
    });

    test('after the sign-out a new read asks again', () async {
      final store = DriverRemindersStore();
      final old = Completer<DriverReminderList>();
      unawaited(store.refresh(() => old.future).then((_) {}, onError: (_) {}));
      store.clear();
      final fresh = await store.refresh(() async => DriverReminderList.empty);
      expect(fresh.items, isEmpty);
      old.complete(_reminders);
      await pumpEventQueue();
      expect(store.items, isEmpty);
    });

    test('two reads at once share one answer', () async {
      final store = DriverRemindersStore();
      var asked = 0;
      final answer = Completer<DriverReminderList>();
      final a = store.refresh(() {
        asked++;
        return answer.future;
      });
      final b = store.refresh(() {
        asked++;
        return answer.future;
      });
      answer.complete(_reminders);
      expect((await a).items, hasLength(1));
      expect((await b).items, hasLength(1));
      expect(asked, 1);
      expect(store.items, hasLength(1));
    });
  });

  group('onboarding settings', () {
    test('settings asked before the sign-out are not kept', () async {
      final store = OnboardingSettingsStore();
      final answer = Completer<OnboardingSettings>();
      final read = store.refresh(() => answer.future);
      store.clear();
      answer.complete(const OnboardingSettings(country: 'SE'));
      await read.then((_) {}, onError: (_) {});
      expect(store.settings, isNull);
    });

    test('two reads at once share one answer', () async {
      final store = OnboardingSettingsStore();
      final answer = Completer<OnboardingSettings>();
      final a = store.refresh(() => answer.future);
      final b = store.refresh(() => answer.future);
      answer.complete(const OnboardingSettings(country: 'SE'));
      expect((await a).country, 'SE');
      expect((await b).country, 'SE');
      expect(store.settings?.country, 'SE');
    });
  });

  group('TODAY earnings', () {
    tearDown(TodayEarnings.reset);

    test('a total asked before the sign-out is not kept', () async {
      final answer = Completer<List<Never>>();
      final read = TodayEarnings.refresh(read: () => answer.future);
      TodayEarnings.reset();
      answer.complete(const []);
      await read;
      expect(TodayEarnings.label.value, isNull);
    });

    test('a read that answers normally still shows', () async {
      await TodayEarnings.refresh(read: () async => const []);
      expect(TodayEarnings.label.value, isNotNull);
    });
  });

  group('events', () {
    Map<String, Object> event() => {
      'items': [
        {
          'eventId': 'ev1',
          'title': 'Concert',
          'location': {'lat': 59.3, 'lng': 18.0},
          'startsAt': '2026-12-22T20:00:00Z',
          'endsAt': '2026-12-22T23:00:00Z',
        },
      ],
    };

    test('events asked before the sign-out are not kept', () async {
      final server = _HeldServer();
      final events = DriverEvents();
      final live = LiveDriverEvents(api: server.api(), events: events);
      final read = live.refresh();
      await pumpEventQueue();
      events.clear();
      server.answerAll(event());
      await read;
      expect(events.all, isEmpty);
    });

    test('two reads at once share one answer', () async {
      final server = _HeldServer();
      final events = DriverEvents();
      final live = LiveDriverEvents(api: server.api(), events: events);
      final a = live.refresh();
      final b = live.refresh();
      await pumpEventQueue();
      server.answerAll(event());
      expect(await a, isTrue);
      expect(await b, isTrue);
      expect(server.asked, 1);
      expect(events.all, hasLength(1));
    });
  });

  // Owner 2026-12-22 23:30: the preferred areas badge is cleared at the
  // sign-out too, with the same guard.
  group('preferred areas badge', () {
    const area = PreferredArea(
      areaId: 'a1',
      name: 'Södermalm',
      kind: 'district',
      kindLabel: 'District',
    );
    tearDown(PreferredAreasStore.reset);

    test('the sign-out clears it', () {
      PreferredAreasStore.saved.value = const [area];
      PreferredAreasStore.reset();
      expect(PreferredAreasStore.saved.value, isEmpty);
    });

    test('areas asked before the sign-out are not kept', () async {
      final api = _HeldAreas();
      final read = PreferredAreasStore.refresh(api);
      PreferredAreasStore.reset();
      api.answer.complete(const [area]);
      await read;
      expect(PreferredAreasStore.saved.value, isEmpty);
    });

    test('a read that answers normally still shows', () async {
      final api = _HeldAreas()..answer.complete(const [area]);
      await PreferredAreasStore.refresh(api);
      expect(PreferredAreasStore.saved.value, hasLength(1));
    });

    test('the app clears it at every sign-out', () {
      final main = File('lib/main.dart').readAsStringSync();
      final clear = main.substring(main.indexOf('Future<void> _clearLocal('));
      expect(clear, contains('PreferredAreasStore.reset()'));
    });
  });
}

class _HeldAreas implements PreferredAreasApi {
  final answer = Completer<List<PreferredArea>>();

  @override
  Future<List<PreferredArea>> loadPreferredAreas() => answer.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
