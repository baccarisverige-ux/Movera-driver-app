import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/details_draft.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/signup/signup_checklist_screen.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:movera/presentation/driver/signup/signup_entry.dart';
import 'package:movera/presentation/driver/signup/signup_info_screen.dart';
import 'package:movera/presentation/driver/signup/signup_profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner 2026-12-22: a driver who is signed in can contact support from the
/// sign-up pages. With `SIGNUP_SUPPORT_SHOTS=dir` every page is also written
/// as a PNG (English, 390 x 844).
final String? _shots = Platform.environment['SIGNUP_SUPPORT_SHOTS'];

const _link = ValueKey('signup-contact-support');

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async =>
      throw StateError('no location in this test');
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

const _settings = OnboardingSettings(
  country: 'SE',
  driverDocuments: ['driving_license', 'taxi_driver_license'],
  fleetDocuments: ['company_registration', 'taxi_traffic_permit'],
);

/// A driver Movera has not approved yet.
const _profile = {
  'driverId': 'drv_1',
  'accountStatus': 'pending',
  'onlineStatus': 'offline',
  'firstName': '',
  'country': 'SE',
  'cityId': 'stockholm_lan',
  'zoneIds': <Object>[],
  'categoryIds': <Object>[],
  'documents': <Object>[],
  'version': 2,
};

void main() {
  late List<Map<String, dynamic>> posted;
  late LiveDriverServices live;
  late ApiClient api;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    posted = [];
    http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/support/topics')) {
        return json({'country': 'SE', 'topics': supportTopics});
      }
      if (path.endsWith('/support/tickets')) {
        if (request.method == 'GET') {
          return json({'items': <Object>[], 'nextCursor': null});
        }
        posted.add(jsonDecode(request.body) as Map<String, dynamic>);
        return json({'ticketId': 'tkt_1', 'status': 'open'}, 201);
      }
      if (path.endsWith('/driver/profile')) return json(_profile);
      return json({'code': 'not_found', 'message': 'x'}, 404);
    });
    final origin = Uri.parse('https://api.test.movera.se');
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    api = ApiClient(client: client, baseUri: origin, tokens: tokens);
    live = LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
  });
  tearDown(() => LiveDriverServices.instance = null);

  SignupFlow flow() =>
      SignupFlow(
          account: DriverAccountSession(
            repository: DriverAccountRepository(api),
          )..replace(DriverAccount.fromJson(_profile)),
          phone: '+46701234567',
          onHome: (_) {},
          draft: DetailsDraft(repository: SettingsRepository()),
          settingsLoader: (_) async => _settings,
        )
        ..data.country = 'SE'
        ..data.accountType = 'fleet';

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.runAsync(loadDeferredScreens);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Urbanist'),
          home: screen,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await live.dispose();
  }

  Future<void> toLink(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byKey(_link),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(_link));
    await settle(tester);
  }

  final pages = <String, Widget Function(SignupFlow flow)>{
    'signup-info-screen': (flow) => SignupInfoScreen(flow: flow),
    'signup-checklist-screen': (flow) => SignupChecklistScreen(flow: flow),
    'signup-profile-screen': (flow) => SignupProfileScreen(flow: flow),
    'signup-documents-screen': (flow) => SignupDocumentsScreen(flow: flow),
  };

  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets(
      '$name: "Contact support" opens Support and back returns here',
      (tester) async {
        await show(tester, page(flow()));
        await toLink(tester);
        expect(
          find.descendant(
            of: find.byKey(_link),
            matching: find.text('Contact support'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(_link));
        await settle(tester);
        expect(
          find.byKey(const ValueKey('live-support-inbox')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('live-ticket-new')), findsOneWidget);
        await tester.pageBack();
        await settle(tester);
        expect(find.byKey(ValueKey(name)), findsOneWidget);
        expect(find.byKey(const ValueKey('live-support-inbox')), findsNothing);
        await close(tester);
      },
    );
  }

  testWidgets('a driver who is not approved writes to Movera in the middle of '
      'the sign-up; what he typed is still there', (tester) async {
    final f = flow();
    await show(
      tester,
      SignupEntry(account: f.account, phone: f.phone, onHome: (_) {}, flow: f),
    );
    final first = find.byKey(const ValueKey('signup-firstName'));
    await tester.ensureVisible(first);
    await tester.enterText(first, 'Ana');
    await toLink(tester);
    await tester.tap(find.byKey(_link));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('live-ticket-new')));
    await settle(tester);
    // Movera asks first; the field comes after his choice.
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('live-ticket-choice-account')));
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    await tester.enterText(
      find.byKey(const ValueKey('live-ticket-message')),
      'I chose the wrong country',
    );
    await tester.tap(find.byKey(const ValueKey('live-ticket-send')));
    await settle(tester);
    expect(posted.single['text'], 'I chose the wrong country');
    // The conversation he opened by sending, then Support, then here.
    expect(find.byKey(const ValueKey('live-ticket-reply')), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await tester.pageBack();
    await settle(tester);
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: first, matching: find.byType(TextField)),
          )
          .controller!
          .text,
      'Ana',
    );
    await close(tester);
  });

  testWidgets('screenshots (SIGNUP_SUPPORT_SHOTS)', (tester) async {
    final dir = _shots;
    if (dir != null) {
      await tester.runAsync(() async {
        final urbanist = FontLoader('Urbanist');
        for (final weight in [500, 600, 800]) {
          urbanist.addFont(
            rootBundle.load('assets/fonts/urbanist/Urbanist-$weight.ttf'),
          );
        }
        await urbanist.load();
      });
      var number = 0;
      for (final MapEntry(key: name, value: page) in pages.entries) {
        number++;
        await tester.pumpWidget(const SizedBox());
        await show(tester, page(flow()));
        await toLink(tester);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$dir/$number-$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    }
    await close(tester);
  });
}
