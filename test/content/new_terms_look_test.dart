// Owner 2026-12-25: the new terms in the new design (Rules
// plan/pictures/driver-old-look/pair-15-new-terms.png); the same words, the
// same moment, the same answer to the server.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/content/driver_content.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/content/driver_content_gate.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show topFonts;

const _title = {
  'sv': 'Villkor för förare',
  'fr': 'Conditions pour les chauffeurs',
  'en': 'Terms for drivers',
};
const _privacy = {
  'sv': 'Integritetspolicy',
  'fr': 'Politique de confidentialité',
  'en': 'Privacy policy',
};

class _Legal extends DriverLegal {
  _Legal(this.paragraphs, this.answer);

  final int paragraphs;
  final Future<bool> Function() answer;

  String get _text => [
    for (var i = 1; i <= paragraphs; i++)
      'Text $i that Movera has published for the country. '
          'The driver reads it by scrolling down.',
  ].join('\n\n');

  @override
  LegalTexts get current => LegalTexts(
    country: 'SE',
    version: 2,
    reaccept: true,
    terms: LegalDocument(
      title: _title,
      text: {for (final l in _title.keys) l: _text},
    ),
    privacy: LegalDocument(
      title: _privacy,
      text: {for (final l in _title.keys) l: '$_text The last words.'},
    ),
  );

  @override
  Future<bool> accept() => answer();
}

Future<void> _open(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
}) async {
  await topFonts(tester);
  useShadows();
  addTearDown(() => debugDisableShadows = true);
  final before = DriverAppTexts.language;
  DriverAppTexts.language = language;
  addTearDown(() => DriverAppTexts.language = before);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final small = size.width < 330;
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey<String>('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, _) => MediaQuery(
          data: MediaQueryData(
            size: size,
            padding: EdgeInsets.only(
              top: small ? 20 : 62,
              bottom: small ? 0 : 34,
            ),
            textScaler: TextScaler.linear(text),
          ),
          child: Stack(children: [page]),
        ),
        home: const SizedBox(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void _end(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  debugDisableShadows = true;
}

Widget _terms({int paragraphs = 2, Future<bool> Function()? answer}) =>
    LegalAcceptScreen(legal: _Legal(paragraphs, answer ?? () async => true));

void main() {
  testWidgets('as the approved picture', (tester) async {
    await _open(tester, _terms());
    await shoot(tester, 'terms/402-en');
    expect(find.text('New terms'), findsOneWidget);
    expect(find.text('Terms for drivers'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
    final card = tester.getRect(byKey('new-terms-card'));
    expect(card.left, closeTo(16.2, .5));
    expect(card.right, closeTo(402 - 16.2, .5));
    expect(card.top, closeTo(243, 3));
    final button = tester.getRect(byKey('legal-accept-button'));
    expect(button.left, closeTo(19.2, .5));
    expect(button.bottom, closeTo(874 - 36.7, 1));
    final face = tester.widget<FilledButton>(
      find.descendant(
        of: byKey('legal-accept-button'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(
      face.style!.backgroundColor!.resolve(const {}),
      const Color(0xFF058CFF),
    );
    _end(tester);
  });

  testWidgets('a long text moves, the head and the button stay', (
    tester,
  ) async {
    await _open(tester, _terms(paragraphs: 20));
    final title = tester.getRect(find.text('New terms'));
    final button = tester.getRect(byKey('legal-accept-button'));
    await tester.drag(byKey('new-terms-card'), const Offset(0, -9000));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getRect(find.text('New terms')), title);
    expect(tester.getRect(byKey('legal-accept-button')), button);
    expect(
      tester.getRect(find.textContaining('The last words.')).bottom,
      lessThan(button.top),
    );
    await shoot(tester, 'terms/402-en-end');
    _end(tester);
  });

  testWidgets('one tap, one answer; not saved: the same words as before', (
    tester,
  ) async {
    final answer = Completer<bool>();
    var asked = 0;
    await _open(
      tester,
      _terms(
        answer: () {
          asked++;
          return answer.future;
        },
      ),
    );
    await tester.tap(byKey('legal-accept-button'));
    await tester.pump();
    await tester.tap(byKey('legal-accept-button'), warnIfMissed: false);
    await tester.pump();
    expect(asked, 1);
    answer.complete(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.contentTermsFailed), findsOneWidget);
    await shoot(tester, 'terms/402-en-failed');
    _end(tester);
  });

  testWidgets("the admin's own terms: his title and text", (tester) async {
    int? version;
    await _open(
      tester,
      TermsAcceptScreen(
        item: DriverContentItem.tryParse(const {
          'version': 3,
          'slot': 'legal',
          'title': 'Terms 2027',
          'text': {'sv': 'Hej', 'fr': 'Bonjour', 'en': 'Hello driver'},
        })!,
        version: 3,
        accept: (v) async {
          version = v;
          return true;
        },
      ),
    );
    expect(find.text('Terms 2027'), findsOneWidget);
    expect(find.text('Hello driver'), findsOneWidget);
    await shoot(tester, 'terms/402-en-admin');
    await tester.tap(byKey('content-terms-accept'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(version, 3);
    _end(tester);
  });

  for (final (size, text) in [
    (const Size(402, 874), 1.0),
    (const Size(402, 874), 2.0),
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(320, 568), 3.12),
  ]) {
    for (final language in ['sv', 'fr', 'en']) {
      final name = '${size.width.round()}-$text-$language';
      testWidgets('everything can be read and accepted $name', (tester) async {
        await _open(
          tester,
          _terms(paragraphs: 6),
          size: size,
          text: text,
          language: language,
        );
        await shoot(tester, 'terms/long-$name');
        final last = find.textContaining('The last words.');
        await tester.scrollUntilVisible(
          last,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -9000),
        );
        await tester.pump(const Duration(seconds: 1));
        final button = tester.getRect(byKey('legal-accept-button'));
        expect(tester.getRect(last).bottom, lessThanOrEqualTo(button.top));
        expect(button.height, greaterThanOrEqualTo(48));
        expect(button.bottom, lessThanOrEqualTo(size.height));
        await shoot(tester, 'terms/long-$name-end');
        _end(tester);
      });
    }
  }
}
