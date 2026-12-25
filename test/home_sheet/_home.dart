// The real Home with a signed-in driver, for the Home sheet's look tests.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/movera_scroll_behavior.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';

/// Opt-in pictures: `HOME_SHEET_SHOTS=<dir> flutter test test/home_sheet`.
final String? shotsDir = Platform.environment['HOME_SHEET_SHOTS'];

const iPhone = Size(393, 852);
const smallPhone = Size(320, 568);
const _picture = ValueKey('home-sheet-picture');

/// One reminder of every kind of the contract, and one no app knows.
const everyKind = <Map<String, dynamic>>[
  {
    'kind': 'document_needed',
    'level': 'blocks_online',
    'documentType': 'national_id',
    'fix': {'target': 'document', 'documentType': 'national_id'},
  },
  {
    'kind': 'document_rejected',
    'level': 'blocks_online',
    'documentType': 'profile_photo',
    'reviewNote': 'The photo is too dark.',
    'fix': {'target': 'document', 'documentType': 'profile_photo'},
  },
  {
    'kind': 'document_expired',
    'level': 'blocks_online',
    'documentType': 'driving_license',
    'fix': {'target': 'document', 'documentType': 'driving_license'},
  },
  {
    'kind': 'document_expired',
    'level': 'blocks_online',
    'documentType': 'taxi_driver_license',
    'renewalStatus': 'in_review',
  },
  {
    'kind': 'vehicle_photos_needed',
    'level': 'blocks_online',
    'scope': 'vehicle',
    'vehicleId': 'veh_1',
    'fix': {'target': 'document', 'documentType': 'vehicle_photo_front'},
  },
  {
    'kind': 'email_not_verified',
    'level': 'blocks_online',
    'fix': {'target': 'verify_email'},
  },
  {
    'kind': 'no_fleet',
    'level': 'blocks_online',
    'fix': {'target': 'join_fleet'},
    'actions': [
      {'target': 'join_fleet'},
      {'target': 'start_company'},
    ],
  },
  {
    'kind': 'fleet_no_car',
    'level': 'blocks_online',
    'fix': {'target': 'fleet_vehicles'},
  },
  {'kind': 'fleet_not_approved', 'level': 'blocks_online'},
  {
    'kind': 'fleet_no_approved_car',
    'level': 'blocks_online',
    'fix': {'target': 'fleet_vehicles'},
  },
  {
    'kind': 'no_vehicle',
    'level': 'blocks_online',
    'fix': {'target': 'pick_vehicle'},
  },
  {'kind': 'account_not_active', 'level': 'blocks_online'},
  {
    'kind': 'document_expiring',
    'level': 'due_soon',
    'documentType': 'taxi_traffic_permit',
    'daysLeft': 12,
    'fix': {'target': 'document', 'documentType': 'taxi_traffic_permit'},
  },
  {
    'kind': 'document_expiring',
    'level': 'due_soon',
    'documentType': 'insurance',
    'daysLeft': 1,
    'renewalStatus': 'rejected',
    'reviewNote': 'Wrong car.',
    'fix': {'target': 'document', 'documentType': 'insurance'},
  },
  {
    'kind': 'owes_movera_over_limit',
    'level': 'due_soon',
    'owed': {'amountMinor': 52000, 'currency': 'SEK'},
    'limit': {'amountMinor': 50000, 'currency': 'SEK'},
  },
  {
    'kind': 'fleet_invitation',
    'level': 'waiting',
    'fleetName': 'Exempel Taxi AB',
    'invitationId': 'inv_1',
    'actions': [
      {'target': 'accept_invitation', 'invitationId': 'inv_1'},
      {'target': 'decline_invitation', 'invitationId': 'inv_1'},
    ],
  },
  {
    'kind': 'document_in_review',
    'level': 'waiting',
    'documentType': 'insurance',
  },
  {
    'kind': 'info_session_waiting',
    'level': 'waiting',
    'documentType': 'info_session',
    'fix': {'target': 'info_session'},
  },
  {
    'kind': 'info_session_checking',
    'level': 'waiting',
    'documentType': 'info_session',
  },
  {'kind': 'admin_check_waiting', 'level': 'waiting', 'documentType': 'terms'},
  {'kind': 'a_kind_from_tomorrow', 'level': 'due_soon'},
];

/// The new driver of the approved picture.
final newDriver = <Map<String, dynamic>>[
  {
    'kind': 'email_not_verified',
    'level': 'blocks_online',
    'fix': {'target': 'verify_email'},
  },
  for (final type in ['national_id', 'driving_license', 'taxi_driver_license'])
    {
      'kind': 'document_needed',
      'level': 'blocks_online',
      'documentType': type,
      'fix': {'target': 'document'},
    },
  {
    'kind': 'document_rejected',
    'level': 'blocks_online',
    'documentType': 'profile_photo',
    'fix': {'target': 'document', 'documentType': 'profile_photo'},
  },
  {
    'kind': 'document_in_review',
    'level': 'waiting',
    'documentType': 'insurance',
  },
];

const email = <Map<String, dynamic>>[
  {
    'kind': 'email_not_verified',
    'level': 'due_soon',
    'fix': {'target': 'verify_email'},
  },
];

class _Gps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// Real fonts, so a picture reads as on a phone.
Future<void> _loadFonts() async {
  Future<void> load(String family, Iterable<File> files) async {
    final loader = FontLoader(family);
    for (final file in files.where((f) => f.existsSync())) {
      loader.addFont(file.readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }

  await load('Urbanist', [
    for (final weight in [500, 600, 800])
      File('assets/fonts/urbanist/Urbanist-$weight.ttf'),
  ]);
  await load('Inter', [
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      File('/usr/share/fonts/opentype/inter/Inter-$weight.otf'),
  ]);
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await load('MaterialIcons', [
    File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
  ]);
}

Future<void> frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

PanelController panel(WidgetTester tester) =>
    tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel)).controller!;

/// Home with [reminders]; [hold] is an account Movera has not approved.
Future<DriverSessionController> pumpHome(
  WidgetTester tester, {
  List<Map<String, dynamic>> reminders = const [],
  bool hold = false,
  bool awaitsFleet = false,
  int invitations = 0,
  String language = 'sv',
  Size size = iPhone,
  double text = 1,
  DriverLocationRepository? location,
}) async {
  if (shotsDir != null) await tester.runAsync(_loadFonts);
  SharedPreferences.setMockInitialValues({});
  IslandMessages.reset();
  final config = DriverRuntimeConfig.current;
  DriverRuntimeConfig.current = const DriverRuntimeConfig(
    simulatedArrival: false,
    externalRouting: false,
    skipAccountActivation: false,
    liveMapTicker: false,
    reservationPopup: false,
    islandHint: false,
    radarSound: false,
    authRequired: true,
  );
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() {
    GoogleMapsFlutterPlatform.instance = maps;
    DriverRuntimeConfig.current = config;
    DriverRemindersStore.instance.clear();
    DriverAppTexts.language = 'en';
  });
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  // The iPhone's status bar and home indicator.
  if (size == iPhone) {
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
  }
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.reset);

  final list = {'items': reminders};
  final client = MockClient(
    (request) async => http.Response(
      jsonEncode(
        request.url.path == DriverAccountRepository.remindersPath
            ? list
            : <String, dynamic>{},
      ),
      200,
      headers: {'content-type': 'application/json'},
    ),
  );
  final account =
      DriverAccountSession(
        repository: DriverAccountRepository(
          ApiClient(
            client: client,
            baseUri: Uri.parse('https://api.test.movera.invalid'),
            tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
          ),
        ),
      )..replace(
        DriverAccount.fromJson({
          'driverId': 'd1',
          'accountStatus': hold ? 'pending' : 'active',
          'firstName': 'Driver',
          'version': 3,
          'country': 'SE',
          'pendingFleetInvitations': invitations,
          'accountType': awaitsFleet ? 'driver' : 'fleet',
        }),
      );
  final session = DriverSessionController();
  DriverRemindersStore.instance.replace(DriverReminderList.fromJson(list));
  DriverAppTexts.language = language;
  await tester.pumpWidget(
    RepaintBoundary(
      key: _picture,
      child: LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            // As in the app (main.dart).
            scrollBehavior: const MoveraScrollBehavior(),
            theme: ThemeData.light(useMaterial3: true).copyWith(
              textTheme: shotsDir == null
                  ? null
                  : ThemeData.light().textTheme.apply(fontFamily: 'Inter'),
            ),
            home: DriverRuntimeScope(
              session: session,
              homeBuilder: () => const SizedBox(),
              account: account,
              child: DriverHome(
                accountPending: hold,
                sessionController: session,
                locationRepository: location ?? _Gps(),
                activeRideRepository: MemoryActiveRideRepository(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await frames(tester, 20);
  if (hold) {
    // The radar's tap says why he cannot go online: the hold sheet.
    tester
        .widget<GestureDetector>(
          find.byKey(const ValueKey<String>('trip-radar-touch-target')),
        )
        .onTap!
        .call();
    await frames(tester, 15);
  }
  return session;
}

/// Opens the sheet as a finger does, from its head.
Future<void> open(WidgetTester tester) async {
  final head = find.byKey(const ValueKey<String>('home-sheet-today'));
  if (panel(tester).panelPosition > 0.1) {
    await tester.fling(head, const Offset(0, -300), 1500);
  } else {
    panel(tester).open();
  }
  await frames(tester, 20);
}

/// Home's timers end before the test does.
Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await frames(tester, 50);
}

/// Writes the screen to [shotsDir], when asked for.
Future<void> shot(WidgetTester tester, String name) async {
  final dir = shotsDir;
  if (dir == null) return;
  // Pictures decode outside the test's clock.
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  debugDisableShadows = false;
  void repaint(RenderObject object) {
    object.markNeedsPaint();
    object.visitChildren(repaint);
  }

  repaint(tester.binding.rootElement!.renderObject!);
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_picture),
    );
    final image = await boundary.toImage(pixelRatio: 1206 / 393);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}
