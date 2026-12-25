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
import 'package:movera/core/support/support_trips.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      ticketReads++;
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
          tripPicker: () => TripPickerPage(
            clock: () => pickerNow,
            load: trips ?? () async => pickerTrips(),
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
      .map((b) => b.text);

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
      Future<void> choose(String topic) async {
        await tap(t, 'live-ticket-category');
        await t.tap(find.text(supportCategoryLabel(topic)).last);
        await t.pumpAndSettle();
      }

      await choose('safety');
      expect(find.byType(TripPickerPage), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(_key('support-trip-card'), findsNothing);
      await choose('lost_item');
      await tap(t, 'trip-picker-choose-MV-48190');
      expect(_key('support-trip-card'), findsOneWidget);
      // Another topic about a trip keeps the trip; one without has no card.
      await choose('payment');
      expect(find.byType(TripPickerPage), findsNothing);
      expect(_key('support-trip-card'), findsOneWidget);
      await choose('account');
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

  group('the trips of the picker', () {
    test('the phone and the server together, the server wins', () async {
      final trips = await supportTrips(
        phone: () async => [
          pickerTrip('a', DateTime(2026, 12, 1), 'Phone'),
          pickerTrip('b', DateTime(2026, 12, 2), 'Phone'),
        ],
        server: () async => [pickerTrip('b', DateTime(2026, 12, 2), 'Server')],
      );
      expect(
        [for (final t in trips) '${t.tripId} ${t.dropoff}'],
        ['b Server', 'a Phone'],
      );
    });

    test('one that fails or never answers does not hide the other', () async {
      final trips = await supportTrips(
        phone: () async => [pickerTrip('a', DateTime(2026, 12, 1), 'Phone')],
        server: () => Completer<List<TripHistoryRecord>>().future,
        wait: const Duration(milliseconds: 20),
      );
      expect(trips.single.tripId, 'a');
      expect(
        await supportTrips(
          phone: () async => throw StateError('x'),
          server: () async => throw StateError('x'),
        ),
        isEmpty,
      );
    });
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
        'From: Storgatan 12, Södertälje\n'
        'To: Centralstationen, Stockholm\n'
        '244 kr',
      );
      // Never the rider.
      expect(jsonEncode(body), isNot(contains('Ida')));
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
      expect(desk.sent.single['text'], endsWith('244 kr'));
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
      expect(find.text('Storgatan 12, Södertälje'), findsOneWidget);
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
      expect(fill('I found a bag'), MoveraPageColors.ink);
      expect(fill('The rider comes today.'), SupportBubble.grey);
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
          expect(read.trip!.pickup, 'Storgatan 12, Södertälje');
          expect(read.trip!.dropoff, 'Centralstationen, Stockholm');
          expect(read.trip!.money, trip.money);
        }
      }
    });

    test('in doubt the message stays whole', () {
      final text = SupportTrip.ofRecord(pickerTrips().first).under('Hello');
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
        'one stands at the top', (t) async {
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
      expect(t.getRect(find.text('Only one')).top, lessThan(300));
    });

    testWidgets('a conversation Movera started keeps its rules: its subject '
        'as the title, no card', (t) async {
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
      expect(find.text('Your documents'), findsOneWidget);
      expect(_key('support-trip-card'), findsNothing);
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
        // Finished: it is not asked for again.
        final reads = desk.ticketReads;
        await t.pump(const Duration(seconds: 45));
        expect(desk.ticketReads, reads);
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
    expect(trip.money, '0 kr • ${tr.swTripStatusCancelledByRider}');
  });
}
