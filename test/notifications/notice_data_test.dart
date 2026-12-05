import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';

/// Job 4 step 5a (contract v0.18.202 `driverNoticeGroups`): the notice's
/// group and important flag, the group filters with the cursor, and
/// `GET /notifications/unread-counts`. The server is mocked.
void main() {
  late List<http.Request> seen;
  late Map<String, Object?> answer;

  DriverAccountRepository repository() => DriverAccountRepository(
    ApiClient(
      client: MockClient((request) async {
        seen.add(request);
        return http.Response(
          jsonEncode(answer),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );

  setUp(() {
    seen = [];
    answer = {'items': [], 'nextCursor': null};
  });

  Map<String, Object?> row(String id, {Object? group, Object? important}) => {
    'notificationId': id,
    'kind': 'payout_sent',
    'title': 't',
    'body': 'b',
    'at': '2026-12-04T10:00:00Z',
    'read': false,
    'group': ?group,
    'important': ?important,
  };

  group('ServerNotification group and important', () {
    test('parses group and important', () {
      final n = ServerNotification.fromJson(
        row('n1', group: 'money', important: true),
      );
      expect(n.group, NoticeGroup.money);
      expect(n.important, isTrue);
      final read = n.asRead();
      expect(read.group, NoticeGroup.money);
      expect(read.important, isTrue);
    });

    test('a row without them is ungrouped and not important', () {
      final n = ServerNotification.fromJson(row('n1'));
      expect(n.group, isNull);
      expect(n.important, isFalse);
    });

    test('an unknown group string does not throw', () {
      final n = ServerNotification.fromJson(
        row('n1', group: 'weather', important: 'yes'),
      );
      expect(n.group, isNull);
      expect(n.important, isFalse);
    });

    test('data.ticketId is read', () {
      final n = ServerNotification.fromJson({
        ...row('n1', group: 'messages'),
        'kind': 'support_reply',
        'data': {'ticketId': 'T-9'},
      });
      expect(n.ticketId, 'T-9');
      expect(n.asRead().ticketId, 'T-9');
    });
  });

  group('GET /notifications filters', () {
    test('group, cursor and limit build the query', () async {
      await repository().notifications(
        group: const [NoticeGroup.messages],
        cursor: 'c 1',
      );
      final uri = seen.single.url;
      expect(uri.path, '/api/v1/notifications');
      expect(uri.queryParametersAll['group'], ['messages']);
      expect(uri.queryParameters['cursor'], 'c 1');
      expect(uri.queryParameters['limit'], '50');
      expect(uri.queryParameters.containsKey('excludeGroup'), isFalse);
    });

    test('excludeGroup is repeated per group', () async {
      await repository().notifications(
        excludeGroup: const [NoticeGroup.messages, NoticeGroup.money],
      );
      expect(seen.single.url.queryParametersAll['excludeGroup'], [
        'messages',
        'money',
      ]);
      expect(seen.single.url.queryParameters.containsKey('group'), isFalse);
    });

    test('both filters throw before any request is sent', () async {
      await expectLater(
        repository().notifications(
          group: const [NoticeGroup.trips],
          excludeGroup: const [NoticeGroup.messages],
        ),
        throwsArgumentError,
      );
      expect(seen, isEmpty);
    });

    test('a page carries the next cursor', () async {
      answer = {
        'items': [row('n1')],
        'nextCursor': 'next-1',
      };
      final page = await repository().notificationsPage();
      expect(page.items.single.notificationId, 'n1');
      expect(page.nextCursor, 'next-1');
    });

    test(
      'the app no longer drops kinds itself (the server hides them)',
      () async {
        answer = {
          'items': [
            {...row('n1'), 'kind': 'surge_started'},
          ],
        };
        final items = await repository().notifications();
        expect(items.single.kind, 'surge_started');
      },
    );
  });

  // Owner rule (v0.18.5 chat.appStorage.noBellNotice, "Never store
  // messages between rider or driver in driver app"): even an older server
  // that still sends a chat row never reaches the screen or a cache.
  test(
    'a trip_message row is dropped at the repository, on every read',
    () async {
      final chat = {...row('c1'), 'kind': 'trip_message'};
      answer = {
        'items': [chat, row('n1')],
        'nextCursor': null,
      };
      final repo = repository();
      expect((await repo.notifications()).map((n) => n.notificationId), ['n1']);
      expect(
        (await repo.notificationsPage(
          group: const [NoticeGroup.trips],
        )).items.map((n) => n.notificationId),
        ['n1'],
      );
    },
  );

  group('GET /notifications/unread-counts', () {
    test('parses total, important, the four groups and ungrouped', () async {
      answer = {
        'total': 9,
        'important': 3,
        'byGroup': {'trips': 1, 'money': 2, 'account': 0, 'messages': 4},
        'ungrouped': 2,
      };
      final counts = await repository().unreadCounts();
      expect(seen.single.url.path, '/api/v1/notifications/unread-counts');
      expect(counts.total, 9);
      expect(counts.important, 3);
      expect(counts.of(NoticeGroup.trips), 1);
      expect(counts.of(NoticeGroup.money), 2);
      expect(counts.of(NoticeGroup.account), 0);
      expect(counts.of(NoticeGroup.messages), 4);
      expect(counts.ungrouped, 2);
    });

    test('missing numbers read as 0', () async {
      answer = {'total': 1};
      final counts = await repository().unreadCounts();
      expect(counts.total, 1);
      expect(counts.important, 0);
      expect(counts.of(NoticeGroup.messages), 0);
    });
  });
}
