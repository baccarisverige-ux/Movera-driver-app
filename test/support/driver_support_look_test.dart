// The driver's Support like the rider's (owner 2026-12-25, approved picture
// driver-support-2): the trip first, one writing page, the conversation at
// once, and no writing field after Movera closed it.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_chat_fixture.dart' show chooseTopic;
import 'trip_picker_fixtures.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// movera-server's tickets, as far as these pages use them.
class _Desk {
  final tickets = <String, Map<String, Object?>>{};
  final sent = <Map<String, dynamic>>[];
  final keys = <String?>[];
  int ticketReads = 0;

  /// The trip is another driver's on the server.
  bool refuseTrip = false;

  /// `GET /driver/trips/{id}/details`: the trip's total and the places as
  /// the server masks them; false: it cannot be read.
  bool detailsRead = true;
  int detailReads = 0;

  /// Topics refused with `topic_off`, and writes that fail without a trip.
  final topicsOff = <String>{};
  int failWithoutTrip = 0;

  /// The server is away (every read of a conversation fails).
  bool down = false;

  http.Response _details(String tripId) => _json({
    'tripId': tripId,
    'status': 'completed',
    'createdAt': '2026-12-24T19:50:00Z',
    'pickedUp': true,
    'pickup': {'address': 'Storgatan, Södertälje'},
    'dropoff': {'address': 'Centralstationen, Stockholm'},
    'riderFirstName': 'Ida',
    'paymentMethod': 'cash',
    'summary': {
      'earnings': {'amountMinor': 24400, 'currency': 'SEK'},
      'fare': {'amountMinor': 29900, 'currency': 'SEK'},
    },
  });

  /// The answer of the next write is held until completed.
  Completer<void>? hold;

  void answer(String id, String text, {String? status}) {
    (tickets[id]!['messages']! as List).add({'from': 'support', 'text': text});
    if (status != null) tickets[id]!['status'] = status;
  }

  Future<http.Response> call(http.Request request) async {
    final parts = request.url.pathSegments;
    if (parts.last == 'topics') {
      return _json({'country': 'SE', 'topics': supportTopics});
    }
    if (request.method == 'GET') {
      if (parts.last == 'tickets') {
        return _json({'items': tickets.values.toList(), 'nextCursor': null});
      }
      if (parts.last == 'details') {
        detailReads++;
        return detailsRead
            ? _details(parts[parts.length - 2])
            : _json({'code': 'unavailable', 'message': 'x'}, 503);
      }
      ticketReads++;
      if (down) return _json({'code': 'unavailable', 'message': 'x'}, 503);
      return _json(tickets[parts.last]!);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    keys.add(request.headers['Idempotency-Key']);
    sent.add(body);
    await hold?.future;
    if (parts.last != 'tickets') {
      final ticket = tickets[parts[parts.length - 2]]!;
      if (ticket['status'] == 'closed') {
        return _json({
          'code': 'conflict',
          'message': 'x',
          'requestId': 'r',
          'retryable': false,
          'reason': 'ticket_closed',
        }, 409);
      }
      (ticket['messages']! as List).add({
        'from': 'driver',
        'text': body['text'],
      });
      return _json(ticket, 201);
    }
    if (topicsOff.contains(body['category'])) {
      return _json({
        'code': 'invalid_request',
        'message': 'x',
        'requestId': 'r',
        'retryable': false,
        'reason': 'topic_off',
      }, 400);
    }
    if (body['tripId'] == null && failWithoutTrip > 0) {
      failWithoutTrip--;
      return _json({'code': 'unavailable', 'message': 'x'}, 503);
    }
    if (refuseTrip && body['tripId'] != null) {
      return _json({
        'code': 'not_found',
        'message': 'x',
        'requestId': 'r',
        'retryable': false,
        'reason': 'trip_not_found',
      }, 404);
    }
    final id = 'tkt_${tickets.length + 1}';
    return _json(
      tickets[id] = {
        'ticketId': id,
        'category': body['category'],
        'subject': body['subject'],
        'status': 'open',
        'tripId': body['tripId'],
        'messages': <Object>[
          {'from': 'driver', 'text': body['text']},
        ],
      },
      201,
    );
  }
}

Finder _key(String name) => find.byKey(ValueKey<String>(name));

void main() {
  late _Desk desk;
  late ServerSupportTickets tickets;
  setUp(() {
    desk = _Desk();
    SharedPreferences.setMockInitialValues({});
    tickets = ServerSupportTickets(
      api: ApiClient(
        client: MockClient((request) => desk(request)),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    );
    DriverAppTexts.language = 'en';
  });
  tearDown(() => DriverAppTexts.language = 'en');

  Future<void> openSupport(
    WidgetTester t, {
    Future<List<TripHistoryRecord>> Function()? trips,
    Size size = const Size(430, 1200),
  }) async {
    await t.binding.setSurfaceSize(size);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: LiveSupportInbox(
          tickets: tickets,
          clock: () => pickerNow,
          tripPicker: (topic) => TripPickerPage(
            clock: () => pickerNow,
            load: trips ?? () async => pickerTrips(),
            withoutTrip: topic == 'safety',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String key) async {
    await t.ensureVisible(_key(key));
    await t.pumpAndSettle();
    await t.tap(_key(key));
    await t.pumpAndSettle();
  }

  Future<void> write(WidgetTester t, String words) async {
    await t.enterText(_key('live-ticket-message'), words);
    await t.pump();
    await t.tap(_key('live-ticket-send'));
    await t.pumpAndSettle();
  }

  Iterable<String> bubbles(WidgetTester t) => t
      .widgetList<SupportBubble>(find.byType(SupportBubble))
      .map((b) => b.text)
      // Movera's questions before his first message.
      .where((text) => text != tr.supportWelcome && text != tr.supportTellUs);

  group('1. the trip first', () {
    for (final topic in supportTopics) {
      final asks = const {
        'ride_dispute',
        'lost_item',
        'payment',
        'safety',
      }.contains(topic);
      testWidgets('$topic ${asks ? 'opens Choose trip' : 'needs no trip'}', (
        t,
      ) async {
        await openSupport(t);
        await tap(t, 'support-topic-$topic');
        expect(
          find.byType(TripPickerPage),
          asks ? findsOneWidget : findsNothing,
        );
        expect(_key('live-ticket-send'), asks ? findsNothing : findsOneWidget);
      });
    }

    for (final (name, trips) in [
      ('no trips', () async => <TripHistoryRecord>[]),
      (
        'trips that cannot be read',
        () async => throw StateError('no trips today'),
      ),
    ]) {
      testWidgets('safety with $name: he writes at once, without a trip', (
        t,
      ) async {
        await openSupport(t, trips: trips);
        await tap(t, 'support-topic-safety');
        expect(find.byType(TripPickerPage), findsNothing);
        await write(t, 'Help');
        expect(desk.sent.single['category'], 'safety');
        expect(desk.sent.single['text'], 'Help');
        expect(desk.sent.single.containsKey('tripId'), isFalse);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('back from Choose trip writes nothing', (t) async {
      await openSupport(t);
      await tap(t, 'support-topic-payment');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(_key('live-ticket-send'), findsNothing);
      expect(_key('live-ticket-new'), findsOneWidget);
    });

    testWidgets('from the card he chooses the topic: a topic about a trip '
        'asks for it, and back from there still lets him write', (t) async {
      await openSupport(t);
      await tap(t, 'live-ticket-new');
      await chooseTopic(t, 'safety');
      expect(find.byType(TripPickerPage), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(_key('support-trip-card'), findsNothing);
      expect(_key('live-ticket-chosen'), findsOneWidget);
      await write(t, 'Someone follows me');
      expect(desk.sent.single['category'], 'safety');
      expect(desk.sent.single.containsKey('tripId'), isFalse);
    });

    testWidgets('from the card with a trip, and with a topic that needs '
        'none', (t) async {
      await openSupport(t);
      await tap(t, 'live-ticket-new');
      await chooseTopic(t, 'lost_item');
      await tap(t, 'trip-picker-choose-MV-48190');
      expect(_key('support-trip-card'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, 'live-ticket-new');
      await chooseTopic(t, 'account');
      expect(find.byType(TripPickerPage), findsNothing);
      expect(_key('support-trip-card'), findsNothing);
      await write(t, 'My account');
      expect(desk.sent.single.containsKey('tripId'), isFalse);
      expect(desk.sent.single['text'], 'My account');
    });

    testWidgets('Trip details: the trip is known, nobody asks for it; back '
        'from the conversation leads there', (t) async {
      final trip = SupportTrip.ofRecord(pickerTrips().first);
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => unawaited(
                openSupportTripHelp(context, tickets: tickets, trip: trip),
              ),
              child: const Text('help'),
            ),
          ),
        ),
      );
      await t.tap(find.text('help'));
      await t.pumpAndSettle();
      expect(find.byType(TripPickerPage), findsNothing);
      expect(find.textContaining('MV-48213'), findsOneWidget);
      await chooseTopic(t, 'payment');
      await write(t, 'Hello');
      expect(desk.sent.single['tripId'], 'MV-48213');
      expect(_key('live-ticket-reply'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('help'), findsOneWidget);
    });

    testWidgets('the server does not take the trip: sent without it, the '
        'details in the text, his words kept', (t) async {
      desk.refuseTrip = true;
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'I found a bag');
      expect(desk.sent, hasLength(2));
      expect(desk.sent.first['tripId'], 'MV-48213');
      expect(desk.sent.last.containsKey('tripId'), isFalse);
      expect(desk.sent.last['text'], desk.sent.first['text']);
      expect(desk.keys.toSet(), hasLength(2));
      expect(find.text(tr.supportSendFailed), findsNothing);
      // The card still knows the trip.
      expect(find.textContaining('MV-48213'), findsOneWidget);
      expect(bubbles(t), ['I found a bag']);
    });
  });

  // SC-5: the trips come from the server; the rest of the picker's rules
  // about it are in support_trips_test.dart.
  testWidgets('the line under the list: Safety only, also with trips', (
    t,
  ) async {
    await openSupport(t);
    await tap(t, 'support-topic-lost_item');
    expect(_key('trip-picker-without-trip'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, 'support-topic-safety');
    expect(find.byType(TripPickerPage), findsOneWidget);
    expect(
      t.widget<MoveraTextButton>(_key('trip-picker-without-trip')).label,
      'Write without a trip',
    );
    expect(_key('trip-picker-without-trip').hitTestable(), findsOneWidget);
    await tap(t, 'trip-picker-without-trip');
    expect(_key('support-trip-card'), findsNothing);
    await write(t, 'Someone follows me');
    expect(desk.sent.single['category'], 'safety');
    expect(desk.sent.single.containsKey('tripId'), isFalse);
  });

  group('the server says no', () {
    testWidgets('topic_off after choosing a trip: his text and the trip stay, '
        'also with a topic that needs no trip', (t) async {
      desk.topicsOff.add('lost_item');
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'I found a bag');
      expect(find.text(tr.supportTopicClosed), findsOneWidget);
      expect(find.text('I found a bag'), findsOneWidget);
      expect(_key('support-trip-card'), findsOneWidget);
      await chooseTopic(t, 'other');
      expect(find.byType(TripPickerPage), findsNothing);
      expect(_key('support-trip-card'), findsOneWidget);
      await t.tap(_key('live-ticket-send'));
      await t.pumpAndSettle();
      expect(desk.sent.last['category'], 'other');
      expect(desk.sent.last['tripId'], 'MV-48213');
      expect(desk.sent.last['text'], startsWith('I found a bag\n\nMV-48213'));
      expect(_key('live-ticket-reply'), findsOneWidget);
    });

    testWidgets('topic_off, the trip chosen on the writing page itself: it '
        'stays too', (t) async {
      desk.topicsOff.add('lost_item');
      await openSupport(t);
      await tap(t, 'live-ticket-new');
      await chooseTopic(t, 'lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'I found a bag');
      expect(find.text(tr.supportTopicClosed), findsOneWidget);
      expect(_key('support-trip-card'), findsOneWidget);
      await chooseTopic(t, 'other');
      expect(_key('support-trip-card'), findsOneWidget);
      await t.tap(_key('live-ticket-send'));
      await t.pumpAndSettle();
      expect(desk.sent.last['category'], 'other');
      expect(desk.sent.last['tripId'], 'MV-48213');
    });

    testWidgets('a trip that is not his any more and a lost connection: own '
        'words, and the next try goes without the trip', (t) async {
      desk
        ..refuseTrip = true
        ..failWithoutTrip = 1;
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'I found a bag');
      expect(desk.sent, hasLength(2));
      expect(find.text(tr.supportTripNotYours), findsOneWidget);
      expect(find.text(tr.supportSendFailed), findsNothing);
      await t.tap(_key('live-ticket-send'));
      await t.pumpAndSettle();
      expect(desk.sent, hasLength(3));
      expect(desk.sent.last.containsKey('tripId'), isFalse);
      expect(desk.sent.last['text'], contains('MV-48213'));
      // The same message as the try before: never two conversations.
      expect(desk.keys[2], desk.keys[1]);
      expect(_key('live-ticket-reply'), findsOneWidget);
    });

    testWidgets('the details cannot be read: no amount, no guess; he writes', (
      t,
    ) async {
      desk.detailsRead = false;
      await openSupport(t);
      await tap(t, 'support-topic-payment');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'Wrong pay');
      final text = desk.sent.single['text'] as String;
      expect(text, contains('From: Storgatan, Södertälje'));
      expect(text, isNot(contains('kr')));
      expect(text, isNot(contains('12,')), reason: 'no house number');
      expect(_key('support-trip-card'), findsOneWidget);
    });
  });

  testWidgets('an older conversation without the details: the card from the '
      'server (SC-2)', (t) async {
    desk.tickets['tkt_7'] = {
      'ticketId': 'tkt_7',
      'category': 'ride_dispute',
      'subject': 'Wrong drop-off address',
      'status': 'open',
      'tripId': 'trp_01JFX2257077000',
      'messages': <Object>[
        {'from': 'driver', 'text': 'The price was wrong.'},
      ],
    };
    await openSupport(t);
    await tap(t, 'live-ticket-tkt_7');
    expect(find.text('Centralstationen, Stockholm'), findsOneWidget);
    expect(
      find.text('299,00 kr • ${paymentMethodText('cash')}'),
      findsOneWidget,
    );
    expect(find.textContaining('…257077000'), findsOneWidget);
    expect(find.textContaining('trp_'), findsNothing);
    expect(find.textContaining('Ida'), findsNothing);
    expect(
      t.getRect(_key('support-trip-card')).bottom,
      lessThan(t.getRect(find.text('The price was wrong.')).top),
    );
  });

  group('3, 4. writing and sending', () {
    testWidgets('the app writes the subject, the details go under his words, '
        'the trip with the ticket', (t) async {
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      expect(find.byType(TextField), findsOneWidget);
      await write(t, '  I found a bag ');
      final body = desk.sent.single;
      expect(body['tripId'], 'MV-48213');
      expect(body['category'], 'lost_item');
      expect(
        body['subject'],
        '${supportCategoryLabel('lost_item')} • 24 Dec 21:14',
      );
      expect(
        body['text'],
        'I found a bag\n\n'
        'MV-48213 • 2026-12-24 21:14\n'
        'From: Storgatan, Södertälje\n'
        'To: Centralstationen, Stockholm\n'
        '299,00 kr • ${paymentMethodText('cash')}',
      );
      // Never the rider.
      expect(jsonEncode(body), isNot(contains('Ida')));
      // The trip's total, never his earnings.
      expect(jsonEncode(body), isNot(contains('244')));
    });

    testWidgets('the conversation is open at once, without a new read; back '
        'leads to Support with the conversation in the list', (t) async {
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'I found a bag');
      expect(_key('live-ticket-reply'), findsOneWidget);
      expect(_key('live-ticket-send'), findsNothing);
      expect(desk.ticketReads, 0);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(_key('live-ticket-message'), findsNothing);
      expect(find.byType(TripPickerPage), findsNothing);
      expect(_key('live-ticket-new'), findsOneWidget);
      expect(_key('live-ticket-tkt_1'), findsOneWidget);
    });

    testWidgets('four quick taps on send: one message', (t) async {
      await openSupport(t);
      await tap(t, 'support-topic-help');
      desk.hold = Completer<void>();
      await t.enterText(_key('live-ticket-message'), 'Hello');
      await t.pump();
      for (var i = 0; i < 4; i++) {
        await t.tap(_key('live-ticket-send'), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 40));
      }
      desk.hold!.complete();
      await t.pumpAndSettle();
      expect(desk.sent, hasLength(1));
    });

    testWidgets('he goes back while it is being sent: no page jumps up, the '
        'conversation is in the list', (t) async {
      await openSupport(t);
      await tap(t, 'support-topic-help');
      desk.hold = Completer<void>();
      await t.enterText(_key('live-ticket-message'), 'Hello');
      await t.tap(_key('live-ticket-send'));
      await t.pump();
      await t.pageBack();
      await t.pumpAndSettle();
      desk.hold!.complete();
      await t.pumpAndSettle();
      expect(_key('live-ticket-reply'), findsNothing);
      expect(_key('live-ticket-new'), findsOneWidget);
      expect(_key('live-ticket-tkt_1'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the field leaves room for the details (5000 letters)', (
      t,
    ) async {
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'a' * 6000);
      expect((desk.sent.single['text'] as String).length, 5000);
      expect(
        desk.sent.single['text'],
        endsWith('299,00 kr • ${paymentMethodText('cash')}'),
      );
    });
  });

  group('5. the conversation', () {
    testWidgets('the card on top, the details not again in the bubble; his '
        'bubble black, Movera grey with the sender', (t) async {
      await openSupport(t);
      await tap(t, 'support-topic-lost_item');
      await tap(t, 'trip-picker-choose-MV-48213');
      await write(t, 'I found a bag');
      desk.answer('tkt_1', 'The rider comes today.');
      ForegroundNotices.instance.received(const {'kind': 'support_reply'});
      await t.pumpAndSettle();
      expect(bubbles(t), ['I found a bag', 'The rider comes today.']);
      expect(find.text('Centralstationen, Stockholm'), findsOneWidget);
      expect(find.text('Storgatan, Södertälje'), findsOneWidget);
      expect(find.text('${tr.today} • 21:14 • MV-48213'), findsOneWidget);
      expect(find.text(tr.supportMovera), findsOneWidget);
      Color? fill(String text) =>
          (t
                      .widget<DecoratedBox>(
                        find
                            .ancestor(
                              of: find.text(text),
                              matching: find.byType(DecoratedBox),
                            )
                            .first,
                      )
                      .decoration
                  as BoxDecoration)
              .color;
      expect(fill('I found a bag'), SupportLook.mine);
      expect(fill('The rider comes today.'), SupportLook.grey);
    });

    test('read back in every language, whatever the app speaks now', () {
      final trip = SupportTrip.ofRecord(pickerTrips().first);
      for (final written in ['sv', 'fr', 'en']) {
        DriverAppTexts.language = written;
        final text = trip.under('Line 1\n\nLine 2');
        for (final now in ['sv', 'fr', 'en']) {
          DriverAppTexts.language = now;
          final read = readSupportMessage(text);
          expect(read.words, 'Line 1\n\nLine 2', reason: '$written $now');
          expect(read.trip!.tripId, 'MV-48213');
          expect(read.trip!.at, DateTime(2026, 12, 24, 21, 14));
          expect(read.trip!.pickup, 'Storgatan, Södertälje');
          expect(read.trip!.dropoff, 'Centralstationen, Stockholm');
          expect(read.trip!.money, trip.money);
        }
      }
    });

    test('in doubt the message stays whole', () {
      final text = SupportTrip(
        tripId: 'MV-48213',
        at: DateTime(2026, 12, 24, 21, 14),
        pickup: 'Storgatan, Södertälje',
        dropoff: 'Centralstationen, Stockholm',
        money: '299,00 kr',
      ).under('Hello');
      expect(readSupportMessage(text).words, 'Hello');
      for (final other in [
        'Hello',
        'Hello\n\nSecond part',
        '$text\nand one more line',
        '$text\n\nPS',
        text.replaceFirst('2026-12-24', '2026-13-44'),
        text.replaceFirst('From: ', 'Via: '),
        text.replaceFirst('MV-48213 • ', ''),
        text.substring('Hello\n\n'.length),
        '',
      ]) {
        final read = readSupportMessage(other);
        expect(read.words, other);
        expect(read.trip, isNull, reason: other);
      }
    });

    testWidgets('a long conversation opens at the newest message, a short '
        'one stands at the bottom', (t) async {
      desk.tickets['tkt_8'] = {
        'ticketId': 'tkt_8',
        'category': 'help',
        'subject': 'Hello',
        'status': 'open',
        'messages': <Object>[
          for (var i = 0; i < 40; i++) {'from': 'driver', 'text': 'No $i'},
        ],
      };
      desk.tickets['tkt_9'] = {
        ...desk.tickets['tkt_8']!,
        'ticketId': 'tkt_9',
        'messages': <Object>[
          {'from': 'driver', 'text': 'Only one'},
        ],
      };
      await openSupport(t, size: const Size(430, 800));
      await tap(t, 'live-ticket-tkt_8');
      expect(find.text('No 39').hitTestable(), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, 'live-ticket-tkt_9');
      expect(
        t.getRect(_key('live-ticket-reply')).top -
            t.getRect(find.text('Only one')).bottom,
        lessThan(60),
      );
    });

    testWidgets('a conversation Movera started keeps its rules: its subject '
        'on the card, no trip', (t) async {
      desk.tickets['tkt_9'] = {
        'ticketId': 'tkt_9',
        'category': 'account',
        'subject': 'Your documents',
        'origin': 'movera',
        'status': 'open',
        'messages': <Object>[
          {'from': 'support', 'text': 'Please send a new photo.'},
        ],
      };
      await openSupport(t);
      await tap(t, 'live-ticket-tkt_9');
      expect(
        find.descendant(
          of: _key('support-trip-card'),
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );
      expect(find.text('Your documents'), findsOneWidget);
      expect(find.text(tr.supportMovera), findsOneWidget);
      expect(find.byType(MoveraSenderLine), findsOneWidget);
      expect(_key('live-ticket-reply'), findsOneWidget);
    });
  });

  group('6. closed by Movera', () {
    Future<void> openConversation(WidgetTester t) async {
      await openSupport(t);
      await tap(t, 'support-topic-help');
      await write(t, 'Hello');
      expect(_key('live-ticket-reply'), findsOneWidget);
    }

    for (final status in ['closed', 'resolved']) {
      testWidgets('$status while he looks, without a push: the field goes, '
          'the note and the stars come', (t) async {
        await openConversation(t);
        desk.tickets['tkt_1']!['status'] = status;
        await t.pump(const Duration(seconds: 21));
        await t.pumpAndSettle();
        expect(_key('live-ticket-reply'), findsNothing);
        expect(_key('live-ticket-reply-send'), findsNothing);
        expect(_key('live-ticket-closed'), findsOneWidget);
        expect(
          find.text(tr.supportTicketClosedWhere(tr.supportWriteToMovera)),
          findsOneWidget,
        );
        expect(find.text(tr.supportRatingTitle), findsOneWidget);
        // Still asked for: support can open it again.
        final reads = desk.ticketReads;
        await t.pump(const Duration(seconds: 21));
        expect(desk.ticketReads, reads + 1);
      });
    }

    testWidgets('the quiet read keeps what he is writing', (t) async {
      await openConversation(t);
      await t.enterText(_key('live-ticket-reply'), 'Half a sen');
      desk.answer('tkt_1', 'We are looking.');
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      expect(find.text('We are looking.'), findsOneWidget);
      expect(find.text('Half a sen'), findsOneWidget);
    });

    testWidgets('the server refuses while he writes: no field, the card says '
        'closed', (t) async {
      await openConversation(t);
      desk.tickets['tkt_1']!['status'] = 'closed';
      await t.enterText(_key('live-ticket-reply'), 'One more thing');
      await t.pump();
      await t.tap(_key('live-ticket-reply-send'));
      await t.pumpAndSettle();
      expect(_key('live-ticket-reply'), findsNothing);
      expect(_key('live-ticket-closed'), findsOneWidget);
      expect(find.text(liveTicketStatus('closed')), findsOneWidget);
      expect(find.text(tr.supportReplyFailed), findsNothing);
    });

    testWidgets('no answer: it asks slower and slower, at most every 5 '
        'minutes; an answer brings 20 s back', (t) async {
      await openConversation(t);
      desk.down = true;
      var reads = desk.ticketReads;
      Future<int> during(Duration time) async {
        await t.pump(time);
        await t.pump();
        final now = desk.ticketReads - reads;
        reads = desk.ticketReads;
        return now;
      }

      expect(await during(const Duration(seconds: 21)), 1);
      expect(await during(const Duration(seconds: 21)), 0);
      expect(await during(const Duration(seconds: 21)), 1);
      for (var i = 0; i < 6; i++) {
        await during(const Duration(minutes: 5));
      }
      expect(await during(const Duration(minutes: 5, seconds: 5)), 1);
      expect(_key('live-ticket-reply'), findsOneWidget, reason: 'it stays');
      desk.down = false;
      await during(const Duration(minutes: 5, seconds: 5));
      expect(await during(const Duration(seconds: 21)), 1);
      expect(await during(const Duration(seconds: 21)), 1);
    });

    testWidgets('left, the conversation is not read any more', (t) async {
      await openConversation(t);
      await t.pageBack();
      await t.pumpAndSettle();
      final reads = desk.ticketReads;
      await t.pump(const Duration(minutes: 2));
      expect(desk.ticketReads, reads);
    });
  });

  group('small phone, large text, sv/fr/en', () {
    for (final lang in ['sv', 'fr', 'en']) {
      testWidgets('$lang 320 x 568 at 200 %: every step', (t) async {
        DriverAppTexts.language = lang;
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await openSupport(t, size: const Size(320, 568));
        await tap(t, 'support-topic-ride_dispute');
        expect(t.takeException(), isNull);
        for (final chip in [
          'trip-picker-pick-date',
          'trip-picker-status-all',
          'trip-picker-status-finished',
          'trip-picker-status-cancelled',
        ]) {
          expect(t.getSize(_key(chip)).height, greaterThanOrEqualTo(44));
          expect(t.getRect(_key(chip)).right, lessThanOrEqualTo(320));
        }
        await tap(t, 'trip-picker-choose-MV-48213');
        expect(t.takeException(), isNull);
        // With the keyboard up the field and the button stay in view.
        t.view.viewInsets = const FakeViewPadding(bottom: 250 * 3);
        addTearDown(t.view.resetViewInsets);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(t.getRect(_key('live-ticket-send')).bottom, lessThan(320));
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        await write(t, 'En fråga');
        expect(t.takeException(), isNull);
        expect(_key('live-ticket-reply'), findsOneWidget);
        desk.answer('tkt_1', 'Klart.', status: 'resolved');
        ForegroundNotices.instance.received(const {'kind': 'support_reply'});
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_key('live-ticket-closed'), findsOneWidget);
      });
    }
  });

  testWidgets('screen reader: the button has a name, a chip says it is '
      'chosen, the cross has a name', (t) async {
    final handle = t.ensureSemantics();
    await openSupport(t);
    await tap(t, 'support-topic-lost_item');
    expect(
      t.getSemantics(find.text(tr.tripPickerFinished)),
      isSemantics(isButton: true, isSelected: false),
    );
    await tap(t, 'trip-picker-status-finished');
    expect(
      t.getSemantics(find.text(tr.tripPickerFinished)),
      isSemantics(isButton: true, isSelected: true),
    );
    await tap(t, 'trip-picker-pick-date');
    await tap(t, 'trip-picker-day-2026-12-23');
    await tap(t, 'trip-picker-show');
    expect(find.bySemanticsLabel(tr.clear), findsOneWidget);
    await tap(t, 'trip-picker-choose-MV-47941');
    expect(find.byTooltip(tr.supportReplySend), findsOneWidget);
    handle.dispose();
  });

  test('how a cancelled trip stands in the details', () {
    final trip = SupportTrip.ofRecord(
      pickerTrips().firstWhere((r) => r.status != TripStatus.completed),
    );
    expect(trip.money, tr.swTripStatusCancelledByRider);
  });
}
