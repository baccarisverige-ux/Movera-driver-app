import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';

/// Two refusals that said "try again" (words: Fable 3, 2026-12-22):
/// `payout_goes_to_company` on My bank (server #444: a fleet's driver who
/// is not its owner gets no bank page) and a fleet invitation that is gone.
const _fleet = {
  'en':
      'You drive for a fleet, so your payouts go to the fleet. '
      'Ask the fleet owner about your pay. '
      'For money from before you joined, contact Movera support.',
  'sv':
      'Du kör för ett åkeri, så dina utbetalningar går till åkeriet. '
      'Fråga åkeriets ägare om din ersättning. '
      'Gäller det pengar från innan du gick med, kontakta Movera support.',
  'fr':
      'Vous conduisez pour une flotte : vos versements vont donc à la '
      "flotte. Pour votre rémunération, adressez-vous au responsable de la "
      "flotte. Pour de l'argent gagné avant votre arrivée dans la flotte, "
      "contactez l'assistance Movera.",
};

const _gone = {
  'en': 'This invitation is no longer open.',
  'sv': 'Inbjudan är inte längre öppen.',
  'fr': 'Cette invitation n’est plus ouverte.',
};

const _refused = ApiError(
  code: 'conflict',
  reason: 'payout_goes_to_company',
  message: 'You drive for a company.',
  statusCode: 409,
);

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['REFUSAL_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));

/// The card as My bank shows it: [role] is what the profile on the phone
/// says of the fleet; null: no fleet.
Future<void> _show(
  WidgetTester t, {
  String? role,
  String accountType = 'driver',
  PayoutAccountStatus status = PayoutAccountStatus.none,
  double text = 1,
  Future<PayoutOnboardingLink> Function()? link,
  Future<bool> Function(Uri)? open,
}) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final session = DriverSessionController();
  addTearDown(session.dispose);
  // No call may be made for it: this client refuses every one.
  final account = DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: MockClient((r) async {
          fail('a server call: ${r.url}');
        }),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore(),
      ),
    ),
  );
  account.replace(
    DriverAccount.fromJson({
      'driverId': 'drv_1',
      'version': 1,
      'accountType': accountType,
      if (role != null)
        'fleet': {'fleetId': 'f1', 'name': 'Åkeriet AB', 'role': role},
    }),
  );
  await t.pumpWidget(
    DriverRuntimeScope(
      session: session,
      homeBuilder: () => const SizedBox(),
      account: account,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              PayoutAccountCard(
                load: () async => DriverPayoutAccount(
                  status: status,
                  heldBalance: const Money(minorUnits: 12000, currency: 'SEK'),
                ),
                makeLink: link ?? () async => throw _refused,
                openLink: open ?? (_) async => fail('must not open'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_fonts);
  tearDown(DriverAppTexts.reset);

  for (final MapEntry(key: language, value: words) in _fleet.entries) {
    testWidgets('refused: the text stands in place of the whole card '
        '($language)', (t) async {
      DriverAppTexts.language = language;
      // The phone does not know of the fleet yet.
      await _show(t);
      expect(find.text(words), findsNothing);
      expect(_key('payout-held'), findsOneWidget);
      await t.tap(_key('payout-add-bank-button'));
      await t.pumpAndSettle();
      expect(find.text(words), findsOneWidget);
      expect(_key('payout-add-bank'), findsNothing);
      expect(_key('payout-held'), findsNothing);
      expect(_key('payout-add-bank-button'), findsNothing);
      expect(_key('payout-link-failed'), findsNothing);
    });

    testWidgets('320 wide with the largest text: every word shows '
        '($language)', (t) async {
      DriverAppTexts.language = language;
      for (final text in const [1.0, 2.0, 3.12]) {
        await _show(t, role: 'member', text: text);
        final box = t.getRect(find.text(words));
        expect(box.left, greaterThanOrEqualTo(20));
        expect(box.right, lessThanOrEqualTo(300));
        final whole = t.renderObject<RenderBox>(find.text(words));
        expect(whole.size.height, greaterThan(16 * text));
        await _shot(t, '$language-$text-at-once');
        expect(_key('payout-add-bank-button'), findsNothing);
        expect(t.takeException(), isNull);
        // A new visit to the page: the refusal belongs to the old one.
        await t.pumpWidget(const SizedBox());
      }
    });

    test('an invitation that is gone or answered ($language)', () {
      DriverAppTexts.language = language;
      String said(String code, String reason, int status) =>
          accountErrorMessage(
            ApiError(
              code: code,
              reason: reason,
              message: 'x',
              statusCode: status,
            ),
            fallback: 'try again',
          );
      expect(
        said('invalid_transition', 'invitation_closed', 409),
        _gone[language],
      );
      expect(said('not_found', 'invitation_not_found', 404), _gone[language]);
      // Not decided now: these keep the general text.
      for (final reason in const [
        'not_receiver',
        'not_sender',
        'driver_not_signed_up',
      ]) {
        expect(said('forbidden', reason, 403), 'try again');
      }
    });
  }

  // Row L-FLEET-ADD-BANK: the server refuses a bank from him, so the card
  // offers none, whatever the bank status is.
  for (final status in const [
    PayoutAccountStatus.none,
    PayoutAccountStatus.pending,
  ]) {
    testWidgets('a fleet\'s driver (${status.name}): the text at once, no '
        'promise of his money, no button', (t) async {
      await _show(t, role: 'member', status: status);
      expect(find.text(_fleet['en']!), findsOneWidget);
      expect(_key('payout-held'), findsNothing);
      expect(find.textContaining('all of it is paid out'), findsNothing);
      expect(_key('payout-add-bank-button'), findsNothing);
      expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
    });
  }

  for (final (name, role, type) in const [
    ('a fleet owner', 'owner', 'fleet'),
    ('a fleet account whose role is not sent', 'member', 'fleet'),
    ('a driver with no fleet', null, 'driver'),
  ]) {
    testWidgets('$name sees the normal card', (t) async {
      await _show(t, role: role, accountType: type);
      expect(find.text(_fleet['en']!), findsNothing);
      expect(find.text('Add bank to get paid'), findsOneWidget);
      expect(_key('payout-held'), findsOneWidget);
      expect(_key('payout-add-bank-button'), findsOneWidget);
    });

    testWidgets('$name: the button asks the server and the link opens', (
      t,
    ) async {
      var asked = 0;
      Uri? opened;
      await _show(
        t,
        role: role,
        accountType: type,
        link: () async {
          asked++;
          return PayoutOnboardingLink(
            url: Uri.parse('https://stripe.example/x'),
          );
        },
        open: (uri) async {
          opened = uri;
          return true;
        },
      );
      expect(asked, 0);
      await t.tap(_key('payout-add-bank-button'));
      await t.pumpAndSettle();
      expect(asked, 1);
      expect(opened, isNotNull);
    });
  }

  testWidgets('a bank added before: the same text, no weekly promise', (
    t,
  ) async {
    await _show(t, role: 'member', status: PayoutAccountStatus.active);
    expect(_key('payout-active'), findsOneWidget);
    expect(find.text(_fleet['en']!), findsOneWidget);
    expect(find.textContaining('every week'), findsNothing);
  });
}
