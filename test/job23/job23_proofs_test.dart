import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/airport/airport_pickup_label.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';

/// JOB 23, PROOF ONLY (red on purpose, never merged). Owner 2026-12-14: for
/// dirt or damage the driver sends a photo and a receipt, support approves.
/// The only door today is "Get help with the trip" on Trip details, which
/// opens this support sheet. GUARD tests are green on purpose.
Future<void> _openSheet(WidgetTester tester) async {
  final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
  final tickets = ServerSupportTickets(
    api: ApiClient(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({'country': 'SE', 'topics': supportTopics}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: tokens,
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              showSupportWriteSheet(context, tickets: tickets, tripId: 'trp_1'),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('GUARD: the trip help sheet opens with topic, text and send', (
    tester,
  ) async {
    await _openSheet(tester);
    expect(find.byKey(const ValueKey('live-ticket-category')), findsOneWidget);
    expect(find.byKey(const ValueKey('live-ticket-message')), findsOneWidget);
    expect(find.byKey(const ValueKey('live-ticket-send')), findsOneWidget);
  });

  testWidgets('D1: the driver can add a photo to the trip help', (
    tester,
  ) async {
    await _openSheet(tester);
    final photo = find.byWidgetPredicate(
      (w) =>
          (w is Text &&
              RegExp(
                'photo|picture|image|receipt',
                caseSensitive: false,
              ).hasMatch(w.data ?? '')) ||
          (w is Icon &&
              const [
                Icons.photo_camera,
                Icons.photo_camera_outlined,
                Icons.camera_alt,
                Icons.camera_alt_outlined,
                Icons.add_a_photo,
                Icons.add_a_photo_outlined,
                Icons.attach_file,
                Icons.image,
                Icons.image_outlined,
              ].contains(w.icon)),
    );
    expect(photo, findsWidgets);
  });

  testWidgets('D2: the driver can choose cleaning or damage as the topic', (
    tester,
  ) async {
    await _openSheet(tester);
    await tester.tap(find.byKey(const ValueKey('live-ticket-category')));
    await tester.pumpAndSettle();
    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .toList();
    // Guard: the menu is open, with the seven topics.
    expect(shown, contains(supportCategoryLabel('lost_item')));
    expect(
      shown.where(
        (t) => RegExp('clean|damage', caseSensitive: false).hasMatch(t),
      ),
      isNotEmpty,
      reason: 'topics shown: $shown',
    );
  });

  group('airport (not a bug)', () {
    const label = 'CDG · Terminal 2F';
    const place = {
      'lat': 49.008,
      'lng': 2.5665,
      'address': 'Roissy-en-France',
      'airportLabel': label,
    };

    test('GUARD: the trip screen shows the terminal of a drop-off too', () {
      expect(TripPlace.tryParse(place)!.address, '$label · Roissy-en-France');
    });

    test('GUARD: the address the rider app sends is not doubled', () {
      const sent = '$label, Charles de Gaulle';
      expect(withAirportLabel(sent, {...place, 'address': sent}), sent);
    });
  });
}
