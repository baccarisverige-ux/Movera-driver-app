// Profile redesign (owner 2026-11-28, mockup v1 approved): a look change
// only. White, black text, cards with a 1 px #ECECEC border, Solar Linear
// icons, a green dot before "Aktiv", the "Not verified" e-mail line black.
// No colour of the screen is orange or blue, and every row is still there
// and opens its page.
//
// No real name or address: only example.test.
import 'dart:convert';

import 'package:flutter/material.dart';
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
import 'package:movera/presentation/driver/profile/profile_solar_icons.dart';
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

  Future<void> pump(WidgetTester tester, DriverAccountSession account) async {
    await tester.binding.setSurfaceSize(const Size(393, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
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
      if (w is ProfileSolarIcon) check('Solar ${w.icon}', w.color);
      if (w is Material) check('Material', w.color);
      if (w is Scaffold) check('Scaffold', w.backgroundColor);
      if (w is CircleAvatar) check('Avatar', w.backgroundColor);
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

  testWidgets('the "Not verified" line is black; the active dot is green', (
    tester,
  ) async {
    await pump(tester, _session('active'));
    final line = tester.widget<Text>(
      find.text(ptr.contactEmailNotVerified(_email)),
    );
    expect(line.style?.color, Colors.black);
    final dot = tester.widget<Container>(
      find.byKey(const ValueKey('profile-header-dot')),
    );
    expect((dot.decoration! as BoxDecoration).color, const Color(0xFF2FBF5B));
  });

  // Owner 2026-11-29: "Logga ut" stays red (#B84F3D) as before. Red (hue
  // about 9) is outside the orange band of the colour scan above.
  testWidgets('"Log out" stays red #B84F3D', (tester) async {
    await pump(tester, _session('active'));
    final text = tester.widget<Text>(find.text(tr.logOut));
    expect(text.style?.color, const Color(0xFFB84F3D));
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
      tr.analytics,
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
    // Each row has its Solar icon on a 34 px square.
    expect(find.byType(ProfileSolarIcon), findsWidgets);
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
