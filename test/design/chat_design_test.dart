import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_chat.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/movera_page.dart';

import 'design_pages_harness.dart';

/// The message screen with the rider (approved picture wmsg1): his own
/// words blue on the right, the rider's grey on the left, the time and the
/// translate link under them, the chips, the field and "Send". What the
/// screen does is tested in test/g9 and test/audit; this is its look, its
/// touch areas and large text.
class _Server {
  bool historyDown = false;

  /// What a send answers; null = never (the message stays "Sending…").
  int? sendStatus = 201;
  final Completer<http.Response> hanging = Completer();
  int sends = 0;
  List<Map<String, dynamic>> items = [
    _message('d1', 'driver', "I'm on my way.", '11:32'),
    _message('r1', 'rider', 'Hi! I am by the blue door.', '11:33'),
    _message('d2', 'driver', "I've arrived at the pickup point.", '11:36'),
    _message('r2', 'rider', 'Coming out now, 1 minute.', '11:36'),
  ];
  List<String> chips = ["I'm here, outside", 'On my way', '2 minutes'];

  static Map<String, dynamic> _message(
    String id,
    String from,
    String text,
    String clock, {
    String? auto,
  }) {
    final at = DateTime.parse('2026-12-24T$clock:00');
    return {
      'messageId': id,
      'tripId': 't1',
      'from': from,
      'text': text,
      'at': at.toUtc().toIso8601String(),
      'auto': ?auto,
    };
  }

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  late final LiveTripChat chat = LiveTripChat(
    api: ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/messages/options')) {
          return _json({
            'quickReplies': [
              for (final (i, chip) in chips.indexed)
                {
                  'id': 'c$i',
                  'text': {'en': chip, 'sv': chip, 'fr': chip},
                },
            ],
            'translation': true,
            'autoTranslate': false,
            'maxLength': 40,
          });
        }
        if (path.endsWith('/messages')) {
          if (request.method == 'POST') {
            sends++;
            final status = sendStatus;
            if (status == null) return hanging.future;
            if (status != 201) {
              return _json({'code': 'forbidden', 'message': 'No.'}, status);
            }
            final text = (jsonDecode(request.body) as Map)['text'] as String;
            return _json(_message('s$sends', 'driver', text, '11:37'), 201);
          }
          return historyDown
              ? _json({'code': 'forbidden', 'message': 'No.'}, 403)
              : _json({'items': items, 'nextCursor': null});
        }
        return _json({'code': 'forbidden', 'message': 'No.'}, 403);
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Finder _key(String name) => find.byKey(ValueKey<String>(name));

Finder _bubble(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate(
    (w) =>
        w.key == const ValueKey<String>('chat-own-message') ||
        w.key == const ValueKey<String>('chat-rider-message'),
  ),
);

Future<GlobalKey> _open(
  WidgetTester t,
  _Server server, {
  String rider = 'Anna',
}) async {
  final key = await pumpDesignPage(
    t,
    Chat(riderDisplayName: rider, tripId: 't1', liveChat: server.chat),
  );
  await t.runAsync(
    () => precacheImage(
      const AssetImage(RideSheet.call),
      t.element(find.byType(Chat)),
    ),
  );
  await t.pumpAndSettle();
  return key;
}

void main() {
  setUpAll(loadDesignFonts);
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await _open(t, _Server());
    await designShot(t, key, 'wmsg1-built');

    final own = t.getRect(_bubble("I'm on my way."));
    final his = t.getRect(_bubble('Hi! I am by the blue door.'));
    expect(own.right, closeTo(393 - 15.6, .5));
    expect(his.left, closeTo(15.6, .5));
    // One line of words: 42.3 high in the picture.
    expect(own.height, closeTo(43.1, 1));
    Color? fill(String text) =>
        (t.widget<Container>(_containerOf(text)).decoration! as BoxDecoration)
            .color;
    expect(fill("I'm on my way."), MoveraPageColors.blue);
    expect(fill('Hi! I am by the blue door.'), const Color(0xFFF1F2F7));
    // The link stands beside the time, on its line.
    final time = t.getRect(find.text('11:33'));
    final link = t.getRect(find.text('Translate to English').first);
    expect(link.center.dy, closeTo(time.center.dy, .5));
    expect(link.left, greaterThan(time.right));
    expect(find.text('Send'), findsOneWidget);
    expect(find.text('Send message…'), findsOneWidget);
  });

  testWidgets('every touch area is 44 or more; a touch on the edge of the '
      'bubble is the link', (t) async {
    await _open(t, _Server());
    for (final area in [
      find.byTooltip('Back'),
      find.byTooltip('Call rider'),
      find.byTooltip('Send message'),
      _key('chat-quick-reply-c1'),
    ]) {
      final size = t.getSize(area);
      expect(size.height, greaterThanOrEqualTo(44), reason: '$area');
      expect(size.width, greaterThanOrEqualTo(44), reason: '$area');
    }
    final link = t.getRect(_key('chat-translate').first);
    expect(link.height + 8, greaterThanOrEqualTo(44));
    await t.tapAt(link.topCenter - const Offset(0, 7));
    await t.pumpAndSettle();
    expect(_key('chat-call-notice'), findsOneWidget);
  });

  testWidgets('support with its name, automatic, sending, not sent: a tap '
      'on the red words sends again', (t) async {
    final server = _Server()
      ..items = [
        _Server._message(
          'a1',
          'driver',
          "I've arrived at the pickup point.",
          '11:30',
          auto: 'arrived',
        ),
        _Server._message('s1', 'support', 'Hi, this is Movera.', '11:31'),
        _Server._message('r1', 'rider', 'I see you!', '11:32'),
      ];
    final key = await _open(t, server);
    expect(find.text('Automatic · 11:30'), findsOneWidget);
    expect(
      t.getRect(_key('chat-support-sender')).bottom,
      lessThan(t.getRect(_bubble('Hi, this is Movera.')).top),
    );
    server.sendStatus = 403;
    await t.enterText(find.byType(TextFormField), 'By the gate');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    await t.pumpAndSettle(const Duration(seconds: 6));
    final failed = find.text('Not sent · Tap to retry');
    expect(failed, findsOneWidget);
    server.sendStatus = null;
    await t.enterText(find.byType(TextFormField), 'Two minutes');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    expect(find.text('Sending…'), findsOneWidget);
    await designShot(t, key, 'wmsg1-states');

    server.sendStatus = 201;
    final before = server.sends;
    await t.tap(failed);
    await t.pumpAndSettle();
    expect(server.sends, before + 1);
    expect(failed, findsNothing);
    server.hanging.complete(
      server._json(_Server._message('s9', 'driver', 'Two minutes', '11:38')),
    );
    await t.pumpAndSettle();
    expect(find.text('Sending…'), findsNothing);
  });

  testWidgets('history not loaded: the line with Retry, then the messages', (
    t,
  ) async {
    final server = _Server()..historyDown = true;
    final key = await _open(t, server);
    expect(find.text('Earlier messages could not be loaded.'), findsOneWidget);
    await designShot(t, key, 'wmsg1-history-failed');
    server.historyDown = false;
    await t.tap(_key('chat-history-retry'));
    await t.pumpAndSettle();
    expect(find.text('Hi! I am by the blue door.'), findsOneWidget);
    expect(_key('chat-history-retry'), findsNothing);
  });

  testWidgets(
    'closed after the trip: no messages (contract: none is kept), no chips, '
    'the line, pale Send',
    (t) async {
      final server = _Server();
      final key = await _open(t, server);
      server.chat.markClosed('t1');
      await t.pumpAndSettle();
      await designShot(t, key, 'wmsg1-closed');
      expect(_key('chat-closed'), findsOneWidget);
      expect(find.text('Hi! I am by the blue door.'), findsNothing);
      expect(_key('chat-quick-replies'), findsNothing);
      expect(t.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    },
  );

  testWidgets('many chips scroll sideways; the counter; the call notice', (
    t,
  ) async {
    final server = _Server()
      ..chips = [
        "I'm here, outside",
        'On my way',
        '5 minutes away',
        'Heavy traffic',
        'OK, got it!',
      ];
    final key = await _open(t, server);
    final last = _key('chat-quick-reply-c4');
    expect(t.getRect(last).left, greaterThan(393));
    await t.enterText(
      find.byType(TextFormField),
      'I wait by the main entrance, red car ok',
    );
    await t.tap(find.byTooltip('Call rider'));
    await t.pumpAndSettle();
    expect(_key('chat-length-counter'), findsOneWidget);
    expect(_key('chat-call-notice'), findsOneWidget);
    await designShot(t, key, 'wmsg1-notice');
    await t.drag(_key('chat-quick-replies'), const Offset(-600, 0));
    await t.pumpAndSettle();
    expect(t.getRect(last).right, lessThanOrEqualTo(393));
    await t.pump(const Duration(seconds: 5));
  });

  for (final width in [393.0, 320.0]) {
    testWidgets('no messages yet and the keyboard up, $width wide', (t) async {
      final key = GlobalKey();
      await _openAt(t, key, _Server()..items = [], Size(width, 760));
      expect(find.byType(SenderMessage), findsNothing);
      await designShot(t, key, 'wmsg1-empty-${width.round()}');
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.enterText(find.byType(TextFormField), 'By the gate');
      await t.pumpAndSettle();
      for (final part in [
        find.byType(TextFormField),
        find.byTooltip('Send message'),
        _key('chat-quick-reply-c0'),
      ]) {
        expect(t.getRect(part).bottom, lessThanOrEqualTo(760 - 300));
        expect(part.hitTestable(), findsOneWidget);
      }
      await designShot(t, key, 'wmsg1-keyboard-${width.round()}');
    });
  }

  for (final language in ['en', 'sv', 'fr']) {
    for (final width in [320.0, 393.0]) {
      for (final scale in [1.0, 2.0, 3.12]) {
        testWidgets('$language $width wide, text $scale: nothing is cut, '
            'the field and Send are there', (t) async {
          DriverAppTexts.language = language;
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final server = _Server()
            ..chips = ['Jag är här, utanför', 'OK, uppfattat!'];
          final key = GlobalKey();
          await _openAt(t, key, server, Size(width, 700));
          expect(t.takeException(), isNull);
          final send = t.getRect(find.byTooltip(tr.chatSend));
          expect(send.right, lessThanOrEqualTo(width));
          expect(send.bottom, lessThanOrEqualTo(700 - 34));
          expect(
            t.getSize(find.byType(TextFormField)).width,
            greaterThanOrEqualTo(110),
          );
          final word = t.getRect(find.text(tr.supportReplySend));
          expect(word.left, greaterThanOrEqualTo(send.left));
          expect(word.right, lessThanOrEqualTo(send.right));
          await designShot(t, key, 'wmsg1-$language-${width.round()}-$scale');
        });
      }
    }
  }
}

Finder _containerOf(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(Container)).first;

Future<void> _openAt(
  WidgetTester t,
  GlobalKey key,
  _Server server,
  Size size,
) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 20, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 20, bottom: 34),
          ),
          child: child!,
        ),
        home: Chat(
          riderDisplayName: 'Maximiliana',
          tripId: 't1',
          liveChat: server.chat,
        ),
      ),
    ),
  );
  await t.runAsync(
    () => precacheImage(
      const AssetImage(RideSheet.call),
      t.element(find.byType(Chat)),
    ),
  );
  await t.pumpAndSettle();
}
