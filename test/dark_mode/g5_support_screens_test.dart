import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/calls/call_engine.dart';
import 'package:movera/core/calls/trip_call_session.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_chat.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/common/chat/call_screen.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/support_inbox.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../calls/in_app_call_test.dart' show FakeApi, FakeEngine;
import '../design/design_pages_harness.dart';
import '../g9/chat_sound_ring_test.dart' show FakeTones;
import '../support/trip_picker_fixtures.dart';
import 'contrast_harness.dart';

/// Dark mode G5 (plan DARK-MODE-DRIVER-PLAN-2026-12-30): support, the trip
/// chat and the in-app call read in light AND dark, with the app's own two
/// themes. Only colours moved: every word, action and handler is as before
/// (their own tests, unchanged, say so). The drawn support robot and the
/// photos people send are pictures and stay as they are.
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    // Pictures only (as G1 and G4): the app's own text (Roboto) in Inter,
    // so the owner sees words, not the test font's boxes.
    if (Platform.environment['DARK_SHOTS'] != null) {
      final roboto = FontLoader('Roboto');
      for (final w in ['400', '500', '600']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    // No loudspeaker here: the ring of an incoming call is only noted.
    AppTones.debugCreate = FakeTones.new;
  });
  tearDown(() {
    AppTones.debugCreate = null;
    DriverAppTexts.language = 'en';
  });

  /// Pictures for the owner when DARK_SHOTS is set to a folder (never CI).
  final shots = Platform.environment['DARK_SHOTS'];

  /// Dark reads (4.5:1, icons 3:1). Light is today exactly (Fable
  /// 2026-12-30, answer (a)): a text that reads below that TODAY is named in
  /// [lightToday] with its ratio, for light only; a new light failure is
  /// still red. [bothModes]: named exceptions, left out in both modes
  /// (drawn the same in both, or not seen at all).
  /// [make] builds a fresh screen for each mode (a call or a chat keeps its
  /// own state); its settle walks to the step that is judged.
  Future<void> readable(
    WidgetTester t,
    Future<_Screen> Function(WidgetTester t) make, {
    required String shot,
    Map<String, String> lightToday = const {},
    Map<String, String> bothModes = const {},
    Size size = const Size(393, 852),
  }) async {
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      final screen = await make(t);
      issues.addAll(
        await contrastIssuesIn(
          t,
          (_) => screen.page,
          mode: mode,
          light: moveraLightTheme(),
          dark: moveraDarkTheme(),
          size: size,
          settle: (t) async {
            await t.pump(const Duration(milliseconds: 400));
            await screen.settle?.call(t);
            await _pictures(t);
          },
        ),
      );
      await _shot(t, shots, '$shot-${mode.name}');
      // A call or a chat stops its timers.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
    final unexpected = [
      for (final i in issues)
        if (!bothModes.containsKey(i.text) &&
            (i.mode == ThemeMode.dark || !lightToday.containsKey(i.text)))
          i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  const today = 'light as it is today; owner decides';
  // The named exceptions (Fable 2026-12-30), and what is not seen.
  const blue =
      'white on the brand blue, the same in both modes (3.39:1 today), as '
      'the kit button';
  const under =
      'on the Support page under the open page: not seen (the light menu '
      'support card)';
  const behind = 'behind the calendar sheet: not seen';
  // Disabled buttons (WCAG 1.4.3 asks nothing of them); light as today.
  const off = 'a button that cannot be used; $today';
  final card = {'Chat with Movera Support': under, 'Write to Movera': under};

  // ---- Support (live) -------------------------------------------------

  testWidgets('Support: home with a ticket', (t) async {
    await readable(
      t,
      (t) async => _Screen(LiveSupportInbox(tickets: _Tickets().api)),
      shot: 'g5-support',
    );
  });

  testWidgets('Support: a conversation', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        LiveSupportInbox(tickets: _Tickets().api),
        settle: (t) => _tap(t, 'live-ticket-tkt_1'),
      ),
      shot: 'g5-support-chat',
      lightToday: {
        'Write a message': '2.82:1 (8A93A0 on F1F4F8) $today',
        'A': '4.11:1 (0573E0 on E6F3FF) $today',
        'Movera Support': '4.38:1 (737984 on white) $today',
      },
      bothModes: card,
    );
  });

  for (final (step, name) in const [
    (0, 'safety'),
    (1, 'trip-picker'),
    (2, 'days'),
    (3, 'write'),
    (4, 'sent'),
    (5, 'solved'),
  ]) {
    testWidgets('Support flow: $name', (t) async {
      await readable(
        t,
        (t) async => _flow(step),
        shot: 'g5-support-$name',
        lightToday: {
          'Write a message': '2.82:1 (8A93A0 on F1F4F8) $today',
          'Closed': '4.20:1 (6E7683 on F4F5F8) $today',
          'Leave a comment (optional)': '2.82:1 (8A93A0 on F1F4F8) $today',
          'Send': '2.14:1 (98A1AE on E4E9F0) $off',
        },
        bothModes: card,
      );
    });
  }

  testWidgets('Trip picker: the calendar, several days', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        TripPickerPage(clock: () => pickerNow, load: () async => pickerTrips()),
        settle: (t) async {
          await _tap(t, 'trip-picker-pick-date');
          await t.tap(find.text(tr.tripPickerSeveralDays));
          await t.pumpAndSettle();
          await _tap(t, 'trip-picker-day-2026-12-14');
          await _tap(t, 'trip-picker-day-2026-12-20');
        },
      ),
      shot: 'g5-trip-picker-calendar',
      lightToday: {
        for (final d in ['M', 'T', 'F', 'S'])
          d: '4.19:1 (777C86 on white) $today',
        for (var d = 25; d <= 31; d++)
          '$d': '1.87:1 (B9BEC7 on white, days to come) $off',
      },
      bothModes: {
        '14': blue,
        '20': blue,
        'Show 2 trips': blue,
        for (final s in [
          'Today • 21:14',
          'Today • 18:40',
          'MV-48213',
          'MV-48190',
          '14 Dec • 08:00',
          'Salem centrum',
          'Choose',
        ])
          s: behind,
      },
    );
  });

  // ---- Support (on the phone only, demo) ------------------------------

  testWidgets('Support on the phone (demo)', (t) async {
    await readable(
      t,
      (t) async => const _Screen(SupportInboxScreen()),
      shot: 'g5-support-local',
      bothModes: {
        // Asked the Fable (2026-12-30): fixed green with a white mark.
        'icon U+F01F5':
            'white mark on the green button, the same in both modes '
            '(2.39:1 today); asked',
      },
    );
  });

  // ---- The trip chat --------------------------------------------------

  testWidgets('Trip chat', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        Chat(riderDisplayName: 'Anna', tripId: 't1', liveChat: _chat()),
      ),
      shot: 'g5-chat',
      lightToday: {
        for (final s in ['Automatic · 11:30', '11:31', '11:32', '11:33', '·'])
          s: '4.19:1 (777C86 on white) $today',
        'Send message…': '3.75:1 (777C86 on F1F2F7) $today',
      },
      bothModes: {
        "I'm on my way.": blue,
        "I've arrived at the pickup point.": blue,
        'Send': blue,
      },
    );
  });

  testWidgets('Trip chat: the notice line', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        Chat(riderDisplayName: 'Anna', tripId: 't1', liveChat: _chat()),
        settle: (t) async {
          await t.tap(find.byKey(const ValueKey('chat-translate')).first);
          await t.pumpAndSettle();
        },
      ),
      shot: 'g5-chat-notice',
      lightToday: {
        for (final s in ['Automatic · 11:30', '11:31', '11:32', '11:33', '·'])
          s: '4.19:1 (777C86 on white) $today',
        'Send message…': '3.75:1 (777C86 on F1F2F7) $today',
      },
      bothModes: {
        "I'm on my way.": blue,
        "I've arrived at the pickup point.": blue,
        'Send': blue,
      },
    );
  });

  // ---- The in-app call ------------------------------------------------

  const phone = Size(402, 874);

  testWidgets('Call: calling', (t) async {
    await readable(
      t,
      (t) async {
        final call = _Call.out();
        await t.runAsync(call.session.start);
        return call.screen();
      },
      shot: 'g5-call-calling',
      size: phone,
    );
  });

  testWidgets('Call: the rider calls (Answer / Decline)', (t) async {
    await readable(
      t,
      (t) async => _Call.incoming().screen(),
      shot: 'g5-call-incoming',
      size: phone,
    );
  });

  testWidgets('Call: in call, muted', (t) async {
    await readable(
      t,
      (t) async {
        final call = _Call.out();
        return call.screen(
          settle: (t) async {
            await call.connect(t);
            await t.tap(find.byKey(const ValueKey('call-mute')));
            await t.pump(const Duration(milliseconds: 50));
          },
        );
      },
      shot: 'g5-call-muted',
      size: phone,
    );
  });

  testWidgets('Call: failed', (t) async {
    await readable(
      t,
      (t) async {
        final call = _Call.out()..api.startError = StateError('x');
        await t.runAsync(call.session.start);
        return call.screen();
      },
      shot: 'g5-call-failed',
      size: phone,
      lightToday: {
        for (final s in ['Mute', 'End', 'Speaker'])
          s: '2.60:1 (9AA1AD on white) $off',
        for (final s in ['icon U+E3E1', 'icon U+E127', 'icon U+E6C5'])
          s: '2.20:1 (9AA1AD on E9ECF2) $off',
      },
    );
  });

  // ---- What stays the same in both modes ------------------------------

  test('safety and call colours stay the same in both modes', () {
    const l = SupportColours.light, d = SupportColours.dark;
    // End / Decline red and Answer green, white glyphs on them.
    expect(d.callEnd, l.callEnd);
    expect(d.callAnswer, l.callAnswer);
    expect(d.onCallColour, l.onCallColour);
    // The call person picture keeps its own white ground.
    expect(d.callFace, l.callFace);
    // The dark notice and its words.
    expect(d.chatToast, l.chatToast);
    expect(d.onChatToast, l.onChatToast);
    expect(d.onBrand, l.onBrand);
    for (final (ink, ground, what) in [
      (d.onCallColour, d.callEnd, 'white on End'),
      (d.onChatToast, d.chatToast, 'white on the notice'),
      (d.onPickerChosen, d.callInk, 'a chosen chip, turned round'),
    ]) {
      expect(contrastRatio(ink, ground), greaterThanOrEqualTo(3), reason: what);
    }
  });
}

class _Screen {
  const _Screen(this.page, {this.settle});

  final Widget page;
  final Future<void> Function(WidgetTester t)? settle;
}

Future<void> _tap(WidgetTester t, String key) async {
  final at = find.byKey(ValueKey<String>(key));
  await t.ensureVisible(at);
  await t.pumpAndSettle();
  await t.tap(at);
  await t.pumpAndSettle();
}

Future<void> _pictures(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pumpAndSettle();
}

Future<void> _shot(WidgetTester t, String? dir, String name) async {
  if (dir == null) return;
  final render = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await t.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

ApiClient _api(Future<http.Response> Function(http.Request r) answer) =>
    ApiClient(
      client: MockClient(answer),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );

/// Support with one open ticket (as test/design/support_design_test.dart).
class _Tickets {
  ServerSupportTickets get api => ServerSupportTickets(
    api: _api((request) async {
      final path = request.url.path;
      if (path.endsWith('/support/topics')) {
        return _json({'country': 'SE', 'topics': supportTopics});
      }
      if (path.endsWith('/support/tickets/tkt_1')) {
        return _json({
          'ticketId': 'tkt_1',
          'subject': 'Missing payout',
          'category': 'payment',
          'status': 'open',
          'messages': [
            {
              'from': 'driver',
              'text': 'Hi! My payout for last week has not come.',
            },
            {
              'from': 'support',
              'text': 'Hi! We are checking it now.',
              'supportName': 'Anna',
            },
            {'from': 'driver', 'text': 'Thanks!'},
          ],
        });
      }
      return _json({
        'items': [
          {
            'ticketId': 'tkt_1',
            'subject': 'Missing payout',
            'category': 'payment',
            'status': 'open',
            'unread': true,
          },
        ],
        'nextCursor': null,
      });
    }),
  );
}

/// The four steps of test/design/driver_support_design_test.dart, walked
/// up to [step]: 0 the safety topic, 1 the trip picker, 2 the chosen days,
/// 3 writing, 4 sent, 5 solved with the rating.
_Screen _flow(int step) {
  String id(String short) => short.replaceFirst('MV-', 'trp_01JFX2570');
  final ticket = <String, Object?>{};
  final api = _api((request) async {
    final path = request.url.path;
    if (path.endsWith('/topics')) {
      return _json({'country': 'SE', 'topics': supportTopics});
    }
    if (path.endsWith('/details')) {
      return _json({
        'tripId': id('MV-48213'),
        'status': 'completed',
        'createdAt': '2026-12-24T19:50:00Z',
        'pickedUp': true,
        'pickup': {'address': 'Sergels torg, Stockholm'},
        'dropoff': {'address': 'Centralstationen, Stockholm'},
        'paymentMethod': 'cash',
        'summary': {
          'earnings': {'amountMinor': 19500, 'currency': 'SEK'},
          'fare': {'amountMinor': 24400, 'currency': 'SEK'},
        },
      });
    }
    if (request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      ticket.addAll({
        'ticketId': 'tkt_1',
        'category': body['category'],
        'subject': body['subject'],
        'tripId': body['tripId'],
        'status': 'open',
        'messages': <Object>[
          {'from': 'driver', 'text': body['text']},
        ],
      });
      return _json(ticket);
    }
    return path.endsWith('/tickets')
        ? _json({'items': <Object>[], 'nextCursor': null})
        : _json(ticket);
  });
  return _Screen(
    LiveSupportInbox(
      tickets: ServerSupportTickets(api: api),
      clock: () => pickerNow,
      tripPicker: (topic) => TripPickerPage(
        withoutTrip: topic == 'safety',
        clock: () => pickerNow,
        load: () async => [
          for (final r in pickerTrips())
            TripHistoryRecord(
              tripId: id(r.tripId),
              riderName: r.riderName,
              whenLabel: '',
              pickup: 'Sergels torg 1, 111 57 Stockholm',
              dropoff: r.dropoff,
              fare: r.fare,
              category: r.category,
              paymentMethod: 'cash',
              completedAt: r.completedAt,
              status: r.status,
            ),
        ],
      ),
    ),
    settle: (t) async {
      if (step == 0) return _tap(t, 'support-topic-safety');
      await _tap(t, 'support-topic-lost_item');
      if (step == 1) return;
      if (step == 2) {
        await _tap(t, 'trip-picker-pick-date');
        await _tap(t, 'trip-picker-previous-week');
        await _tap(t, 'trip-picker-show');
        await _tap(t, 'trip-picker-status-finished');
        return;
      }
      await _tap(t, 'trip-picker-choose-${id('MV-48213')}');
      await t.enterText(
        find.byKey(const ValueKey('live-ticket-message')),
        'I found a bag',
      );
      await t.pumpAndSettle();
      if (step == 3) return;
      await _tap(t, 'live-ticket-send');
      if (step == 4) return;
      (ticket['messages']! as List).add({
        'from': 'support',
        'text': 'The rider picks it up today.',
      });
      ticket['status'] = 'resolved';
      ForegroundNotices.instance.received(const {'kind': 'support_reply'});
      await t.pumpAndSettle();
      expect(find.text(tr.supportRatingTitle), findsOneWidget);
    },
  );
}

/// The trip chat of test/design/chat_design_test.dart: own words, the
/// rider's, an automatic one, the chips.
LiveTripChat _chat() {
  Map<String, Object?> message(
    String id,
    String from,
    String text,
    String clock, {
    String? auto,
  }) => {
    'messageId': id,
    'tripId': 't1',
    'from': from,
    'text': text,
    'at': DateTime.parse('2026-12-24T$clock:00').toUtc().toIso8601String(),
    'auto': ?auto,
  };
  final items = [
    message(
      'a1',
      'driver',
      "I've arrived at the pickup point.",
      '11:30',
      auto: 'arrived',
    ),
    message('s1', 'support', 'Hi, this is Movera.', '11:31'),
    message('d1', 'driver', "I'm on my way.", '11:32'),
    message('r1', 'rider', 'Hi! I am by the blue door.', '11:33'),
  ];
  const chips = ["I'm here, outside", 'On my way', '2 minutes'];
  return LiveTripChat(
    api: _api((request) async {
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
        return _json({'items': items, 'nextCursor': null});
      }
      return _json({'code': 'forbidden', 'message': 'No.'}, 403);
    }),
  );
}

/// A call, as test/calls/call_screen_rider_look_test.dart.
class _Call {
  _Call.out() : engine = FakeEngine() {
    session = TripCallSession.outgoing(
      api: api,
      engine: engine,
      tripId: 't1',
      side: 'driver',
    );
  }
  _Call.incoming() : engine = FakeEngine() {
    session = TripCallSession.incoming(
      api: api,
      engine: engine,
      call: const IncomingCall(callId: 'cll_1', tripId: 't1', from: 'rider'),
      side: 'driver',
      ice: const [],
    );
  }

  final FakeEngine engine;
  final api = FakeApi();
  late final TripCallSession session;

  _Screen screen({Future<void> Function(WidgetTester t)? settle}) => _Screen(
    TripCallScreen(session: session, name: 'Anna'),
    settle: settle,
  );

  Future<void> connect(WidgetTester t) async {
    await t.runAsync(session.start);
    session.receive('call_answered', {'callId': 'cll_1'});
    await t.pump(const Duration(milliseconds: 50));
    engine.onMedia?.call(CallMediaState.connected);
    await t.pump(const Duration(milliseconds: 50));
  }
}
