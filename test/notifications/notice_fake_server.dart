import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/support/server_support_tickets.dart';

/// Job 4 (contract v0.18.202): a mocked movera-server for the driver's
/// notifications (the server is not deployed yet). It filters by group /
/// excludeGroup, pages with a cursor and answers the unread counts.
class FakeNoticeServer {
  final List<http.Request> seen = [];
  final List<Map<String, Object?>> rows = [];
  Map<String, Object?> counts = {
    'total': 0,
    'important': 0,
    'byGroup': {'trips': 0, 'money': 0, 'account': 0, 'messages': 0},
    'ungrouped': 0,
  };
  int pageSize = 50;

  /// Answers to replace the normal one (path + query → response).
  final Map<String, FutureOr<http.Response> Function(http.Request)> override =
      {};

  /// Fails the next list request whose query has a cursor.
  bool failNextPage = false;
  bool failCounts = false;

  static http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  static Map<String, Object?> row(
    String id, {
    String kind = 'reservation_new',
    String? group = 'trips',
    bool important = false,
    bool read = false,
    String? title,
    String body = 'text',
    DateTime? at,
    Map<String, Object?>? data,
  }) => {
    'notificationId': id,
    'kind': kind,
    'title': title ?? 'Title $id',
    'body': body,
    'at': (at ?? DateTime.utc(2026, 12, 4, 10)).toIso8601String(),
    'read': read,
    'group': ?group,
    'important': important,
    'data': ?data,
  };

  int count(String method, String path) =>
      seen.where((r) => r.method == method && r.url.path == path).length;

  List<Uri> lists() => [
    for (final r in seen)
      if (r.method == 'GET' && r.url.path == '/api/v1/notifications') r.url,
  ];

  Future<http.Response> _answer(http.Request request) async {
    seen.add(request);
    final key = '${request.method} ${request.url.path}';
    final special = override[key];
    if (special != null) return await special(request);
    if (key == 'GET /api/v1/notifications/unread-counts') {
      if (failCounts) return json(503, {'code': 'unavailable'});
      return json(200, counts);
    }
    if (key == 'GET /api/v1/notifications') {
      final q = request.url.queryParametersAll;
      final cursor = request.url.queryParameters['cursor'];
      if (cursor != null && failNextPage) {
        failNextPage = false;
        return json(503, {'code': 'unavailable', 'message': 'down'});
      }
      final groups = q['group'] ?? const [];
      final excluded = q['excludeGroup'] ?? const [];
      final matching = [
        for (final r in rows)
          if ((groups.isEmpty || groups.contains(r['group'])) &&
              !(r['group'] != null && excluded.contains(r['group'])))
            r,
      ];
      final start = cursor == null ? 0 : int.parse(cursor);
      final end = (start + pageSize).clamp(0, matching.length);
      return json(200, {
        'items': matching.sublist(start, end),
        'nextCursor': end < matching.length ? '$end' : null,
      });
    }
    if (key == 'GET /api/v1/support/tickets' && tickets != null) {
      return json(200, {'items': tickets, 'nextCursor': null});
    }
    if (request.method == 'POST' &&
        request.url.path.startsWith('/api/v1/notifications/') &&
        request.url.path.endsWith('/read')) {
      final id = request.url.pathSegments[request.url.pathSegments.length - 2];
      final r = rows.firstWhere((r) => r['notificationId'] == id);
      r['read'] = true;
      return json(200, r);
    }
    return json(503, {'code': 'unavailable', 'message': 'down'});
  }

  ApiClient _api() => ApiClient(
    client: MockClient(_answer),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  DriverAccountSession session() =>
      DriverAccountSession(repository: DriverAccountRepository(_api()));

  /// The driver's support tickets on this server ([tickets]).
  ServerSupportTickets support() => ServerSupportTickets(api: _api());

  /// `GET /support/tickets`; null: it cannot be read.
  List<Map<String, Object?>>? tickets = [];

  static Map<String, Object?> ticket(
    String id, {
    String subject = 'Wrong drop-off address',
    String category = 'ride_dispute',
    String status = 'open',
    String origin = 'person',
    bool unread = false,
    required DateTime at,
    Map<String, Object?>? last,
  }) => {
    'ticketId': id,
    'subject': subject,
    'category': category,
    'status': status,
    'origin': origin,
    'unread': unread,
    'lastMessageAt': at.toUtc().toIso8601String(),
    'lastMessage': ?last,
  };
}

/// Opens [screen] over a plain first page (Back returns there).
Future<void> hostScreen(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(400, 900),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('open'),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => screen)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
}
