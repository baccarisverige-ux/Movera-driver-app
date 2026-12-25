import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/trip_picker_fixtures.dart';
import 'design_pages_harness.dart';

/// The driver's Support like the rider's (approved picture
/// driver-support-2): its four steps, and the calendar; the pictures when
/// DESIGN_SHOTS is set. Example trips only.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  Finder key(String name) => find.byKey(ValueKey<String>(name));

  for (final (lang, words, answer) in [
    ('sv', 'Jag hittade en väska', 'Resenären hämtar den i dag.'),
    ('fr', "J'ai trouvé un sac", 'Le passager vient le chercher.'),
    ('en', 'I found a bag', 'The rider picks it up today.'),
  ]) {
    for (final (name, size, scale) in [
      ('393', const Size(393, 852), 1.0),
      ('320-200', const Size(320, 568), 2.0),
    ]) {
      testWidgets('$lang $name: trip, writing, conversation, closed', (
        t,
      ) async {
        DriverAppTexts.language = lang;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        // As long as the real ones: the app shows the end.
        String id(String short) => short.replaceFirst('MV-', 'trp_01JFX2570');
        final ticket = <String, Object?>{};
        http.Response json(Object body) => http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {'content-type': 'application/json'},
        );
        final client = MockClient((request) async {
          if (request.url.path.endsWith('/topics')) {
            return json({'country': 'SE', 'topics': supportTopics});
          }
          if (request.url.path.endsWith('/details')) {
            return json({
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
            return json(ticket);
          }
          return request.url.path.endsWith('/tickets')
              ? json({'items': <Object>[], 'nextCursor': null})
              : json(ticket);
        });
        final shot = await pumpDesignPage(
          t,
          LiveSupportInbox(
            tickets: ServerSupportTickets(
              api: ApiClient(
                client: client,
                baseUri: Uri.parse('https://api.test.movera.se'),
                tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
              ),
            ),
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
        );
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        Future<void> tap(String name) async {
          await t.ensureVisible(key(name));
          await t.pumpAndSettle();
          await t.tap(key(name));
          await t.pumpAndSettle();
        }

        Future<void> picture(String step) async {
          await t.runAsync(() async {
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          await designShot(t, shot, 'support-look-$lang-$name-$step');
        }

        await tap('support-topic-safety');
        await picture('0-safety');
        await t.tap(find.byTooltip(tr.back));
        await t.pumpAndSettle();
        await tap('support-topic-lost_item');
        await picture('1-trip');
        await tap('trip-picker-pick-date');
        await tap('trip-picker-previous-week');
        await picture('1b-calendar');
        await tap('trip-picker-show');
        await tap('trip-picker-status-finished');
        await picture('1c-days');
        await tap('trip-picker-clear-date');
        await tap('trip-picker-choose-${id('MV-48213')}');
        await t.enterText(key('live-ticket-message'), words);
        await picture('2-write');
        await tap('live-ticket-send');
        await picture('3-sent');
        (ticket['messages']! as List).add({'from': 'support', 'text': answer});
        ticket['status'] = 'resolved';
        ForegroundNotices.instance.received(const {'kind': 'support_reply'});
        await t.pumpAndSettle();
        expect(find.text(tr.supportRatingTitle), findsOneWidget);
        await picture('4-solved');
      });
    }
  }
}
