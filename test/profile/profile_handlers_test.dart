import 'dart:async';

// Profile, driver new design (P3): the handlers do the same as before the
// new look. Each row opens the same page as today (seen in the route it
// pushes), Log out asks first, and nothing opens while a log out runs.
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
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/presentation/driver/account/contact_change_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/analytics/analytics.dart';
import 'package:movera/widgets/deferred_screen.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/profile/delete_account.dart';
import 'package:movera/presentation/driver/profile/legal_document.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/vehicles/vehicles.dart';
import 'package:movera/widgets/navigation_transition.dart';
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

class _Pushes extends NavigatorObserver {
  final pages = <Widget>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is RightToLeftTransition) pages.add(route.page);
  }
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

  testWidgets('every row opens the same page as before', (tester) async {
    await tester.binding.setSurfaceSize(const Size(393, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    final pushes = _Pushes();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          navigatorObservers: [pushes],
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

    final expected = <String, bool Function(Widget)>{
      tr.vehicles: (p) => p is DriverVehicles,
      tr.contactChangePhone: (p) =>
          p is ContactChangeScreen && p.kind == ContactKind.phone,
      tr.acctEmail: (p) =>
          p is ContactChangeScreen && p.kind == ContactKind.email,
      tr.myFleet: (p) => p is MyFleetScreen,
      tr.analytics: (p) => p is Analytics,
      tr.myBank: (p) => p is MyBank,
      tr.documents: (p) => p is DeferredScreen,
      tr.privacyPolicyTitle: (p) => identical(p, LegalDocumentScreen.privacy),
      tr.termsOfService: (p) => identical(p, LegalDocumentScreen.terms),
      ptr.helpCenter: (p) => p is DeferredScreen,
      ptr.acctDeleteTitle: (p) => p is DeleteAccountScreen,
    };
    for (final MapEntry(key: title, value: isPage) in expected.entries) {
      final before = pushes.pages.length;
      await tester.tap(find.text(title));
      await tester.pump();
      expect(pushes.pages.length, before + 1, reason: '$title opens a page');
      expect(isPage(pushes.pages.last), isTrue, reason: '$title page');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    }

    // Log out asks first, and opens no page.
    final before = pushes.pages.length;
    await tester.tap(find.text(tr.logOut));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(ptr.logOutQ), findsOneWidget);
    expect(pushes.pages.length, before);
  });
  testWidgets('back leaves Profile; while a log out runs back and X stay', (
    tester,
  ) async {
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    final pending = Completer<void>();
    await tester.pumpWidget(
      DriverRuntimeScope(
        session: controller,
        homeBuilder: () => const SizedBox(),
        logout: () => pending.future,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const DriverProfile()),
              ),
              child: const Text('Open profile'),
            ),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('Open profile'));
      await tester.pumpAndSettle();
      expect(find.byType(DriverProfile), findsOneWidget);
    }

    await open();
    await tester.tap(find.byTooltip(tr.back));
    await tester.pumpAndSettle();
    expect(find.byType(DriverProfile), findsNothing);

    await open();
    await tester.scrollUntilVisible(
      find.text(tr.logOut),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(tr.logOut));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, tr.logOut));
    await tester.pumpAndSettle();
    for (final tip in [tr.back, tr.close]) {
      await tester.tap(find.byTooltip(tip));
      await tester.pumpAndSettle();
      expect(find.byType(DriverProfile), findsOneWidget, reason: tip);
    }
    pending.complete();
    await tester.pumpAndSettle();
  });
}
