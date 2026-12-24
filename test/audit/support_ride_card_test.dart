// Owner 24 Dec (whelp1, SC-1, SC-2, lost item 12:38): the ride card in
// Support. Real server answers only (no demo): the ride's facts come from
// GET /driver/trips/{id}/details, the call Trip details already makes;
// without it the trip number alone. No rider name. The sent chat reads
// its trip by the ticket's tripId. A ride topic is never sent without a
// ride, from every door.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _trip = TripHistoryRecord(
  tripId: 'MV-48213',
  riderName: 'Rider Secret',
  whenLabel: 'x',
  pickup: 'Klockarvägen 37',
  dropoff: 'Centralvägen 4',
  fare: '199,00 kr',
  category: 'Movera',
);

/// The server the card reads (shared with the card's design test).
class SupportRideServer {
  bool detailsFail = false;
  final sent = <Map<String, dynamic>>[];
  final paths = <String>[];

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Map<String, Object?> get _details => {
    'tripId': 'MV-48213',
    'status': 'completed',
    'createdAt': '2026-12-24T07:50:00Z',
    'pickedUp': true,
    'pickedUpAt': '2026-12-24T08:18:00',
    'endedAt': '2026-12-24T08:34:00',
    'pickup': {'address': 'Klockarvägen'},
    'dropoff': {'address': 'Centralvägen'},
    'riderFirstName': 'Rider Secret',
    'paymentMethod': 'card',
    'summary': {
      'earnings': {'amountMinor': 19900, 'currency': 'SEK'},
      'fare': {'amountMinor': 24400, 'currency': 'SEK'},
    },
  };

  ServerSupportTickets get tickets => ServerSupportTickets(
    api: ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        paths.add('${request.method} $path');
        if (path.endsWith('/support/topics')) {
          return _json({'country': 'SE', 'topics': supportTopics});
        }
        if (path.endsWith('/details')) {
          return detailsFail
              ? _json({'code': 'unavailable', 'message': 'x'}, 503)
              : _json(_details);
        }
        if (request.method == 'POST') {
          sent.add(jsonDecode(request.body) as Map<String, dynamic>);
          return _json({
            'ticketId': 'tkt_1',
            'category': 'ride_dispute',
            'subject': 'x',
            'status': 'open',
          }, 201);
        }
        if (path.endsWith('/support/tickets/tkt_9')) {
          return _json({
            'ticketId': 'tkt_9',
            'category': 'ride_dispute',
            'subject': 'Wrong drop-off address',
            'status': 'open',
            'tripId': 'MV-48213',
            'messages': [
              {'from': 'driver', 'text': 'The price was wrong.'},
            ],
          });
        }
        return _json({'items': <Object>[], 'nextCursor': null});
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Finder _key(String name) => find.byKey(ValueKey<String>(name));

/// The picker as the driver uses it: it closes with the chosen trip.
Widget supportRidePicker() => Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: TextButton(
        key: const ValueKey<String>('fake-choose'),
        onPressed: () => Navigator.of(context).pop(_trip),
        child: const Text('choose'),
      ),
    ),
  ),
);

void main() {
  late SupportRideServer server;
  setUp(() {
    server = SupportRideServer();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> open(WidgetTester tester, {String? ticket}) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: LiveSupportInbox(
          tickets: server.tickets,
          tripPicker: supportRidePicker,
          openTicketId: ticket,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> chooseRide(WidgetTester tester, String topicRow) async {
    await tester.tap(_key(topicRow));
    await tester.pumpAndSettle();
    await tester.tap(_key('fake-choose'));
    await tester.pumpAndSettle();
  }

  void expectWholeCard() {
    final card = _key('support-ride-card');
    expect(card, findsOneWidget);
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.text(text));
    expect(inCard('Trip MV-48213'), findsOneWidget);
    // The trip total, never his earnings (SC-2).
    expect(inCard('244,00 kr'), findsOneWidget);
    expect(inCard('199,00 kr'), findsNothing);
    expect(inCard('24 Dec 2026'), findsOneWidget);
    // The server's places: house numbers stay hidden in past rides.
    expect(inCard('Klockarvägen'), findsOneWidget);
    expect(inCard('Centralvägen'), findsOneWidget);
    expect(inCard('Started 08:18'), findsOneWidget);
    expect(inCard('Finished 08:34'), findsOneWidget);
    expect(find.textContaining('Rider Secret'), findsNothing);
    expect(find.textContaining('37'), findsNothing);
  }

  testWidgets('Problem with a ride: the card above Subject and Message', (
    tester,
  ) async {
    await open(tester);
    await chooseRide(tester, 'support-topic-ride_dispute');
    expectWholeCard();
    expect(server.paths, contains('GET /api/v1/driver/trips/MV-48213/details'));
    final card = tester.getRect(_key('support-ride-card'));
    expect(
      card.bottom,
      lessThan(tester.getRect(_key('live-ticket-subject')).top),
    );
    await tester.enterText(_key('live-ticket-subject'), 'Wrong drop-off');
    await tester.enterText(_key('live-ticket-message'), 'The price was wrong.');
    await tester.tap(_key('live-ticket-send'));
    await tester.pumpAndSettle();
    expect(server.sent.single['tripId'], 'MV-48213');
  });

  testWidgets('offline details: the trip number alone, no guessed row', (
    tester,
  ) async {
    server.detailsFail = true;
    await open(tester);
    await chooseRide(tester, 'support-topic-ride_dispute');
    final card = _key('support-ride-card');
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Trip MV-48213')),
      findsOneWidget,
    );
    for (final text in ['244,00 kr', '199,00 kr', 'Klockarvägen 37']) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(find.textContaining('Started'), findsNothing);
    expect(find.textContaining('Finished'), findsNothing);
  });

  testWidgets('Lost or found item asks for the ride like a ride problem', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Lost or found item'), findsOneWidget);
    await chooseRide(tester, 'support-topic-lost_item');
    expectWholeCard();
    await tester.enterText(_key('live-ticket-subject'), 'A bag');
    await tester.enterText(_key('live-ticket-message'), 'Found a bag.');
    await tester.tap(_key('live-ticket-send'));
    await tester.pumpAndSettle();
    expect(server.sent.single['category'], 'lost_item');
    expect(server.sent.single['tripId'], 'MV-48213');
  });

  testWidgets('the big Write card: a ride topic is not sent without a ride', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(_key('live-ticket-new'));
    await tester.pumpAndSettle();
    // The first topic is "Problem with a ride": it asks for the ride.
    await tester.enterText(_key('live-ticket-subject'), 'Wrong drop-off');
    await tester.enterText(_key('live-ticket-message'), 'The price was wrong.');
    await tester.tap(_key('live-ticket-send'));
    await tester.pumpAndSettle();
    expect(server.sent, isEmpty);
    expect(find.text('Choose the ride first.'), findsOneWidget);
    await tester.tap(_key('support-choose-ride'));
    await tester.pumpAndSettle();
    await tester.tap(_key('fake-choose'));
    await tester.pumpAndSettle();
    expectWholeCard();
    await tester.tap(_key('live-ticket-send'));
    await tester.pumpAndSettle();
    expect(server.sent.single['tripId'], 'MV-48213');
  });

  testWidgets('the sent chat reads its trip by the ticket tripId', (
    tester,
  ) async {
    await open(tester, ticket: 'tkt_9');
    expectWholeCard();
    final card = tester.getRect(_key('support-ride-card'));
    final words = tester.getRect(find.text('The price was wrong.'));
    expect(card.bottom, lessThan(words.top));
  });
}
