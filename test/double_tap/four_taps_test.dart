// Job 34 (owner, 2026-12-22): four quick taps on Payment opened four pages
// in the rider app. In the driver app: every tap that waits for a server
// answer before a page or sheet opens, tapped four times while the answer
// is on its way (each tap 50 ms after the one before, the answer after
// 1 s). Four taps must open ONE page or sheet.
//
// No real name, phone number or address: only example data.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _answer = Duration(seconds: 1);

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The support server: tickets and topics answer after [_answer].
http.Client _server(List<String> asked) => MockClient((request) async {
  asked.add(request.url.path);
  await Future<void>.delayed(_answer);
  final body = request.url.path.endsWith('/support/topics')
      ? {'country': 'SE', 'topics': supportTopics}
      : {'items': <Object>[], 'nextCursor': null};
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json'},
  );
});

ApiClient _api(http.Client client) => ApiClient(
  client: client,
  baseUri: Uri.parse('https://api.test.movera.se'),
  tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
);

/// Four taps, 50 ms apart, then the answers and the sheet's animation.
Future<void> _fourTaps(WidgetTester t, Finder button) async {
  for (var i = 0; i < 4; i++) {
    await t.tap(button, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 50));
  }
  for (var i = 0; i < 40; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The write pages open (its first choice, one per page; the pages
/// below the top one stay in the tree).
int _sheets(WidgetTester t) => find
    .byKey(const ValueKey('live-ticket-choice-other'), skipOffstage: false)
    .evaluate()
    .length;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    final live = LiveDriverServices.instance;
    LiveDriverServices.instance = null;
    await live?.dispose();
  });

  testWidgets('Support › "Write to Movera": 4 quick taps open ONE write '
      'sheet (the topics are read first)', (t) async {
    await t.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final asked = <String>[];
    final tickets = ServerSupportTickets(api: _api(_server(asked)));
    await t.pumpWidget(MaterialApp(home: LiveSupportInbox(tickets: tickets)));
    await t.pump(const Duration(seconds: 2));

    await _fourTaps(t, find.byKey(const ValueKey('live-ticket-new')));

    expect(_sheets(t), 1);
    expect(asked.where((p) => p.endsWith('/support/topics')), hasLength(1));

    // Closed, the next tap opens it again: the guard is free.
    Navigator.of(
      t.element(find.byKey(const ValueKey('live-ticket-choice-other'))),
    ).pop();
    await t.pumpAndSettle();
    expect(_sheets(t), 0);
    await _fourTaps(t, find.byKey(const ValueKey('live-ticket-new')));
    expect(_sheets(t), 1);
  });

  testWidgets('Trip details › "Get help with the trip": 4 quick taps open '
      'ONE write sheet (the topics are read first)', (t) async {
    await t.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final asked = <String>[];
    final client = _server(asked);
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final origin = Uri.parse('https://api.test.movera.se');
    LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    // Both help buttons of Trip details call openTripHelp (trip_details_
    // page.dart _help).
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('help'),
                onPressed: () =>
                    openTripHelp(context, const SupportTrip(tripId: 'trp_1')),
                child: const Text('Help'),
              ),
            ),
          ),
        ),
      ),
    );

    await _fourTaps(t, find.byKey(const ValueKey('help')));

    expect(_sheets(t), 1);
    expect(asked.where((p) => p.endsWith('/support/topics')), hasLength(1));

    Navigator.of(
      t.element(find.byKey(const ValueKey('live-ticket-choice-other'))),
    ).pop();
    await t.pumpAndSettle();
    await _fourTaps(t, find.byKey(const ValueKey('help')));
    expect(_sheets(t), 1);
  });

  // The money taps (the owner's case was Payment).
  Map<String, dynamic> owes({required bool stripe}) => {
    'enabled': true,
    'owedToMovera': {'amountMinor': 2384, 'currency': 'SEK'},
    'reference': 'drv_01EX-202612',
    'payLink': 'https://pay.example.test/MOVERA1',
    'minAmount': {'amountMinor': 0, 'currency': 'SEK'},
    'stripe': stripe,
  };

  testWidgets('My bank › "Add bank": 4 quick taps ask ONE Stripe link and '
      'open it once', (t) async {
    var links = 0, opened = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PayoutAccountCard(
              load: () async => const DriverPayoutAccount(
                status: PayoutAccountStatus.none,
                heldBalance: Money(minorUnits: 0, currency: 'SEK'),
              ),
              makeLink: () async {
                links++;
                await Future<void>.delayed(_answer);
                return PayoutOnboardingLink(
                  url: Uri.parse('https://connect.stripe.com/setup/e/x'),
                );
              },
              openLink: (_) async {
                opened++;
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    await _fourTaps(t, find.byKey(const ValueKey('payout-add-bank-button')));
    expect((links, opened), (1, 1));
  });

  testWidgets('Pay Movera › "Pay by card": 4 quick taps ask ONE payment '
      'and show ONE card sheet', (t) async {
    var intents = 0, sheets = 0;
    await t.pumpWidget(
      MaterialApp(
        home: PayMoveraScreen(
          load: () async => PayMovera.of(owes(stripe: true)),
          startCard: () async {
            intents++;
            await Future<void>.delayed(_answer);
            return StripeDriverPayment.of({
              'amount': {'amountMinor': 2384, 'currency': 'SEK'},
              'clientSecret': 'pi_1_secret',
              'publishableKey': 'pk_test_example',
            });
          },
          presentCard: (_) async {
            sheets++;
            return false;
          },
        ),
      ),
    );
    await t.pump();
    await t.pump();
    await _fourTaps(t, find.byKey(const ValueKey('pay-movera-card-button')));
    expect((intents, sheets), (1, 1));
  });

  testWidgets('Pay Movera › "Pay Movera" (the monthly link): 4 quick taps '
      'open the payment page ONCE', (t) async {
    var opened = 0;
    await t.pumpWidget(
      MaterialApp(
        home: PayMoveraScreen(
          load: () async => PayMovera.of(owes(stripe: false)),
          // The phone hands the link to the browser: an answer that takes
          // its time, the app still on screen meanwhile.
          openLink: (_) async {
            opened++;
            await Future<void>.delayed(_answer);
            return true;
          },
        ),
      ),
    );
    await t.pump();
    await t.pump();
    await _fourTaps(t, find.byKey(const ValueKey('pay-movera-button')));
    expect(opened, 1);
  });

  testWidgets('Support › a ticket row (no read before the page): 4 quick '
      'taps open ONE ticket page', (t) async {
    await t.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final pushes = _Pushes();
    final client = MockClient((request) async {
      await Future<void>.delayed(_answer);
      final ticket = {
        'ticketId': 'tkt_1',
        'subject': 'Example',
        'category': 'account',
        'status': 'open',
        'messages': <Object>[],
      };
      return http.Response(
        jsonEncode(
          request.url.path.endsWith('/tickets')
              ? {
                  'items': [ticket],
                  'nextCursor': null,
                }
              : ticket,
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [pushes],
        home: LiveSupportInbox(
          tickets: ServerSupportTickets(api: _api(client)),
        ),
      ),
    );
    await t.pump(const Duration(seconds: 2));
    pushes.count = 0;
    await _fourTaps(t, find.byKey(const ValueKey('live-ticket-tkt_1')));
    expect(pushes.count, 1);
  });
}

class _Pushes extends NavigatorObserver {
  int count = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}
