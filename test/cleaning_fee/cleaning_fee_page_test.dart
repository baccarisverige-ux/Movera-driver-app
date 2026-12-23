// The driver's cleaning fee page (owner decisions 185 to 188, picture
// plan/pictures/cleaning-fee-2-2026-12-23.png, left side): "Dirty car?",
// photos, the amount up to the zone's highest, Send, and where the claim
// stands afterwards. Against FakeCleaningClaimService until contract
// 0.18.258 is frozen; the page is not linked yet.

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

/// Moves the amount to [units] whole kronor by dragging the slider.
Future<void> _setAmount(WidgetTester t, num units, {num max = 2000}) async {
  final slider = find.byKey(const ValueKey('cleaning-amount'));
  await t.ensureVisible(slider);
  final box = t.getRect(slider);
  // The slider's track is inset by its overlay on both sides.
  final inset = (t.widget<Slider>(slider).padding?.horizontal ?? 48) / 2;
  final left = box.left + inset, width = box.width - 2 * inset;
  await t.tapAt(Offset(left + width * units / max, box.center.dy));
  await t.pumpAndSettle();
}

String _amountShown(WidgetTester t) {
  final text = t.widget<Text>(
    find.byKey(const ValueKey('cleaning-amount-value')),
  );
  return text.textSpan!.toPlainText();
}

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

  testWidgets('Send stays off without a photo or without an amount', (t) async {
    final service = FakeCleaningClaimService();
    await _open(t, service);
    expect(_sendOn(t), isFalse);
    await _setAmount(t, 600);
    expect(_amountShown(t), _kr(600).formatted);
    expect(_sendOn(t), isFalse, reason: 'no photo');
    await _addPhoto(t);
    expect(_sendOn(t), isTrue);
    await _setAmount(t, 0);
    expect(_sendOn(t), isFalse, reason: 'nothing asked');
    expect(service.sent, isEmpty);
  });

  testWidgets('the amount moves in the zone\'s steps and never passes the '
      'highest amount', (t) async {
    await _open(
      t,
      FakeCleaningClaimService(maxAmount: _kr(1500), step: _kr(50)),
    );
    expect(find.text(_kr(1500).formatted), findsOneWidget);
    await _setAmount(t, 610, max: 1500);
    expect(_amountShown(t), _kr(600).formatted);
    final slider = find.byKey(const ValueKey('cleaning-amount'));
    await t.drag(slider, const Offset(2000, 0));
    await t.pumpAndSettle();
    expect(_amountShown(t), _kr(1500).formatted);
  });

  testWidgets('photos go up when they are taken; Send sends the amount and '
      'the photo ids, then shows where the claim stands', (t) async {
    final service = FakeCleaningClaimService();
    await _open(t, service);
    await _addPhoto(t, how: 'camera');
    await _addPhoto(t);
    expect(service.uploaded, hasLength(2));
    expect(service.uploaded.first.mediaType, 'image/png');
    await _setAmount(t, 600);
    await t.ensureVisible(_send());
    await t.tap(_send());
    await t.pumpAndSettle();
    expect(service.sent, hasLength(1));
    expect(service.sent.single.amount, _kr(600));
    expect(service.sent.single.photoIds, ['photo-1', 'photo-2']);
    expect(_send(), findsNothing);
    expect(find.text('Cleaning fee'), findsOneWidget);
    expect(_amountShown(t), _kr(600).formatted);
    expect(find.text('Photos sent'), findsOneWidget);
    expect(find.text('Checked by our support'), findsOneWidget);
    expect(find.text('Paid to you'), findsOneWidget);
    expect(_done(t), ['Photos sent']);
  });

  testWidgets('a photo that did not go up says so and goes up on a tap; it '
      'can be removed', (t) async {
    final service = FakeCleaningClaimService()..failNextUpload = true;
    await _open(t, service);
    await _addPhoto(t);
    expect(find.text('Not sent. Tap to try again.'), findsOneWidget);
    await _setAmount(t, 300);
    expect(_sendOn(t), isFalse, reason: 'a photo is not up yet');
    await t.tap(find.text('Not sent. Tap to try again.'));
    await t.pumpAndSettle();
    expect(find.text('Not sent. Tap to try again.'), findsNothing);
    expect(service.uploaded, hasLength(1));
    expect(_sendOn(t), isTrue);
    await t.tap(find.bySemanticsLabel('Remove photo'));
    await t.pumpAndSettle();
    expect(_sendOn(t), isFalse, reason: 'no photo left');
  });

  testWidgets('a send that fails keeps photos and amount; the retry uses the '
      'same key, so the server never makes two claims', (t) async {
    final service = FakeCleaningClaimService()..failNextSend = true;
    await _open(t, service);
    await _addPhoto(t);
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
    expect(find.text('Photos sent'), findsOneWidget);
    expect(service.sendKeys, hasLength(2));
    expect(service.sendKeys.first, isNotEmpty);
    expect(service.sendKeys.last, service.sendKeys.first);
  });

  for (final (state, done) in [
    (CleaningClaimState.sent, ['Photos sent']),
    (CleaningClaimState.approved, ['Photos sent', 'Checked by our support']),
    (
      CleaningClaimState.paid,
      ['Photos sent', 'Checked by our support', 'Paid to you'],
    ),
  ]) {
    testWidgets('a claim already sent ($state) shows where it stands, no '
        'Send', (t) async {
      await _open(
        t,
        FakeCleaningClaimService(
          claim: CleaningClaim(
            id: 'c',
            amount: _kr(600),
            photoCount: 2,
            state: state,
          ),
        ),
      );
      expect(_send(), findsNothing);
      expect(find.text('Add photo'), findsNothing);
      expect(_amountShown(t), _kr(600).formatted);
      expect(_done(t), done);
    });
  }

  testWidgets('a refused claim says support did not approve it', (t) async {
    await _open(
      t,
      FakeCleaningClaimService(
        claim: CleaningClaim(
          id: 'c',
          amount: _kr(600),
          photoCount: 1,
          state: CleaningClaimState.refused,
        ),
      ),
    );
    expect(find.text('Not approved by our support'), findsOneWidget);
    expect(find.text('Paid to you'), findsNothing);
  });

  testWidgets('after the time to ask: no photo, no Send, it says until when', (
    t,
  ) async {
    await _open(
      t,
      FakeCleaningClaimService(askUntil: DateTime(2026, 12, 23, 14, 0)),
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
    final service = FakeCleaningClaimService();
    await _open(t, service, picker: picker);
    await _addPhoto(t, how: 'camera');
    expect(find.text(tr.guideCameraBlockedTitle), findsOneWidget);
    await _addPhoto(t);
    expect(service.uploaded, hasLength(1));
  });

  for (final (language, title, send) in [
    ('sv', 'Smutsig bil?', 'Skicka'),
    ('fr', 'Voiture sale ?', 'Envoyer'),
  ]) {
    testWidgets('$language words', (t) async {
      await _open(t, FakeCleaningClaimService(), language: language);
      expect(find.text(title), findsOneWidget);
      expect(find.text(send), findsOneWidget);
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
List<String> _done(WidgetTester t) =>
    [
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
            (e.widget.key! as ValueKey<String>).value.substring(
              'cleaning-step-done-'.length,
            ),
        ]
        .map(
          (id) => switch (id) {
            'photos' => 'Photos sent',
            'support' => 'Checked by our support',
            'paid' => 'Paid to you',
            _ => id,
          },
        )
        .toList();
