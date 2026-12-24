// Profile, driver new design (P3): the picture test at 393 x 852, English,
// put beside the approved picture wprof1.png in the report. Example data
// only (example.test); the real fonts of the app (Inter).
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
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

DriverAccountSession _session() =>
    DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient((_) async => http.Response('{}', 404)),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    )..replace(
      DriverAccount.fromJson({
        'driverId': 'd1',
        'accountStatus': 'active',
        'firstName': 'Alex',
        'lastName': 'Example',
        'version': 1,
        'country': 'SE',
        'email': 'alex@example.test',
        'emailVerified': true,
      }),
    );

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      if (File(f).existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }

  await load(MoveraPageText.family, [
    for (final w in [400, 500, 600]) 'assets/fonts/inter/Inter-$w.ttf',
  ]);
  // Test only: a fallback with the star (phones have one).
  await load('DejaVu', ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']);
}

void main() {
  late DriverRuntimeConfig previous;

  setUpAll(_loadFonts);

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

  testWidgets('Profile 393 x 852 en, beside wprof1.png', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          // Test only: the initials have no font of their own (the phone's).
          theme: ThemeData(
            fontFamily: MoveraPageText.family,
            fontFamilyFallback: const ['DejaVu'],
          ),
          home: DriverRuntimeScope(
            session: controller,
            homeBuilder: () => const SizedBox(),
            account: _session(),
            child: const DriverProfile(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(DriverProfile),
      matchesGoldenFile('goldens/profile_393x852_en.png'),
    );
  });
}
