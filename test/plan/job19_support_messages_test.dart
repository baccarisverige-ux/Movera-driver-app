import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/home/components/driver_suspended_sheet.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Job 19 (B5), driver part: three faults of the support messages.
const _ticketsPath = '/api/v1/support/tickets';
const _topicsPath = '/api/v1/support/topics';

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async =>
      throw StateError('no location in this test');
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response _error(int status, String code, [String? reason]) => _json({
  'code': code,
  'message': 'x',
  'requestId': 'r',
  'retryable': false,
  'reason': ?reason,
}, status);

http.Response _created() => _json({
  'ticketId': 'tkt_1',
  'category': 'account',
  'subject': 'Paused',
  'status': 'open',
  'messages': <Object>[],
}, 201);

/// The seven topics the open list of the write sheet offers.
Future<List<String>> _offeredTopics(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('live-ticket-category')));
  await tester.pumpAndSettle();
  return [
    for (final topic in supportTopics)
      if (find.text(supportCategoryLabel(topic)).evaluate().isNotEmpty) topic,
  ];
}

Future<void> _openWriteSheet(
  WidgetTester tester,
  http.Response Function(http.Request) answer,
) async {
  final tickets = ServerSupportTickets(
    api: ApiClient(
      client: MockClient((request) async => answer(request)),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(home: LiveSupportInbox(tickets: tickets)),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('live-ticket-new')));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('live-ticket-send')), findsOneWidget);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => LiveDriverServices.instance = null);

  testWidgets('B5.1: in the live app, what a suspended driver writes after '
      '"Contact support" reaches the server', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final posted = <http.Request>[];
    final client = MockClient((request) async {
      if (request.url.path == _ticketsPath && request.method == 'POST') {
        posted.add(request);
        return _created();
      }
      return switch (request.url.path) {
        _ticketsPath => _json({'items': <Object>[], 'nextCursor': null}),
        _topicsPath => _json({'country': 'SE', 'topics': supportTopics}),
        _ => http.Response('', 503),
      };
    });
    final origin = Uri.parse('https://api.test.movera.se');
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final live = LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    await tester.runAsync(loadDeferredScreens);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDriverSuspendedSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('driver-suspended-support')));
    await tester.pumpAndSettle();
    // The one way to write, whichever support screen opened.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'Paused');
    await tester.enterText(fields.at(1), 'Why is my account paused?');
    await tester.pumpAndSettle();
    final liveSend = find.byKey(const ValueKey('live-ticket-send'));
    final send = liveSend.evaluate().isNotEmpty
        ? liveSend
        : find.widgetWithText(FilledButton, tr.supportSaveDraftDemo);
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();

    final onPhone = (await SharedPreferences.getInstance()).getString(
      LocalSupportRepository.key,
    );
    await tester.pumpWidget(const SizedBox());
    await live.dispose();
    expect(
      posted,
      hasLength(1),
      reason: 'no POST $_ticketsPath; kept on the phone only: $onPhone',
    );
    expect(jsonDecode(posted.single.body)['text'], 'Why is my account paused?');
  });

  testWidgets('B5.4a: a topic that was switched off (400 topic_off) is not '
      'answered with "Could not send. Try again."', (tester) async {
    var asked = 0;
    await _openWriteSheet(tester, (request) {
      if (request.url.path == _topicsPath) {
        asked++;
        return _json({
          'country': 'SE',
          'topics': ['help', 'payment'],
        });
      }
      if (request.method == 'POST') {
        return _error(400, 'invalid_request', 'topic_off');
      }
      return _json({'items': <Object>[], 'nextCursor': null});
    });
    await tester.enterText(
      find.byKey(const ValueKey('live-ticket-subject')),
      'Hello',
    );
    await tester.enterText(
      find.byKey(const ValueKey('live-ticket-message')),
      'Hello',
    );
    await tester.tap(find.byKey(const ValueKey('live-ticket-send')));
    await tester.pumpAndSettle();
    // Trying again with the same topic is refused every time.
    expect(
      find.text(tr.supportSendFailed),
      findsNothing,
      reason: 'the generic text shows; topics were asked $asked time(s)',
    );
  });

  testWidgets('control: the topics the server names are the ones offered', (
    tester,
  ) async {
    await _openWriteSheet(
      tester,
      (request) => request.url.path == _topicsPath
          ? _json({
              'country': 'SE',
              'topics': ['help', 'payment'],
            })
          : _json({'items': <Object>[], 'nextCursor': null}),
    );
    expect(await _offeredTopics(tester), ['help', 'payment']);
  });

  testWidgets('B5.4b: when the topic list fails to load, the app does not '
      'offer all seven topics as if they were on', (tester) async {
    await _openWriteSheet(
      tester,
      (request) => request.url.path == _topicsPath
          ? _error(500, 'internal')
          : _json({'items': <Object>[], 'nextCursor': null}),
    );
    expect(await _offeredTopics(tester), isNot(supportTopics));
  });
}
