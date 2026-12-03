// Job C (2026-12-01, audits/driver-sliver-crash-2026-12-01.md): the four
// account forms with a KeepAboveKeyboard button must not hold their text
// fields in a LAZY list. A lazy list recycles off-screen fields (typed text
// lost) and leaves children without a layout, which crashed reveal().
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/contact_change_screen.dart';
import 'package:movera/presentation/driver/add vehicle/add_vehicle.dart';
import 'package:movera/presentation/driver/destination mode/destination_picker.dart';
import 'package:movera/presentation/driver/my bank/add new account/add_new_account.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/account/driver_details_screen.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

DriverAccountSession _session() {
  final api = ApiClient(
    client: MockClient((_) async => http.Response('{}', 503)),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
  return DriverAccountSession(repository: DriverAccountRepository(api))
    ..replace(
      const DriverAccount(
        driverId: 'drv_1',
        accountStatus: 'active',
        firstName: 'Eva',
        version: 1,
      ),
    );
}

/// True when [element] sits in a lazy sliver list (ListView, SliverList).
bool _inLazyList(Element element) {
  var lazy = false;
  element.visitAncestorElements((a) {
    if (a.renderObject is RenderSliverMultiBoxAdaptor) {
      lazy = true;
      return false;
    }
    return true;
  });
  return lazy;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final screens = <String, Widget Function()>{
    'start company': () => StartCompanyScreen(account: _session()),
    'add car': () => AddCarScreen(account: _session()),
    'join fleet': () => JoinFleetScreen(account: _session()),
    'driver details': () => DriverDetailsScreen(
      account: _session(),
      onDone: (_) {},
      clock: () => DateTime(2026, 12, 1),
    ),
    // Fable review 2026-12-02: the other driver forms with a text field.
    'add bank account': () => const AddNewAccount(),
    'contact change': () =>
        ContactChangeScreen(account: _session(), kind: ContactKind.email),
    'add vehicle': () => const AddVehicle(),
    'destination picker': () => const DriverDestinationPicker(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key}: text fields are not in a lazy list, '
        'typed text survives scrolling', (tester) async {
      // Small phone (iPhone SE) with the keyboard up.
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 216);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: entry.value()));
      await tester.pump();
      await tester.pump();

      final fields = find.byType(EditableText, skipOffstage: false);
      expect(fields, findsWidgets);
      for (final e in fields.evaluate()) {
        expect(_inLazyList(e), isFalse, reason: '${entry.key}: lazy list');
      }

      final first = fields.first;
      await tester.ensureVisible(first);
      await tester.showKeyboard(first);
      tester.testTextInput.enterText('Kept');
      await tester.pump();
      final scroll = find.byType(Scrollable).first;
      await tester.drag(scroll, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, 3000));
      await tester.pumpAndSettle();
      final kept = tester.widget<EditableText>(
        find.byType(EditableText, skipOffstage: false).first,
      );
      expect(kept.controller.text, contains('Kept'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'guard: live support ticket: the closed-ticket comment box is not in a '
    'lazy list',
    (tester) async {
      Map<String, Object> ticket() => {
        'ticketId': 'tkt_1',
        'openedBy': 'driver',
        'driverId': 'd1',
        'category': 'payment',
        'subject': 'Utbetalning',
        'status': 'closed',
        'priority': 'normal',
        'createdAt': '2026-10-27T08:00:00Z',
        'updatedAt': '2026-10-27T09:00:00Z',
        'lastMessageAt': '2026-10-27T09:00:00Z',
        'messages': [
          {
            'messageId': 'm1',
            'from': 'driver',
            'text': 'Var är veckan?',
            'at': '2026-10-27T08:00:00Z',
          },
        ],
      };
      final tickets = ServerSupportTickets(
        api: ApiClient(
          client: MockClient((request) async {
            final body = request.url.path.endsWith('/tkt_1')
                ? ticket()
                : {
                    'items': [ticket()],
                    'nextCursor': null,
                  };
            return http.Response(
              jsonEncode(body),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: LiveSupportInbox(tickets: tickets)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('live-ticket-tkt_1')));
      await tester.pumpAndSettle();
      // Regression guard (passes on the old code too): the message list is
      // lazy, but every text field (reply, closed-ticket comment) sits BELOW
      // it, outside the list. Checked with a closed ticket, which shows the
      // comment field.
      expect(find.byKey(const ValueKey('live-ticket-comment')), findsOneWidget);
      final fields = find.byType(EditableText, skipOffstage: false);
      for (final e in fields.evaluate()) {
        expect(_inLazyList(e), isFalse);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
