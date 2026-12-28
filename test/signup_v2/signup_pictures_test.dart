import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/signup/signup_checklist_screen.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:movera/presentation/driver/signup/signup_info_screen.dart';
import 'package:movera/presentation/driver/signup/signup_profile_screen.dart';

import 'signup_fake.dart';

/// P6, the sign-up in the new design (pictures wall4 18 to 22 and wall5 23 to
/// 27, approved 24 Dec). SIGNUP_PICTURES set to a folder writes each page's
/// picture (393 x 852, en) to put beside the approved one; nothing is written
/// in CI. The checks on each page's look run always.
final String? _out = Platform.environment['SIGNUP_PICTURES'];

Future<void> _inter() async {
  final loader = FontLoader('Inter');
  for (final w in [400, 500, 600]) {
    loader.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await loader.load();
}

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(fontFamily: 'Inter'),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: const EdgeInsets.only(top: 59, bottom: 34),
        viewPadding: const EdgeInsets.only(top: 59, bottom: 34),
      ),
      child: home,
    ),
  ),
);

/// Shows [screen] on a 393 x 852 phone; with SIGNUP_PICTURES writes it.
Future<void> _picture(
  WidgetTester tester,
  String name,
  Widget screen, {
  Future<void> Function()? before,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(screen)));
  await settle(tester);
  if (before != null) await before();
  if (_out == null) return;
  final render =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 3.069);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(_inter);
  setUp(() => DriverAppTexts.language = 'en');

  testWidgets('21 checklist: heading on the grey, progress band, steps, '
      'blue button and Continue later', (tester) async {
    final flow =
        fakeFlow(
            FakeSignupServer(photoStatus: 'approved'),
            phone: '+46701740605',
          )
          ..data.country = 'SE'
          ..data.detailsDone = true;
    await _picture(tester, '21-checklist', SignupChecklistScreen(flow: flow));
    expect(find.text("Let's set up your account"), findsOneWidget);
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('Added'), findsNWidgets(2));
    final send = tester.getRect(find.byKey(const ValueKey('signup-send')));
    final later = tester.getRect(find.byKey(const ValueKey('signup-later')));
    expect(later.top, greaterThanOrEqualTo(send.bottom));
    expect(send.height, closeTo(45.6, 1));
  });

  testWidgets('22 your profile: photo band, You are as two rows on the '
      'page, Done', (tester) async {
    final flow = fakeFlow(FakeSignupServer(), phone: '+46701740605')
      ..data.country = 'SE'
      ..data.accountType = 'driver';
    await _picture(tester, '22-profile', SignupProfileScreen(flow: flow));
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Tap to add a photo'), findsOneWidget);
    expect(find.byKey(const ValueKey('account-type-fleet')), findsOneWidget);
    final done = tester.getRect(
      find.byKey(const ValueKey('signup-profile-done')),
    );
    final rows = tester.getRect(
      find.byKey(const ValueKey('signup-account-type')),
    );
    expect(done.top, greaterThan(rows.bottom));
    // A company shows its fields under the choice.
    await tester.tap(find.byKey(const ValueKey('account-type-fleet')));
    await settle(tester);
    expect(flow.data.accountType, 'fleet');
    expect(find.byKey(const ValueKey('signup-companyName')), findsOneWidget);
  });

  testWidgets('20 your details: grey line, Country and Region band, You '
      'band with the names side by side, home address band, Continue', (
    tester,
  ) async {
    final flow = fakeFlow(FakeSignupServer(), phone: '+46700000000')
      ..data.country = 'SE'
      ..data.cityId = 'stockholm_lan'
      ..data.firstName = 'Alex'
      ..data.lastName = 'Sample'
      ..data.email = 'name@example.com'
      ..data.street = 'Samplegatan 1'
      ..data.postalCode = '111 22'
      ..data.city = 'Stockholm'
      ..data.language = 'en';
    await _picture(
      tester,
      '20-details',
      SignupInfoScreen(flow: flow),
      before: () async {
        await typeIn(tester, 'signup-firstName', 'Alex');
        await typeIn(tester, 'signup-lastName', 'Sample');
        await typeIn(tester, 'signup-email', 'name@example.com');
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(tester);
        await tester.drag(
          find.byKey(const ValueKey('signup-info-screen')),
          const Offset(0, 300),
        );
        await settle(tester);
      },
    );
    expect(find.text('As they appear on your official papers.'), findsOne);
    final first = tester.getRect(
      find.byKey(const ValueKey('signup-firstName')),
    );
    final last = tester.getRect(find.byKey(const ValueKey('signup-lastName')));
    expect(first.top, last.top);
    expect(last.left, greaterThan(first.right - 1));
    expect(find.byKey(const ValueKey('signup-country')), findsOneWidget);
  });

  testWidgets('23 your documents, 24 the add sheet, 25 check', (tester) async {
    final server = FakeSignupServer();
    final flow =
        fakeFlow(
            server,
            phone: '+46700000000',
            pages: [fakePage(200), fakePage(210)],
          )
          ..data.country = 'FR'
          ..data.accountType = 'fleet';
    await _picture(tester, '23-documents', SignupDocumentsScreen(flow: flow));
    expect(find.text('Your documents'), findsOneWidget);
    expect(find.text('With Kbis'), findsOneWidget);
    final add = find.byKey(const ValueKey('doc-add-driving_license'));
    expect(add, findsOneWidget);
    await tester.tap(add);
    await settle(tester);
    await _picture(
      tester,
      '24-add-sheet',
      SignupDocumentsScreen(flow: flow),
      before: () async {
        await tester.tap(add);
        await settle(tester);
      },
    );
    expect(find.text('Front and back · 2 photos'), findsOneWidget);
    expect(find.byKey(const ValueKey('add-option-scan')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('add-option-scan')));
    await settle(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('doc-open-scanner')));
      await settle(tester);
    }
    expect(find.text('Check'), findsOneWidget);
    expect(find.text('Both sides are sharp'), findsOneWidget);
    final send = tester.getRect(find.byKey(const ValueKey('doc-send')));
    final retake = tester.getRect(find.byKey(const ValueKey('doc-retake')));
    expect(retake.top, greaterThan(send.bottom));
    if (_out != null) {
      final render =
          tester.renderObject(find.byType(RepaintBoundary).first)
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 3.069);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/25-check.png').writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
      });
    }
    expect(server.uploads, isEmpty);
  });
}
