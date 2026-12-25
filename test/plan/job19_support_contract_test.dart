import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/constants/appcolors.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/presentation/driver/support/support_chat_card.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/widgets/movera_page.dart';

import '../support/support_chat_fixture.dart' show chooseTopic;

/// Contract v0.18.231 (`contract.json#supportDesk`, job 19): the unread mark,
/// the automatic messages and the stars of a finished conversation. With
/// `SUPPORT_CHAT_SHOTS=dir` the screens are also written as PNGs.
final String? _shots = Platform.environment['SUPPORT_CHAT_SHOTS'];

/// movera-server's rules for the person's own tickets.
class _Desk {
  final ticket = <String, Object?>{
    'ticketId': 'T-1',
    'subject': 'Payout is missing',
    'category': 'payment',
    'status': 'pending',
    'origin': 'person',
    'unread': false,
    'messages': <Object>[
      {'from': 'driver', 'text': 'My payout is missing.'},
    ],
  };
  int opened = 0;
  final feedback = <Map<String, dynamic>>[];
  bool ratedElsewhere = false;
  bool feedbackFails = false;

  /// The ticket closes while the driver is writing.
  bool closesOnWrite = false;

  void says(String text, {String? auto, String? name}) {
    (ticket['messages']! as List).add({
      'from': 'support',
      'text': text,
      'auto': ?auto,
      'supportName': ?name,
    });
    if (auto != 'person_wrote') ticket['unread'] = true;
  }

  void finish() {
    says(
      'Your conversation is now finished. Thank you for contacting Movera.',
      auto: 'finished',
    );
    ticket['status'] = 'resolved';
  }

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  ServerSupportTickets get tickets => ServerSupportTickets(
    api: ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/feedback')) {
          if (feedbackFails) {
            return _json({'code': 'internal', 'message': 'x'}, 500);
          }
          if (ratedElsewhere) {
            ticket['feedback'] = {
              'stars': 5,
              'text': '',
              'at': '2026-12-22T10:00:00Z',
            };
            return _json({
              'code': 'conflict',
              'reason': 'feedback_given',
              'message': 'x',
            }, 409);
          }
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          feedback.add(body);
          ticket['feedback'] = {
            'text': '',
            ...body,
            'at': '2026-12-22T10:00:00Z',
          };
          return _json(ticket, 201);
        }
        if (closesOnWrite && path.endsWith('/messages')) {
          return _json({
            'code': 'invalid_transition',
            'reason': 'ticket_closed',
            'message': 'x',
          }, 409);
        }
        if (path.endsWith('/T-1')) {
          opened++;
          ticket['unread'] = false;
          return _json(ticket);
        }
        if (path.endsWith('/tickets')) {
          return _json({
            'items': [ticket],
            'nextCursor': null,
          });
        }
        return _json({'code': 'not_found', 'message': 'x'}, 404);
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Finder _key(String name) => find.byKey(ValueKey<String>(name));

void main() {
  late _Desk desk;
  setUp(() => desk = _Desk());

  Future<void> openInbox(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          // As main.dart.
          theme: ThemeData.light(
            useMaterial3: true,
          ).copyWith(scaffoldBackgroundColor: AppColor.bg),
          home: LiveSupportInbox(tickets: desk.tickets),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openTicket(WidgetTester tester) async {
    await openInbox(tester);
    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
  }

  final mark = _key('live-ticket-unread-T-1');

  group('unread', () {
    testWidgets('an answer he has not read has a mark; it goes when he has '
        'read it', (tester) async {
      desk.says('It is on its way.', name: 'Ada');
      await openInbox(tester);
      expect(mark, findsOneWidget);
      await tester.tap(_key('live-ticket-T-1'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(mark, findsNothing);
    });

    testWidgets('no mark on a read ticket, nor from a server that does not '
        'send the field', (tester) async {
      await openInbox(tester);
      expect(mark, findsNothing);
      desk.ticket.remove('unread');
      await tester.pumpWidget(const SizedBox());
      await openInbox(tester);
      expect(mark, findsNothing);
    });

    testWidgets('a push while the list is open: the mark comes', (
      tester,
    ) async {
      await openInbox(tester);
      desk.says('It is on its way.', name: 'Ada');
      ForegroundNotices.instance.received(const {'kind': 'support_reply'});
      await tester.pumpAndSettle();
      expect(mark, findsOneWidget);
    });

    testWidgets('a ticket under another page is not read (that would mark it '
        'read unseen); it is read again when he is back on it', (tester) async {
      await openTicket(tester);
      expect(desk.opened, 1);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();
      desk.says('It is on its way.', name: 'Ada');
      ForegroundNotices.instance.received(const {'kind': 'support_reply'});
      await tester.pumpAndSettle();
      expect(desk.opened, 1);
      expect(desk.ticket['unread'], isTrue);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(desk.opened, 2);
      expect(find.text('It is on its way.'), findsOneWidget);
    });
  });

  testWidgets('automatic messages are from "Movera Support"; the one of a '
      'staff member has the first name, also on a ticket Movera opened', (
    tester,
  ) async {
    for (final origin in ['person', 'movera']) {
      desk = _Desk()..ticket['origin'] = origin;
      desk
        ..says('We have received it.', auto: 'person_wrote')
        ..says('Hi, I am Ada.', auto: 'support_took', name: 'Ada')
        ..says('Still working on it.', auto: 'support_silent');
      await tester.pumpWidget(const SizedBox());
      await openTicket(tester);
      expect(find.text(tr.supportMovera), findsNWidgets(2), reason: origin);
      expect(find.text('Ada'), findsOneWidget, reason: origin);
    }
  });

  group('a finished conversation', () {
    Future<void> star(WidgetTester tester, int stars) async {
      await tester.tap(_key('live-ticket-star-$stars'));
      await tester.pumpAndSettle();
    }

    Future<void> send(WidgetTester tester) async {
      await tester.ensureVisible(_key('live-ticket-comment-send'));
      await tester.tap(_key('live-ticket-comment-send'));
      await tester.pumpAndSettle();
    }

    testWidgets('stars alone are enough; then thanks, and no second rating', (
      tester,
    ) async {
      desk.finish();
      await openTicket(tester);
      expect(find.text('How was our support?'), findsOneWidget);
      expect(find.text('Leave a comment (optional)'), findsOneWidget);
      // Nothing chosen, nothing written: nothing to send.
      await send(tester);
      expect(desk.feedback, isEmpty);
      await star(tester, 2);
      await star(tester, 4);
      await send(tester);
      expect(desk.feedback, [
        {'stars': 4},
      ]);
      expect(_key('live-ticket-comment-done'), findsOneWidget);
      expect(find.text('Thank you for your rating.'), findsOneWidget);
      expect(_key('live-ticket-comment-send'), findsNothing);
      expect(_key('live-ticket-comment'), findsNothing);
    });

    testWidgets('stars with a comment go together', (tester) async {
      desk.finish();
      await openTicket(tester);
      await star(tester, 5);
      await tester.enterText(_key('live-ticket-comment'), ' Fast help ');
      await send(tester);
      expect(desk.feedback, [
        {'stars': 5, 'text': 'Fast help'},
      ]);
    });

    testWidgets('a failed send says so and keeps the stars and the words', (
      tester,
    ) async {
      desk
        ..finish()
        ..feedbackFails = true;
      await openTicket(tester);
      await star(tester, 3);
      await tester.enterText(_key('live-ticket-comment'), 'Fast help');
      await send(tester);
      expect(find.text(tr.supportReplyFailed), findsOneWidget);
      expect(find.text('Fast help'), findsOneWidget);
      desk.feedbackFails = false;
      await send(tester);
      expect(desk.feedback.single, {'stars': 3, 'text': 'Fast help'});
    });

    testWidgets('rated on another phone (409 feedback_given): thanks', (
      tester,
    ) async {
      desk
        ..finish()
        ..ratedElsewhere = true;
      await openTicket(tester);
      await star(tester, 3);
      await send(tester);
      expect(_key('live-ticket-comment-done'), findsOneWidget);
      expect(find.text(tr.supportReplyFailed), findsNothing);
    });

    testWidgets('it fits a small phone with large text and the keyboard', (
      tester,
    ) async {
      desk.finish();
      await openTicket(tester);
      await tester.binding.setSurfaceSize(const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.viewInsets = FakeViewPadding(
        bottom: 260 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the comment is a rounded box (approved picture)', (
    tester,
  ) async {
    desk.finish();
    await openInbox(tester);
    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(_key('live-ticket-comment'));
    for (final border in [
      field.decoration!.enabledBorder,
      field.decoration!.focusedBorder,
    ]) {
      expect(border, isA<OutlineInputBorder>());
      expect(
        (border! as OutlineInputBorder).borderRadius,
        BorderRadius.circular(14),
      );
    }
  });

  testWidgets(
    'the page and its "Write to Movera" card are white and grey, never '
    'the default purple',
    (tester) async {
      desk.finish();
      await openInbox(tester);
      Color? fill(Finder of) => tester
          .widget<Material>(
            find.descendant(of: of, matching: find.byType(Material)).first,
          )
          .color;
      // New design (wsup1): a white page with its own header, and the grey
      // support card in place of the black button; never the default purple.
      final page = tester.widget<MoveraPage>(_key('live-support-inbox'));
      expect(page.white, isTrue);
      expect(fill(_key('live-ticket-new')), SupportChatCard.background);
      await tester.tap(_key('live-ticket-T-1'));
      await tester.pumpAndSettle();
      // The conversation (wsup2) is the shared white page too.
      expect(
        tester.widget<MoveraPage>(find.byType(MoveraPage).last).white,
        isTrue,
      );
    },
  );

  testWidgets('a finished chat ends with Send, no "New ticket" (approved '
      'picture); the list has Write to Movera', (tester) async {
    desk.finish();
    await openInbox(tester);
    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
    expect(_key('live-ticket-comment-send'), findsOneWidget);
    expect(find.text(tr.supportNewTicket), findsNothing);
    await tester.tap(_key('live-ticket-star-5'));
    // Job 14: Send turns on with the next frame (off with no star).
    await tester.pump();
    await tester.tap(_key('live-ticket-comment-send'));
    await tester.pumpAndSettle();
    expect(_key('live-ticket-comment-done'), findsOneWidget);
    expect(find.text(tr.supportNewTicket), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_key('live-ticket-new'), findsOneWidget);
  });

  test('a finished ticket is "Closed", solved or closed', () {
    addTearDown(() => DriverAppTexts.language = 'en');
    for (final (code, word) in const [
      ('en', 'Closed'),
      ('sv', 'Stängt'),
      ('fr', 'Fermé'),
    ]) {
      DriverAppTexts.language = code;
      expect(liveTicketStatus('resolved'), word);
      expect(liveTicketStatus('closed'), word);
    }
  });

  testWidgets('closed while he was writing: "New ticket" stays', (
    tester,
  ) async {
    desk.closesOnWrite = true;
    await openInbox(tester);
    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('live-ticket-reply'), 'One more thing');
    await tester.tap(_key('live-ticket-reply-send'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.supportNewTicket));
    await tester.pumpAndSettle();
    await chooseTopic(tester, 'other');
    expect(_key('live-ticket-send'), findsOneWidget);
  });

  testWidgets('no default purple is left: the card, the form, the reply', (
    tester,
  ) async {
    const purple = [
      Color(0xFF6750A4), // primary
      Color(0xFFF7F2FA), // surfaceContainerLow
      Color(0xFFFEF7FF), // surface
    ];
    Color? fill(Finder button) => tester
        .widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)).first,
        )
        .color;
    desk.says('We look at it.', name: 'Ada');
    await openInbox(tester);
    // New design (wsup1): the ticket is a row on the white page.
    expect(tester.widget<MoveraPage>(_key('live-support-inbox')).white, isTrue);
    expect(fill(_key('live-ticket-new')), SupportChatCard.background);

    await tester.tap(_key('live-ticket-new'));
    await tester.pumpAndSettle();
    await chooseTopic(tester, 'other');
    // driver-support-2: a white page with the round blue button.
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      tester
          .widget<MoveraPage>(
            find.ancestor(
              of: _key('live-ticket-send'),
              matching: find.byType(MoveraPage),
            ),
          )
          .white,
      isTrue,
    );
    // driver-support-3: grey until he has written something.
    expect(fill(_key('live-ticket-send')), SupportBubble.grey);
    await tester.enterText(_key('live-ticket-message'), 'x');
    await tester.pump();
    expect(fill(_key('live-ticket-send')), MoveraPageColors.blue);
    final scheme = Theme.of(
      tester.element(_key('live-ticket-message')),
    ).colorScheme;
    expect(purple, isNot(contains(scheme.primary)));
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
    // The same round blue button in the conversation.
    expect(fill(_key('live-ticket-reply-send')), MoveraPageColors.blue);
    expect(
      Theme.of(tester.element(_key('live-ticket-reply'))).colorScheme.primary,
      MoveraDialogTheme.ink,
    );
  });

  testWidgets('screenshots (SUPPORT_CHAT_SHOTS)', (tester) async {
    final dir = _shots;
    if (dir == null) return;
    await tester.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT'];
      final fonts = '$root/bin/cache/artifacts/material_fonts';
      final roboto = FontLoader('Roboto');
      for (final style in ['Regular', 'Medium', 'Bold', 'Black']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('$fonts/Roboto-$style.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(
              ByteData.sublistView(
                File('$fonts/MaterialIcons-Regular.otf').readAsBytesSync(),
              ),
            ),
          ))
          .load();
    });
    Future<void> shot(String name) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(_key('shot'));
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('$dir/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    desk
      ..says(
        'Hi, I am Ada from Movera Support.',
        auto: 'support_took',
        name: 'Ada',
      )
      ..says('We have sent your payout today.', name: 'Ada');
    await openInbox(tester);
    await shot('1-list-unread');
    await tester.tap(_key('live-ticket-new'));
    await tester.pumpAndSettle();
    await shot('4-write-form');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
    await shot('5-reply');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    desk.finish();
    await tester.tap(_key('live-ticket-T-1'));
    await tester.pumpAndSettle();
    await tester.tap(_key('live-ticket-star-4'));
    await tester.pumpAndSettle();
    await shot('2-finished-stars');
    await tester.tap(_key('live-ticket-comment-send'));
    await tester.pumpAndSettle();
    await shot('3-rated');
  });
}
