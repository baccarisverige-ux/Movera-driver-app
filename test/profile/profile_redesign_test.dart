// Profile, driver new design (P3, approved picture wprof1.png, 2026-12-24),
// which replaces the 2026-11-28 look: a look change only. The shared white
// page, thin Solar icons, the grey header card with the slate avatar, the
// status word green when active, the "Not verified" e-mail line dark, Log out
// in the shared red. Only the picture's colours are on the screen, and every
// row is still there and opens its page.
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

/// The colours of wprof1.png (and the shared parts it is built from).
final _pictureColours = <int>{
  Colors.white.toARGB32(),
  Colors.transparent.toARGB32(),
  MoveraPageColors.body.toARGB32(),
  MoveraPageColors.ink.toARGB32(),
  MoveraPageColors.second.toARGB32(),
  MoveraPageColors.thinIcon.toARGB32(),
  MoveraPageColors.green.toARGB32(),
  MoveraPageColors.red.toARGB32(),
  MoveraPageColors.headerLine.toARGB32(),
  MoveraPageColors.separator.toARGB32(),
  Color(0xFF465F78).toARGB32(),
  Color(0xFF4A4D55).toARGB32(),
  // The version line under the list (wprof1.png .vn).
  Color(0xFF9BA1AB).toARGB32(),
};

bool _offPicture(Color? color) {
  if (color == null || color.a == 0) return false;
  return !_pictureColours.contains(color.withValues(alpha: 1).toARGB32());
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

  testWidgets('only the colours of the approved picture on the screen', (
    tester,
  ) async {
    await pump(tester, _session('active'));
    final profile = find.byType(DriverProfile);
    final bad = <String>[];
    void check(String what, Color? color) {
      if (_offPicture(color)) bad.add('$what $color');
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
      if (w is MoveraPageIcon) check('Solar ${w.icon}', w.color);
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

  testWidgets('the "Not verified" line is dark; "Active" is green', (
    tester,
  ) async {
    await pump(tester, _session('active'));
    final line = tester.widget<Text>(
      find.text(ptr.contactEmailNotVerified(_email)),
    );
    expect(line.style?.color, MoveraPageColors.ink);
    expect(line.style?.fontWeight, FontWeight.w500);
    final status = tester.widget<Text>(
      find.byKey(const ValueKey('profile-header-status')),
    );
    expect(status.style?.color, MoveraPageColors.green);
  });

  testWidgets('a driver not active yet: the status word is not green', (
    tester,
  ) async {
    await pump(tester, _session('pending_review'));
    final status = tester.widget<Text>(
      find.byKey(const ValueKey('profile-header-status')),
    );
    expect(status.style?.color, isNot(MoveraPageColors.green));
  });

  // Owner 2026-11-29: "Logga ut" stays red; the new design (wprof1.png)
  // draws it in the shared red, its icon too.
  testWidgets('"Log out" is red, its icon too', (tester) async {
    await pump(tester, _session('active'));
    final text = tester.widget<Text>(find.text(tr.logOut));
    expect(text.style?.color, MoveraPageColors.red);
    final icon = tester.widget<MoveraPageIcon>(
      find.descendant(
        of: find.byKey(const ValueKey('profile-logout')),
        matching: find.byType(MoveraPageIcon),
      ),
    );
    expect(icon.color, MoveraTone.red.icon);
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
    // Each row has its thin Solar icon (wprof1.png): 12 rows here.
    final icons = tester
        .widgetList<MoveraPageIcon>(find.byType(MoveraPageIcon))
        .where((i) => i.thin)
        .toList();
    expect(icons, hasLength(titles.length));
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
