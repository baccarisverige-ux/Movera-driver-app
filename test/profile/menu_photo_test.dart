// Owner 2026-11-29: "Top left photo must be real photo when driver make the
// photo profile." The menu header avatar shows the driver's sign-up photo
// (the same loader and cache as Profile, one fetch), his initials when there
// is none, it is rejected or it is still loading.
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
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC',
);

int _fetches = 0;

DriverAccountSession _session(String photoStatus) =>
    DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient((request) async {
            if (request.url.path == '/api/v1/driver/documents/doc-photo/file') {
              _fetches++;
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
        'accountStatus': 'active',
        'firstName': 'Förnamn',
        'lastName': 'Efternamn',
        'version': 1,
        'country': 'SE',
        'email': 'namn@example.test',
        'documents': [
          {
            'documentId': 'doc-photo',
            'type': 'profile_photo',
            'status': photoStatus,
          },
        ],
      }),
    );

void main() {
  late DriverRuntimeConfig previous;

  setUp(() {
    _fetches = 0;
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
    await tester.binding.setSurfaceSize(const Size(393, 852));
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
            child: const Scaffold(body: DriverSideMenu(isOnline: true)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  testWidgets('a sign-up photo: the menu header shows it, not initials', (
    tester,
  ) async {
    await pump(tester, _session('approved'));
    await settle(tester);
    final photo = find.byKey(const ValueKey('menu-profile-photo'));
    expect(photo, findsOneWidget);
    expect(
      ((tester.widget<Container>(photo).decoration! as BoxDecoration)
                  .image!
                  .image
              as MemoryImage)
          .bytes,
      _png,
    );
    expect(find.byKey(const ValueKey('menu-profile-initials')), findsNothing);
  });

  testWidgets('a rejected photo: the initials', (tester) async {
    await pump(tester, _session('rejected'));
    await settle(tester);
    expect(find.byKey(const ValueKey('menu-profile-photo')), findsNothing);
    expect(find.byKey(const ValueKey('menu-profile-initials')), findsOneWidget);
    expect(find.text('FE'), findsOneWidget);
    expect(_fetches, 0);
  });

  testWidgets('the photo is read once for menu and Profile (shared cache)', (
    tester,
  ) async {
    final account = _session('approved');
    await pump(tester, account);
    await settle(tester);
    await account.repository.profilePhotoBytes(account.account);
    await account.repository.profilePhotoBytes(account.account);
    expect(_fetches, 1);
  });
}
