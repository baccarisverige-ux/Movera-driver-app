import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_error_message.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The jobs already live (LIVE-2, LIVE-3, LIVE-7 of the ledger): a refusal of
/// the server that the driver read as "try again" says what is true.
/// Pictures: `--dart-define=LIVE_WORDS_SHOTS=dir --update-goldens`.
const _shots = String.fromEnvironment('LIVE_WORDS_SHOTS');

const _languages = ['en', 'sv', 'fr'];

const _processing = {
  'en':
      'Your last payment is still being processed. '
      'You can make a new one when it is done.',
  'sv':
      'Din senaste betalning behandlas fortfarande. '
      'Du kan göra en ny när den är klar.',
  'fr':
      'Votre dernier paiement est encore en cours de traitement. '
      'Vous pourrez en faire un autre quand il sera terminé.',
};

const _nothingOwed = {
  'en': 'You owe Movera nothing right now.',
  'sv': 'Du är inte skyldig Movera något just nu.',
  'fr': 'Vous ne devez rien à Movera pour le moment.',
};

const _noCountry = {
  'en': 'Your account has no country yet. Contact Movera support to add it.',
  'sv':
      'Ditt konto har inget land än. '
      'Kontakta Movera support för att lägga till det.',
  'fr':
      "Votre compte n'a pas encore de pays. "
      "Contactez l'assistance Movera pour l'ajouter.",
};

String _limitUntil(String language, String time) => switch (language) {
  'sv' => 'Du har nått gränsen för körtid. Vila till $time.',
  'fr' =>
    'Vous avez atteint la limite de temps de conduite. '
        "Reposez-vous jusqu'à $time.",
  _ => 'You have reached the driving-time limit. Rest until $time.',
};

const _limitNoTime = {
  'en':
      'You have reached the driving-time limit. '
      'Rest offline before you drive again.',
  'sv': 'Du har nått gränsen för körtid. Vila offline innan du kör igen.',
  'fr':
      'Vous avez atteint la limite de temps de conduite. '
      'Reposez-vous hors ligne avant de reprendre la route.',
};

const _failed = {
  'en': 'The payment did not go through. Try again.',
  'sv': 'Betalningen gick inte igenom. Försök igen.',
  'fr': "Le paiement n'a pas abouti. Réessayez.",
};

ApiError _refusal(
  String reason, {
  int status = 409,
  List<String> details = const [],
}) => ApiError(
  code: status == 404 ? 'not_found' : 'conflict',
  reason: reason,
  message: 'English words of the server',
  statusCode: status,
  details: details,
);

PayMovera _owes(int minor) => PayMovera.of({
  'enabled': true,
  'owedToMovera': {'amountMinor': minor, 'currency': 'SEK'},
  'reference': 'drv_01-202612',
  'stripe': true,
});

Finder _key(String k) => find.byKey(ValueKey<String>(k));

Future<void> _pump(WidgetTester t, Widget home, {double width = 390}) async {
  t.view.physicalSize = Size(width * 2, 1136);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Urbanist'),
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _shot(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('$_shots/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Urbanist');
    for (final w in ['500', '600', '800']) {
      final file = File('assets/fonts/urbanist/Urbanist-$w.ttf');
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await loader.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(DriverAppTexts.reset);

  for (final language in _languages) {
    group('Pay Movera by card ($language)', () {
      Future<int> pay(
        WidgetTester t,
        ApiError refusal, {
        int owedAfter = 2384,
      }) async {
        DriverAppTexts.language = language;
        var loads = 0;
        await _pump(
          t,
          PayMoveraScreen(
            load: () async => _owes(loads++ == 0 ? 2384 : owedAfter),
            startCard: () async => throw refusal,
            presentCard: (_) async => throw StateError('no card sheet'),
          ),
          width: 320,
        );
        await t.tap(_key('pay-movera-card-button'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        return loads;
      }

      testWidgets('the last payment is still being processed', (t) async {
        await pay(t, _refusal('payment_processing'));
        expect(find.text(_failed[language]!), findsNothing);
        expect(find.text(_processing[language]!), findsOneWidget);
        await _shot(t, 'pay-processing-$language');
      });

      testWidgets('nothing is owed: said, and the old amount goes', (t) async {
        final loads = await pay(t, _refusal('nothing_owed'), owedAfter: 0);
        expect(find.text(_failed[language]!), findsNothing);
        expect(find.text(_nothingOwed[language]!), findsOneWidget);
        expect(loads, 2);
        expect(_key('pay-movera-card-button'), findsNothing);
        await _shot(t, 'pay-nothing-owed-$language');
      });

      testWidgets('the account has no country', (t) async {
        await pay(t, _refusal('no_country', status: 404));
        expect(find.text(_failed[language]!), findsNothing);
        expect(find.text(_noCountry[language]!), findsOneWidget);
      });

      for (final reason in ['pay_request_off', 'currency_not_supported']) {
        testWidgets('$reason: card payment is not available', (t) async {
          await pay(t, _refusal(reason));
          expect(find.text(_failed[language]!), findsNothing);
          expect(find.text(tr.payErrPaymentsUnavailable), findsOneWidget);
        });
      }

      testWidgets('another refusal keeps its text', (t) async {
        await pay(t, _refusal('something_else'));
        expect(find.text(_failed[language]!), findsOneWidget);
      });
    });

    testWidgets('My bank: the account has no country ($language)', (t) async {
      DriverAppTexts.language = language;
      await _pump(
        t,
        Scaffold(
          body: PayoutAccountCard(
            country: 'SE',
            load: () async => const DriverPayoutAccount(
              status: PayoutAccountStatus.none,
              heldBalance: Money(minorUnits: 0, currency: 'SEK'),
            ),
            makeLink: () async => throw _refusal('no_country', status: 404),
            openLink: (_) async => throw StateError('must not open'),
          ),
        ),
        width: 320,
      );
      await t.tap(_key('payout-add-bank-button'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(_key('payout-link-failed'), findsNothing);
      expect(find.text(_noCountry[language]!), findsOneWidget);
      await _shot(t, 'bank-no-country-$language');
    });

    group('Going online at the driving-time limit ($language)', () {
      String said(List<String> details) {
        DriverAppTexts.language = language;
        return liveAvailabilityErrorMessage(
          _refusal('driving_limit_reached', details: details),
          online: true,
        );
      }

      test('says until when to rest, in the time of the phone', () {
        final until = ScheduledClock.realNow().add(const Duration(hours: 3));
        expect(
          said([
            'drivenMinutes:720',
            'maxMinutes:720',
            'canDriveAt:${until.toUtc().toIso8601String()}',
          ]),
          _limitUntil(language, clockLabel(until)),
        );
      });

      test('no time, a broken time or a time that is over: no clock', () {
        final past = ScheduledClock.realNow().subtract(
          const Duration(minutes: 5),
        );
        for (final details in [
          <String>[],
          ['canDriveAt:'],
          ['canDriveAt:soon'],
          ['canDriveAt:${past.toUtc().toIso8601String()}'],
        ]) {
          expect(said(details), _limitNoTime[language], reason: '$details');
        }
      });
    });
  }
}
