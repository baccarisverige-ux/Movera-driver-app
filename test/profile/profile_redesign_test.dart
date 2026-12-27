// Profile in the new design (approved picture wprof1, 2026-12-24; before:
// the redesign of 2026-11-28). A look change only: a white page, black
// words, thin icons, the active status green, the "Not verified" e-mail
// line black, Log out red. No colour of the screen is orange or blue (but
// the circle behind the initials), and every row is still there, in its
// order, and opens its page.
//
// No real name or address: only example.test.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/profile/profile_look.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _email = 'namn@example.test';

// A 1x1 white PNG: the photo the driver added at sign-up.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC',
);

DriverAccountSession _session(
  String status, {
  List<Map<String, dynamic>> documents = const [],
}) =>
    DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient((request) async {
            if (request.url.path == '/api/v1/driver/documents/doc-photo/file') {
              return http.Response.bytes(
                _png,
                200,
                headers: {'content-type': 'image/png'},
              );
            }
            return http.Response('{}', 404);
          }),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    )..replace(
      DriverAccount.fromJson({
        'driverId': 'd1',
        'accountStatus': status,
        'firstName': 'Förnamn',
        'lastName': 'Efternamn',
        'version': 1,
        'country': 'SE',
        'email': _email,
        'documents': documents,
      }),
    );

/// Orange (hue 15-50) or blue (hue 185-260) with real saturation.
bool _orangeOrBlue(Color? color) {
  if (color == null || color.a == 0) return false;
  final hsv = HSVColor.fromColor(color);
  if (hsv.saturation < 0.25 || hsv.value < 0.2) return false;
  final h = hsv.hue;
  return (h >= 15 && h <= 50) || (h >= 185 && h <= 260);
}

void main() {
  late DriverRuntimeConfig previous;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    previous = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      authRequired: true,
    );
    DriverLanguage.resetForTest();
  });

  tearDown(() {
    DriverRuntimeConfig.current = previous;
    DriverLanguage.resetForTest();
  });

  Future<void> pump(
    WidgetTester tester,
    DriverAccountSession account, {
    ThemeData? theme,
  }) async {
    await tester.binding.setSurfaceSize(const Size(393, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: DriverRuntimeScope(
            session: controller,
            homeBuilder: () => const SizedBox(),
            account: account,
            child: const DriverProfile(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('no orange or blue anywhere on the screen', (tester) async {
    await pump(tester, _session('active'));
    final profile = find.byType(DriverProfile);
    final bad = <String>[];
    void check(String what, Color? color) {
      // The circle behind the initials, as in the picture.
      if (color == const Color(0xFF465F78)) return;
      if (_orangeOrBlue(color)) bad.add('$what $color');
    }

    for (final e
        in find
            .descendant(
              of: profile,
              matching: find.byWidgetPredicate((_) => true),
            )
            .evaluate()) {
      final w = e.widget;
      if (w is Text) check('Text "${w.data}"', w.style?.color);
      if (w is Icon) check('Icon', w.color);
      if (w is MoveraPageIcon) check('Icon ${w.icon}', w.color);
      if (w is MoveraStrokeIcon) check('Stroke ${w.stroke}', w.color);
      if (w is Material) check('Material', w.color);
      if (w is Scaffold) check('Scaffold', w.backgroundColor);
      if (w is Container && w.decoration is BoxDecoration) {
        final d = w.decoration! as BoxDecoration;
        check('Box', d.color);
        if (d.border case final Border b) check('Border', b.top.color);
      }
    }
    for (final e in find.byType(RichText).evaluate()) {
      final style = (e.widget as RichText).text.style;
      check('RichText', style?.color);
    }
    expect(bad, isEmpty);
    expect(
      tester
          .widget<Scaffold>(
            find.descendant(of: profile, matching: find.byType(Scaffold)),
          )
          .backgroundColor,
      Colors.white,
    );
  });

  testWidgets('the "Not verified" line is black; Active is green', (
    tester,
  ) async {
    await pump(tester, _session('active'));
    final line = tester.widget<Text>(
      find.text(ptr.contactEmailNotVerified(_email)),
    );
    expect(line.style?.color, MoveraPageColors.ink);
    expect(line.style?.fontWeight, FontWeight.w500);
    Color? status() => tester
        .widget<Text>(find.byKey(const ValueKey('profile-header-status')))
        .style
        ?.color;
    expect(status(), MoveraPageColors.green);
    await tester.pumpWidget(const SizedBox());
    await pump(tester, _session('suspended'));
    expect(status(), isNot(MoveraPageColors.green));
  });

  // Owner 2026-11-29: "Logga ut" stays red (wprof1: #D03A2B). Red (hue
  // about 5) is outside the orange band of the colour scan above.
  testWidgets('"Log out" stays red', (tester) async {
    await pump(tester, _session('active'));
    final text = tester.widget<Text>(find.text(tr.logOut));
    expect(text.style?.color, const Color(0xFFD03A2B));
    expect(_orangeOrBlue(text.style?.color), isFalse);
  });

  testWidgets('every row is still there, in order, and tappable', (
    tester,
  ) async {
    await pump(tester, _session('active'));
    final titles = [
      tr.vehicles,
      tr.contactChangePhone,
      tr.acctEmail,
      tr.myFleet,
      // T25: the Analytics row is hidden (its own test below).
      tr.myBank,
      tr.documents,
      tr.privacyPolicyTitle,
      tr.termsOfService,
      ptr.helpCenter,
      ptr.acctDeleteTitle,
      tr.logOut,
    ];
    var lastY = -1.0;
    for (final title in titles) {
      final text = find.text(title);
      expect(text, findsOneWidget, reason: title);
      final y = tester.getTopLeft(text).dy;
      expect(y, greaterThan(lastY), reason: '$title keeps its order');
      lastY = y;
      final tap = find.ancestor(of: text, matching: find.byType(InkWell));
      expect(
        tester.widget<InkWell>(tap.first).onTap,
        isNotNull,
        reason: '$title is tappable',
      );
    }
    // Each row has its thin icon and is 44 pt or more to touch.
    expect(find.byType(ProfileRow), findsNWidgets(titles.length));
    for (final row in find.byType(ProfileRow).evaluate()) {
      expect(row.size!.height, greaterThanOrEqualTo(44));
    }
  });

  // T25, owner 27 Dec 2026 ("I don't want that"): the Analytics page is not
  // shown in the side menu. Hidden, not deleted: the page and its code stay
  // (test/design/analytics_design_test.dart still draws it). The rows
  // around it keep their places.
  // Picture: --dart-define=PROFILE_SHOTS=dir --update-goldens.
  testWidgets('Analytics is not shown in the side menu', (tester) async {
    const shots = String.fromEnvironment('PROFILE_SHOTS');
    if (shots.isNotEmpty) {
      // Real letters in the picture only (the other tests keep the test font).
      for (final (family, folder, weights) in const [
        ('Urbanist', 'urbanist', ['500', '600', '800']),
        ('Inter', 'inter', ['400', '500', '600']),
      ]) {
        final loader = FontLoader(family);
        for (final w in weights) {
          final file = File('assets/fonts/$folder/$family-$w.ttf');
          loader.addFont(
            Future.value(ByteData.sublistView(file.readAsBytesSync())),
          );
        }
        await loader.load();
      }
    }
    await pump(
      tester,
      _session('active'),
      theme: shots.isEmpty ? null : ThemeData(fontFamily: 'Urbanist'),
    );
    if (shots.isNotEmpty) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('$shots/side-menu.png'),
      );
    }
    expect(find.text(tr.analytics), findsNothing);
    expect(DriverProfile.showAnalytics, isFalse);
    expect(find.text(tr.myBank), findsOneWidget);
    expect(find.text(tr.documents), findsOneWidget);
  });

  // Owner 2026-11-29: the avatar is the driver's real sign-up photo when he
  // added one; his initials only when there is none.
  testWidgets('the avatar shows the sign-up photo when there is one', (
    tester,
  ) async {
    await pump(
      tester,
      _session(
        'active',
        documents: [
          {
            'documentId': 'doc-photo',
            'type': 'profile_photo',
            'status': 'approved',
          },
        ],
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    final photo = find.byKey(const ValueKey('profile-header-photo'));
    expect(photo, findsOneWidget);
    expect(
      (tester.widget<CircleAvatar>(photo).backgroundImage! as MemoryImage)
          .bytes,
      _png,
    );
    expect(find.byKey(const ValueKey('profile-header-initials')), findsNothing);
  });

  testWidgets('no photo (or a rejected one): the initials', (tester) async {
    await pump(
      tester,
      _session(
        'active',
        documents: [
          {
            'documentId': 'doc-photo',
            'type': 'profile_photo',
            'status': 'rejected',
          },
        ],
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('profile-header-photo')), findsNothing);
    expect(
      find.byKey(const ValueKey('profile-header-initials')),
      findsOneWidget,
    );
    expect(find.text('FE'), findsOneWidget);
  });
}
