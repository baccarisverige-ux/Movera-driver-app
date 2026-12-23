// The driver's cleaning fee page (owner decisions 185 to 188, picture
// plan/pictures/cleaning-fee-2-2026-12-23.png, left side): "Dirty car?",
// photos, the amount up to the zone's highest, Send, and where the claim
// stands afterwards. The service's shapes are the contract's
// (contract.json#cleaningClaims, 0.18.259, copied as 0.18.262); the page is
// tested against FakeCleaningClaimService, the real service on its own.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/cleaning%20fee/cleaning_fee_page.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A 1 x 1 PNG.
final _png = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, //
  0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84,
  120, 156, 99, 248, 255, 255, 63, 0, 5, 254, 2, 254, 167, 53, 129, 132, 0,
  0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

class _Picker implements DocumentFilePicker {
  bool cameraBlocked = false;
  int taken = 0;

  PickedDocumentFile _photo() => PickedDocumentFile(
    bytes: _png,
    fileName: 'dirt-${++taken}.png',
    mediaType: 'image/png',
  );

  @override
  Future<PickedDocumentFile?> takePhoto() async {
    if (cameraBlocked) {
      throw PlatformException(code: 'camera_access_denied');
    }
    return _photo();
  }

  @override
  Future<PickedDocumentFile?> choosePhoto() async => _photo();

  @override
  Future<PickedDocumentFile?> chooseFile() async => null;
}

final _now = DateTime(2026, 12, 23, 14, 20);
final _ended = DateTime(2026, 12, 23, 13, 52);
Money _kr(num units) => Money.units(units, currency: 'SEK');

Future<void> _open(
  WidgetTester t,
  FakeCleaningClaimService service, {
  _Picker? picker,
  String language = 'en',
  double text = 1,
  Size size = const Size(402, 874),
  String? rider = 'Anna',
}) async {
  DriverAppTexts.language = language;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: CleaningFeePage(
        tripId: 'trip-1',
        rideEndedAt: _ended,
        riderFirstName: rider,
        service: service,
        picker: picker ?? _Picker(),
        now: () => _now,
      ),
    ),
  );
  await t.pumpAndSettle();
}

Finder _send() => find.byKey(const ValueKey('cleaning-send'));

bool _sendOn(WidgetTester t) =>
    t.widget<ButtonStyleButton>(_send()).onPressed != null;

Future<void> _addPhoto(WidgetTester t, {String how = 'gallery'}) async {
  await t.ensureVisible(find.byKey(const ValueKey('cleaning-add-photo')));
  await t.tap(find.byKey(const ValueKey('cleaning-add-photo')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(ValueKey('cleaning-pick-$how')));
  await t.pumpAndSettle();
}

/// Sets the amount to [units] whole kronor the way the slider hands a
/// value to the page (raw, before the page rounds it to the zone's step).
/// The drag itself is checked in its own test.
Future<void> _setAmount(WidgetTester t, num units) async {
  final slider = find.byKey(const ValueKey('cleaning-amount'));
  await t.ensureVisible(slider);
  t.widget<Slider>(slider).onChanged!(units * 100.0);
  await t.pumpAndSettle();
}

String _amountShown(WidgetTester t) {
  final text = t.widget<Text>(
    find.byKey(const ValueKey('cleaning-amount-value')),
  );
  return text.textSpan!.toPlainText();
}

Future<void> _typeWords(WidgetTester t, String words) async {
  final field = find.byKey(const ValueKey('cleaning-words'));
  await t.ensureVisible(field);
  await t.enterText(field, words);
  await t.pumpAndSettle();
}

CleaningClaim _claim(CleaningClaimState state) => CleaningClaim(
  id: 'cln_1',
  state: state,
  amountAsked: _kr(600),
  amountApproved: state == CleaningClaimState.asked ? null : _kr(500),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('the picture\'s parts: title, line, Add photo, cost from 0 to '
      'the zone\'s highest, the ride, Send', (t) async {
    await _open(t, FakeCleaningClaimService());
    expect(find.text('Dirty car?'), findsOneWidget);
    expect(
      find.text('Take photos. We help you get the cleaning paid.'),
      findsOneWidget,
    );
    expect(find.text('Add photo'), findsOneWidget);
    expect(find.text('What happened?'), findsOneWidget);
    expect(find.text('Cleaning cost'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text(_kr(2000).formatted), findsOneWidget);
    expect(_amountShown(t), _kr(0).formatted);
    expect(find.text('Today 13:52 · Ride with Anna'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
  });

  testWidgets('a guest ride without a first name shows only when', (t) async {
    await _open(t, FakeCleaningClaimService(), rider: null);
    expect(find.text('Today 13:52'), findsOneWidget);
  });

  testWidgets('Send needs a photo, words (CleaningClaimUpload.words is '
      'required) and an amount', (t) async {
    final service = FakeCleaningClaimService();
    await _open(t, service);
    expect(_sendOn(t), isFalse);
    await _setAmount(t, 600);
    await _addPhoto(t);
    expect(_sendOn(t), isFalse, reason: 'no words');
    await _typeWords(t, '   ');
    expect(_sendOn(t), isFalse, reason: 'only spaces');
    await _typeWords(t, 'Coffee on the back seat');
    expect(_sendOn(t), isTrue);
    await _setAmount(t, 0);
    expect(_sendOn(t), isFalse, reason: 'nothing asked');
    expect(service.sent, isEmpty);
  });

  testWidgets('the amount moves in whole steps of about 1/200 of the highest '
      'and never passes it', (t) async {
    await _open(t, FakeCleaningClaimService());
    await _setAmount(t, 603);
    expect(_amountShown(t), _kr(600).formatted, reason: 'steps of 10 kr');
    final slider = find.byKey(const ValueKey('cleaning-amount'));
    await t.drag(slider, const Offset(2000, 0));
    await t.pumpAndSettle();
    expect(_amountShown(t), _kr(2000).formatted);
    await t.drag(slider, const Offset(-2000, 0));
    await t.pumpAndSettle();
    expect(_amountShown(t), _kr(0).formatted);
  });

  test('the step: 10 kr of 2,000 kr, 1 EUR of 150 EUR', () {
    CleaningClaimStart of(Money max) =>
        CleaningClaimStart(canAsk: true, maxAmount: max);
    expect(of(_kr(2000)).stepMinor, 1000);
    expect(of(Money.units(150, currency: 'EUR')).stepMinor, 100);
  });

  testWidgets('Send sends the amount, the words and every photo in one '
      'request, then shows where the claim stands', (t) async {
    final service = FakeCleaningClaimService();
    await _open(t, service);
    await _addPhoto(t, how: 'camera');
    await _addPhoto(t);
    await _typeWords(t, 'Coffee on the back seat');
    await _setAmount(t, 600);
    await t.ensureVisible(_send());
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(service.sent, hasLength(1));
    final sent = service.sent.single;
    expect(sent.amount, _kr(600));
    expect(sent.words, 'Coffee on the back seat');
    expect(sent.photos.map((p) => p.fileName), ['dirt-1.png', 'dirt-2.png']);
    expect(sent.photos.first.mediaType, 'image/png');
    expect(_send(), findsNothing);
    expect(find.text('Cleaning fee'), findsOneWidget);
    expect(_amountShown(t), _kr(600).formatted);
    expect(_done(t), ['Photos sent']);
  });

  testWidgets('at most four photos (CleaningClaimUpload.photos 1 to 4); one '
      'can be removed', (t) async {
    final service = FakeCleaningClaimService();
    await _open(t, service);
    for (var i = 0; i < 4; i++) {
      await _addPhoto(t);
    }
    expect(find.byKey(const ValueKey('cleaning-add-photo')), findsNothing);
    await t.tap(find.byTooltip('Remove photo').first);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('cleaning-add-photo')), findsOneWidget);
    await _typeWords(t, 'Mud');
    await _setAmount(t, 300);
    await t.ensureVisible(_send());
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(service.sent.single.photos, hasLength(3));
  });

  testWidgets('a send without an answer keeps photos, words and amount; the '
      'retry uses the same key, so the server never makes two claims', (
    t,
  ) async {
    final service = FakeCleaningClaimService()..failNextSend = true;
    await _open(t, service);
    await _addPhoto(t);
    await _typeWords(t, 'Mud');
    await _setAmount(t, 400);
    await t.ensureVisible(_send());
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(find.text('Could not send. Try again.'), findsOneWidget);
    expect(_amountShown(t), _kr(400).formatted);
    expect(_sendOn(t), isTrue);
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(service.sent, hasLength(1));
    expect(service.sendKeys, hasLength(2));
    expect(service.sendKeys.last, service.sendKeys.first);
    expect(_done(t), ['Photos sent']);
  });

  testWidgets('refused as too late: the page reads the server again and says '
      'until when', (t) async {
    final service = FakeCleaningClaimService(
      askUntil: DateTime(2026, 12, 23, 14, 30),
    )..refuseNextSend = 'cleaning_claim_too_late';
    await _open(t, service);
    await _addPhoto(t);
    await _typeWords(t, 'Mud');
    await _setAmount(t, 400);
    service.canAsk = false;
    await t.ensureVisible(_send());
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(
      find.text('Too late to ask: it was possible until 14:30.'),
      findsOneWidget,
    );
    expect(_send(), findsNothing);
  });

  testWidgets('refused because a claim is there: the page shows that claim', (
    t,
  ) async {
    final service = FakeCleaningClaimService()
      ..refuseNextSend = 'cleaning_claim_exists';
    await _open(t, service);
    await _addPhoto(t);
    await _typeWords(t, 'Mud');
    await _setAmount(t, 400);
    service.claim = _claim(CleaningClaimState.asked);
    await t.ensureVisible(_send());
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(_send(), findsNothing);
    expect(_amountShown(t), _kr(600).formatted);
    expect(_done(t), ['Photos sent']);
  });

  for (final (state, done) in [
    (CleaningClaimState.asked, ['Photos sent']),
    (CleaningClaimState.approved, ['Photos sent', 'Checked by our support']),
    (CleaningClaimState.disagreed, ['Photos sent', 'Checked by our support']),
    (CleaningClaimState.noAnswer, ['Photos sent', 'Checked by our support']),
    (CleaningClaimState.upheld, ['Photos sent', 'Checked by our support']),
    (
      CleaningClaimState.paid,
      ['Photos sent', 'Checked by our support', 'Paid to you'],
    ),
  ]) {
    testWidgets('a claim already sent ($state) shows where it stands, no '
        'Send', (t) async {
      await _open(t, FakeCleaningClaimService(claim: _claim(state)));
      expect(_send(), findsNothing);
      expect(find.text('Add photo'), findsNothing);
      expect(
        _amountShown(t),
        (state == CleaningClaimState.asked ? _kr(600) : _kr(500)).formatted,
        reason: 'the approved amount once there is one',
      );
      expect(_done(t), done);
    });
  }

  testWidgets('a refused claim says support did not approve it', (t) async {
    await _open(
      t,
      FakeCleaningClaimService(claim: _claim(CleaningClaimState.refused)),
    );
    expect(find.text('Not approved by our support'), findsOneWidget);
    expect(find.text('Paid to you'), findsNothing);
  });

  testWidgets('after the time to ask: no photo, no Send, it says until when', (
    t,
  ) async {
    await _open(
      t,
      FakeCleaningClaimService(
        askUntil: DateTime(2026, 12, 23, 14, 0),
        canAsk: false,
      ),
    );
    expect(
      find.text('Too late to ask: it was possible until 14:00.'),
      findsOneWidget,
    );
    expect(find.text('Add photo'), findsNothing);
    expect(_send(), findsNothing);
  });

  testWidgets('a refused camera says so; the photo library still works', (
    t,
  ) async {
    final picker = _Picker()..cameraBlocked = true;
    await _open(t, FakeCleaningClaimService(), picker: picker);
    await _addPhoto(t, how: 'camera');
    expect(find.text(tr.guideCameraBlockedTitle), findsOneWidget);
    await _addPhoto(t);
    expect(find.byTooltip('Remove photo'), findsOneWidget);
  });

  for (final (language, title, send, words) in [
    ('sv', 'Smutsig bil?', 'Skicka', 'Vad hände?'),
    ('fr', 'Voiture sale ?', 'Envoyer', "Que s'est-il passé ?"),
  ]) {
    testWidgets('$language words', (t) async {
      await _open(t, FakeCleaningClaimService(), language: language);
      expect(find.text(title), findsOneWidget);
      expect(find.text(send), findsOneWidget);
      expect(find.text(words), findsOneWidget);
    });
  }

  for (final language in ['en', 'sv', 'fr']) {
    testWidgets('$language at 320 x 568, text 3.12: no overflow, Send in '
        'reach by scrolling', (t) async {
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.exceptionAsString().split('\n').first);
        } else {
          previous?.call(d);
        }
      };
      addTearDown(() => FlutterError.onError = previous);
      await _open(
        t,
        FakeCleaningClaimService(),
        language: language,
        text: 3.12,
        size: const Size(320, 568),
      );
      await _addPhoto(t);
      await _typeWords(t, 'Mud');
      await _setAmount(t, 600);
      await t.ensureVisible(_send());
      await t.pumpAndSettle();
      final rect = t.getRect(_send());
      expect(rect.top >= 0 && rect.bottom <= 568, isTrue, reason: '$rect');
      FlutterError.onError = previous;
      expect(overflows, isEmpty);
    });
  }
}

/// The steps shown as done, in order.
List<String> _done(WidgetTester t) => [
  for (final e
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith(
                  'cleaning-step-done-',
                ),
          )
          .evaluate())
    switch ((e.widget.key! as ValueKey<String>).value.substring(
      'cleaning-step-done-'.length,
    )) {
      'photos' => 'Photos sent',
      'support' => 'Checked by our support',
      'paid' => 'Paid to you',
      final id => id,
    },
];
