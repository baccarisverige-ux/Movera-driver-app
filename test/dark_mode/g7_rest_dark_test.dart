import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/content/driver_content.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/airport_queue/airport_queue_card.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens_io.dart';
import 'package:movera/presentation/driver/cleaning%20fee/cleaning_fee_page.dart';
import 'package:movera/presentation/driver/content/content_card.dart';
import 'package:movera/presentation/driver/content/driver_content_gate.dart';
import 'package:movera/presentation/driver/content/min_version_screen.dart';
import 'package:movera/presentation/driver/content/stale_position_banner.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/presentation/driver/home/components/app_update_sheet.dart';
import 'package:movera/presentation/driver/home/components/destination_island.dart';
import 'package:movera/presentation/driver/home/components/driver_suspended_sheet.dart';
import 'package:movera/presentation/driver/home/components/event_details_sheet.dart';
import 'package:movera/presentation/driver/home/components/trip_problem_sheet.dart';
import 'package:movera/presentation/driver/my%20queue%20position/components/in_airport_queue.dart';
import 'package:movera/presentation/driver/my%20queue%20position/my_queue_pos.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/overlays/trip_status_banner.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/presentation/driver/profile/delete_account.dart';
import 'package:movera/presentation/driver/profile/legal_document.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail_legacy.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/settings/trip_settings.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../auth/biometric_sign_in_v0_18_189_test.dart' show World;
import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';
import 'g7_pages.dart';

/// Dark mode G7: the rest of the app (Profile, My profile, delete account,
/// the legal pages, Notifications, App settings and its pages, shared
/// dialogs and sheets) follows the mode: in dark no page keeps a light
/// ground, and every text reads (4.5:1, icons 3:1). Light is today exactly:
/// a text below 4.5:1 today is allowed only when written in [_lightToday].
/// Pictures for the owner when DARK_SHOTS is set (never in CI).
void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  final light = moveraLightTheme();
  final dark = moveraDarkTheme();

  setUpAll(() async {
    await loadDesignFonts();
    // Words in the default font get real letters (Inter), not the test
    // font's solid blocks, so the light share counts what a phone shows.
    final roboto = FontLoader('Roboto');
    for (final w in ['400', '500', '600']) {
      roboto.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await roboto.load();
    // The cleaning fee page writes in Urbanist (an app font).
    final urbanist = FontLoader('Urbanist');
    for (final w in ['500', '600', '800']) {
      urbanist.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/urbanist/Urbanist-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await urbanist.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  _webShell();

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<GlobalKey> pump(WidgetTester t, Widget page, ThemeMode mode) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: light,
          darkTheme: dark,
          themeMode: mode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: const EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await settle(t);
    return key;
  }

  /// The share of the screen that is light (luminance above .5): a page
  /// left light in dark mode shows up here even when its texts read.
  Future<void> shot(WidgetTester t, GlobalKey key, String name) async {
    if (shots == null) return;
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  /// [name] in both modes; [open] brings up what is checked (a sheet, say)
  /// after the page is pumped.
  Future<void> expectBothModes(
    WidgetTester t,
    String name,
    Widget Function() page, {
    Future<void> Function(WidgetTester t)? open,
  }) async {
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.dark, ThemeMode.light]) {
      final key = await pump(t, page(), mode);
      if (open != null) {
        await open(t);
        await settle(t);
      }
      await shot(t, key, '$name-${mode.name}');
      issues.addAll(
        await contrastIssuesOnScreen(t, key, mode: mode, onTopOnly: true),
      );
      if (mode == ThemeMode.dark) {
        final share = await lightShareOnScreen(t, key);
        expect(
          share,
          lessThanOrEqualTo(_lightAllowed[name] ?? .02),
          reason:
              '$name: ${(share * 100).toStringAsFixed(1)} % of the dark '
              'screen is light',
        );
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    }
    if (Platform.environment['DARK_DUMP'] != null) {
      for (final i in issues) {
        // ignore: avoid_print
        print('DUMP $name $i');
      }
    }
    final unexpected = [
      for (final i in issues)
        if (!_allowed(name, i)) i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  Widget profile() {
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      authRequired: true,
    );
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    return DriverRuntimeScope(
      session: controller,
      homeBuilder: () => const SizedBox(),
      account: profileSession(),
      child: const DriverProfile(),
    );
  }

  group('', () {
    late DriverRuntimeConfig before;
    setUp(() => before = DriverRuntimeConfig.current);
    tearDown(() => DriverRuntimeConfig.current = before);

    testWidgets('Profile', (t) async {
      await expectBothModes(t, 'g7-profile', profile);
    });
  });

  testWidgets('My profile', (t) async {
    await expectBothModes(
      t,
      'g7-my-profile',
      () => MyPublicProfileScreen(api: PublicProfileFake()),
    );
  });

  testWidgets('Delete account', (t) async {
    await expectBothModes(
      t,
      'g7-delete-account',
      () => DeleteAccountScreen(
        account: deleteSession(),
        onDeleted: (_) async {},
      ),
    );
  });

  testWidgets('Terms of use', (t) async {
    final legal = (await t.runAsync(legalTexts))!;
    await expectBothModes(
      t,
      'g7-terms',
      () => LegalDocumentScreen(kind: LegalKind.terms, legal: legal),
    );
  });

  testWidgets('Notifications', (t) async {
    final server = noticeServer();
    await expectBothModes(
      t,
      'g7-notifications',
      () => ServerNotificationsScreen(account: server.session()),
    );
  });

  testWidgets('App settings', (t) async {
    await expectBothModes(t, 'g7-settings', () => const Settings());
  });

  testWidgets('Sound & voice, Trip settings, Accessibility', (t) async {
    await expectBothModes(t, 'g7-sound', () => const SoundAndVoice());
    await expectBothModes(t, 'g7-trip-settings', () => const TripSettings());
    await expectBothModes(t, 'g7-accessibility', () => const Accessibility());
  });

  testWidgets('App settings: the biometric switch row', (t) async {
    final w = World();
    w.prefs.values['movera_bio_country_on'] = '1';
    await expectBothModes(
      t,
      'g7-biometric-row',
      () => Scaffold(body: BiometricSettingRow(service: w.bio)),
    );
  });

  testWidgets('the map that cannot load says so, readable in both modes', (
    t,
  ) async {
    final probe = CustomGoogleMap.mapsReadyProbe;
    final request = CustomGoogleMap.requestMaps;
    CustomGoogleMap.mapsReadyProbe = () => false;
    CustomGoogleMap.requestMaps = () {};
    addTearDown(() {
      CustomGoogleMap.mapsReadyProbe = probe;
      CustomGoogleMap.requestMaps = request;
    });
    await expectBothModes(
      t,
      'g7-map-unavailable',
      () => const Scaffold(body: CustomGoogleMap(cloudMapId: '')),
      open: (t) async {
        await t.pump(
          CustomGoogleMap.mapsUnavailableAfter + const Duration(seconds: 1),
        );
        expect(find.byKey(const ValueKey('map-unavailable')), findsOneWidget);
      },
    );
  });

  testWidgets('a snack bar: the same as today in both modes', (t) async {
    Widget page() => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Saved on this phone')),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await expectBothModes(
      t,
      'g7-snack-bar',
      page,
      open: (t) => t.tap(find.text('open')),
    );
    // Light: Material's own snack bar, as today. Dark: the same colours.
    final today = light.colorScheme;
    expect(light.snackBarTheme.backgroundColor, isNull);
    expect(dark.snackBarTheme.backgroundColor, today.inverseSurface);
    expect(dark.snackBarTheme.contentTextStyle?.color, today.onInverseSurface);
    expect(dark.snackBarTheme.actionTextColor, today.inversePrimary);
  });

  testWidgets('a Movera dialog (showMoveraConfirm)', (t) async {
    Widget opener() => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () {
              showMoveraConfirm(
                context,
                title: 'Go offline?',
                body: 'You stop getting ride requests until you go online.',
                cancel: 'Stay online',
                confirm: 'Go offline',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await expectBothModes(
      t,
      'g7-dialog',
      opener,
      open: (t) => t.tap(find.text('open')),
    );
  });

  testWidgets('the demo trip page (offline) with a Ride check', (t) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    final at = DateTime(2026, 12, 14, 12, 22);
    await t.runAsync(poppinsFromInter);
    await expectBothModes(
      t,
      'g7-demo-trip',
      () => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => LegacyRideHistoryDetail(
          record: const TripHistoryRecord(
            tripId: 'demo-trip',
            riderName: 'Anna',
            whenLabel: '14/12/2026, 12:05',
            pickup: 'Storgatan 1, Södertälje',
            dropoff: 'Stationsvägen 2, Södertälje',
            fare: '150,00 kr',
            category: 'Comfort',
            paymentMethod: 'Cash',
            cashCollected: '250,00 kr',
            owedToMovera: '90,00 kr',
          ),
          loadRideChecks: (_) async => [
            RideCheckRecord(
              id: 'RC-1',
              tripId: 'demo-trip',
              trigger: RideCheckTrigger.longStop,
              reason: 'Long stop',
              openedAt: at,
              answers: [
                RideCheckAnswer(
                  question: RideCheckAnswer.first,
                  answer: 'OK',
                  at: at,
                ),
              ],
              answeredAt: at,
            ),
          ],
          loadPath: (_) async => null,
          loadTip: (_) async => null,
        ),
      ),
    );
  });

  testWidgets('the waybill stays the white paper in dark (list only)', (
    t,
  ) async {
    final record = WaybillRecord(
      tripId: 'trip-paper',
      statusLabel: WaybillRecord.completed,
      issuedAt: DateTime(2026, 12, 24, 8, 34),
      fare: '195,20 kr',
      service: 'Comfort',
      riderName: 'Anna',
      pickup: 'Klockarvägen 37, Södertälje',
      dropoff: 'Centralvägen 4, Salem',
      source: WaybillRecord.assignedByMoveraSource,
      driverName: 'Ali',
      vehicle: 'Volvo XC60',
      licensePlate: 'ABC 123',
      passengerCapacity: 4,
    );
    await pump(
      t,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMoveraWaybillSheet(context, record),
            child: const Text('open'),
          ),
        ),
      ),
      ThemeMode.dark,
    );
    await t.tap(find.text('open'));
    await settle(t);
    final paper = t.widget<Material>(
      find.byKey(const ValueKey<String>('waybill-trip-paper')),
    );
    expect(paper.color, Colors.white);
  });

  testWidgets('Cleaning fee: the form', (t) async {
    final now = DateTime(2026, 12, 23, 14, 20);
    await expectBothModes(
      t,
      'g7-cleaning-fee',
      () => CleaningFeePage(
        tripId: 'trip-1',
        rideEndedAt: DateTime(2026, 12, 23, 13, 52),
        riderFirstName: 'Anna',
        service: FakeCleaningClaimService(now: () => now),
        now: () => now,
      ),
    );
  });

  final item = DriverContentItem.tryParse(const {
    'version': 3,
    'slot': 'legal',
    'title': 'Terms 2027',
    'text': {'en': 'Hello driver. These are the new terms.'},
  })!;
  for (final (name, page) in <(String, Widget Function())>[
    (
      'g7-trip-status-banner',
      () => const Align(
        alignment: Alignment.topCenter,
        child: TripStatusBanner(
          title: 'Trip opening',
          subtitle: 'Your Match was won',
        ),
      ),
    ),
    (
      'g7-stale-position',
      () => StalePositionBanner(
        warning: StalePositionWarning(notifies: () => false)
          ..stale.value = true,
      ),
    ),
    (
      'g7-content-card',
      () => Padding(
        padding: const EdgeInsets.all(16),
        child: DriverContentCard(item: item),
      ),
    ),
    (
      'g7-min-version',
      () => Stack(
        children: [
          MinVersionScreen(
            onSos: () {},
            fallbackStore: 'https://example.com/store',
            openStore: (_) async => false,
          ),
        ],
      ),
    ),
    (
      'g7-update-required',
      () => Stack(children: [UpdateRequiredScreen(onSos: () {})]),
    ),
    (
      'g7-terms-accept',
      () => Stack(
        children: [
          TermsAcceptScreen(item: item, version: 3, accept: (_) async => true),
        ],
      ),
    ),
  ]) {
    testWidgets('content and overlays: $name', (t) async {
      await expectBothModes(t, name, () => Scaffold(body: page()));
    });
  }

  testWidgets('Safety toolkit: during a trip, SOS sent', (t) async {
    await expectBothModes(
      t,
      'g7-safety-toolkit',
      () => Align(
        alignment: Alignment.bottomCenter,
        child: SafetyToolKits(
          duringTrip: true,
          web: false,
          dialNumber: (_) async => true,
          launchEmergencyDial: () async => true,
          sendSosResult: () async =>
              const DriverSosResult(DriverSosOutcome.sent),
        ),
      ),
      open: (t) async {
        await t.tap(find.byKey(const ValueKey('safety-sos')));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.byKey(const ValueKey('safety-sos-send')));
        await t.pump(const Duration(milliseconds: 400));
      },
    );
  });

  testWidgets('Safety toolkit: the SOS question', (t) async {
    await expectBothModes(
      t,
      'g7-safety-sos-question',
      () => Align(
        alignment: Alignment.bottomCenter,
        child: SafetyToolKits(duringTrip: true, web: false),
      ),
      open: (t) async {
        await t.tap(find.byKey(const ValueKey('safety-sos')));
        await t.pump(const Duration(milliseconds: 400));
      },
    );
  });

  Widget opener(void Function(BuildContext context) open) => Scaffold(
    body: Builder(
      builder: (context) =>
          TextButton(onPressed: () => open(context), child: const Text('open')),
    ),
  );
  Future<void> tapOpen(WidgetTester t) async {
    await t.tap(find.text('open'));
    await t.pump(const Duration(milliseconds: 600));
  }

  testWidgets('Home: the driver suspended sheet', (t) async {
    await expectBothModes(
      t,
      'g7-suspended',
      () => Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: 600,
          child: DriverSuspendedSheet(
            onContactSupport: () {},
            onSignOut: () {},
          ),
        ),
      ),
    );
  });

  testWidgets('Home: the app update sheet', (t) async {
    await expectBothModes(
      t,
      'g7-app-update',
      () => Align(
        alignment: Alignment.bottomCenter,
        child: AppUpdateSheet(
          update: AppUpdateAdminConfig(
            enabled: true,
            latestVersion: '2.0.0',
            minimumVersion: '1.0.0',
            title: 'Update available',
            message: 'Install the latest version.',
            actionLabel: 'Update now',
            dismissLabel: 'Later',
            mandatory: false,
            updateUrl: 'https://example.com/app',
          ),
        ),
      ),
    );
  });

  testWidgets('Home: the trip problem sheet', (t) async {
    await expectBothModes(
      t,
      'g7-trip-problem',
      () => opener(
        (context) => showTripProblemSheet(
          context,
          title: 'The trip could not start',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () {},
        ),
      ),
      open: tapOpen,
    );
  });

  testWidgets('Home: the destination details sheet', (t) async {
    await expectBothModes(
      t,
      'g7-destination-details',
      () => opener(
        (context) => showDestinationDetailsSheet(
          context,
          place: 'Sergels torg',
          address: 'Sergels torg 1, Stockholm',
          summary: '2 trips toward it',
          until: 'Until 18:00',
          onShowRoute: () {},
          onTurnOff: () {},
        ),
      ),
      open: tapOpen,
    );
  });

  testWidgets('Home: the event details sheet', (t) async {
    await expectBothModes(
      t,
      'g7-event-details',
      () => Align(
        alignment: Alignment.bottomCenter,
        child: EventDetailsSheet(
          event: DriverEvent.tryParse({
            'eventId': 'evt_1',
            'name': 'Friends Arena',
            'location': {'lat': 59.3727, 'lng': 18.0003},
            'startsAt': '2026-11-07T17:00:00.000Z',
            'endsAt': '2026-11-07T21:00:00.000Z',
            'running': false,
            'title': 'Concert at Friends Arena',
            'description': 'About 50 000 visitors.',
            'pickupNote': 'Use the north gate, lane 3.',
            'language': 'en',
          })!,
          now: DateTime.utc(2026, 11, 7, 12),
        ),
      ),
    );
  });

  testWidgets('Destination mode: the picker with places', (t) async {
    await expectBothModes(
      t,
      'g7-destination',
      () => Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => DriverDestinationPicker.open(
                context,
                search: DestinationFake(),
              ),
              child: const Text('the page behind'),
            ),
          ),
        ),
      ),
      open: (t) async {
        await t.tap(find.text('the page behind'));
        await settle(t);
        await t.enterText(
          find.byKey(const ValueKey<String>('destination-search')),
          'Serg',
        );
        await t.pump(const Duration(milliseconds: 350));
        await settle(t);
      },
    );
  });

  for (final (name, page) in [
    ('g7-airport-queue-card', () => const AirportQueueCard(poll: false)),
    ('g7-in-airport-queue', () => const InAirportQueue()),
    ('g7-my-queue-position', () => const MyQueuePosition()),
  ]) {
    testWidgets('airport queue: $name', (t) async {
      await t.runAsync(poppinsFromInter);
      await expectBothModes(
        t,
        name,
        () => ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => Scaffold(
            body: SafeArea(
              child: Align(alignment: Alignment.topCenter, child: page()),
            ),
          ),
        ),
      );
    });
  }

  testWidgets('Ride completed (cash, ended early by the rider)', (t) async {
    final record = WaybillRecord(
      tripId: 'trip-dark',
      statusLabel: WaybillRecord.completed,
      issuedAt: DateTime(2026, 12, 24, 8, 34),
      fare: '195,20 kr',
      service: 'Comfort',
      riderName: 'Anna',
      pickup: 'Klockarvägen 37, Södertälje',
      dropoff: 'Centralvägen 4, Salem',
      source: WaybillRecord.assignedByMoveraSource,
      driverName: 'Ali',
      vehicle: 'Volvo XC60',
      licensePlate: 'ABC 123',
      passengerCapacity: 4,
      riderFare: '244,00 kr',
      paidByCash: true,
      paymentMethod: 'cash',
      commission: '48,80 kr',
      moveraKeepsNow: '48,80 kr',
    );
    await expectBothModes(t, 'g7-ride-completed', () {
      InMemoryWaybillRepository.instance
        ..reset()
        ..beginCurrent(record)
        ..completeCurrent()
        ..updateLast(record);
      final session = DriverSessionController(initialOnline: true);
      addTearDown(session.dispose);
      session.beginTrip(record.tripId);
      return DriverRideCompleted(
        tripId: record.tripId,
        sessionController: session,
        waybillRepository: InMemoryWaybillRepository.instance,
        paidByCash: true,
        paymentMethod: 'cash',
        receiptNumber: 'SE-2026-1042',
        cashCollected: '194,00 kr',
        onHelp: (_, _) async {},
        loadDetails: (_) async => const TripDetailsUseLegacy(),
      );
    });
  });

  testWidgets('Pay Movera (owed, link)', (t) async {
    await expectBothModes(
      t,
      'g7-pay-movera',
      () => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => PayMoveraScreen(
          load: () async => PayMovera.of({
            'enabled': true,
            'owedToMovera': {'amountMinor': 2384, 'currency': 'SEK'},
            'reference': 'drv_01ALI-202611',
            'payLink': 'https://pay.sumup.com/b2c/MOVERA1',
            'minAmount': {'amountMinor': 0, 'currency': 'SEK'},
          }),
          openLink: (_) async => true,
        ),
      ),
    );
  });

  testWidgets('Ride requests (the Radar list with two offers)', (t) async {
    SharedPreferences.setMockInitialValues({});
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await expectBothModes(
      t,
      'g7-ride-requests',
      () => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => RideRequests(
          dispatchRepository: RadarFake(),
          destinationModeActive: true,
          destinationAddress: 'Sergels torg 1',
          towardPickupTime: '14:30',
        ),
      ),
    );
  });

  testWidgets('Emergency contacts: the add sheet', (t) async {
    SosContactsSmsConfig.current = const SosContactsSmsConfig(
      on: true,
      connected: true,
    );
    addTearDown(() => SosContactsSmsConfig.current = null);
    await expectBothModes(
      t,
      'g7-contact-sheet',
      () => EmergencyContactsScreen(repository: TwoContacts()),
      open: (t) async {
        await t.tap(find.text('Add trusted contact').first);
        await t.pump(const Duration(milliseconds: 600));
      },
    );
  });

  testWidgets('Emergency contacts', (t) async {
    SosContactsSmsConfig.current = const SosContactsSmsConfig(
      on: true,
      connected: true,
    );
    addTearDown(() => SosContactsSmsConfig.current = null);
    await expectBothModes(
      t,
      'g7-emergency-contacts',
      () => EmergencyContactsScreen(repository: TwoContacts()),
    );
  });
}

void _webShell() {
  group('the web start (no white flash at night)', () {
    tearDown(DriverAppearance.resetForTest);

    test('the app remembers the look it shows for the next start', () {
      final looks = <String>[];
      DriverAppearance.enabledForTest = true;
      DriverAppearance.bootGround = looks.add;
      DriverAppearance.mode.value = AppearanceMode.dark;
      DriverAppearance.refresh();
      DriverAppearance.mode.value = AppearanceMode.light;
      DriverAppearance.refresh();
      DriverAppearance.mode.value = AppearanceMode.auto;
      // TestFlight 123: no position at all, the phone's clock (PROPOSAL,
      // dark 18:00 to 07:00), no longer the phone's own setting.
      DriverAppearance.refresh(now: DateTime(2026, 12, 30, 20));
      expect(looks, ['dark', 'light', 'dark']);
    });

    test('flag off: always light, also for the loading page', () {
      final looks = <String>[];
      DriverAppearance.enabledForTest = false;
      DriverAppearance.bootGround = looks.add;
      DriverAppearance.mode.value = AppearanceMode.dark;
      DriverAppearance.refresh();
      expect(looks, ['light']);
    });

    test('index.html reads it before the loading page paints', () {
      final page = File('web/index.html').readAsStringSync();
      final read = page.indexOf("localStorage.getItem('movera.bootGround')");
      final boot = page.indexOf('<div id="movera-boot"');
      expect(read, isNonNegative);
      expect(read, lessThan(boot));
      expect(page, contains('html.movera-dark #movera-boot'));
      expect(page, contains("prefers-color-scheme: dark"));
      // Light as today: the beige page and boot screen are unchanged.
      expect(page, contains('background: #eef1e8;'));
    });
  });
}

/// DARK: how much of a screen may stay light, and why (default 2 %).
const _lightAllowed = <String, double>{
  // SOUND-VOICE (mockup 1 approved 30 Dec): every row built: six kit
  // switches with their white knob, the slider knob and the white titles,
  // 2.8 % (the Preferences page has the same six knobs).
  'g7-sound': .03,
  // The two brand blue Match bars (named exception) and the white route
  // dashes of the cards: 2.0 % of the screen. The seam between offers is
  // dark now (offerListLine, owner 30 Dec).
  'g7-ride-requests': .025,
  // The ink buttons turn light with dark words in dark (PROPOSAL, as the
  // dialogs): Update now, Try again, Turn off destination. The update
  // sheet's heavy words fall back to the test font's blocks.
  'g7-app-update': .075,
  'g7-trip-problem': .06,
  'g7-destination-details': .06,
  // The event's blue "Drive there" and its picture tile.
  'g7-event-details': .03,
  // The ink Update button turns light with dark words in dark (PROPOSAL,
  // as the dialogs' main button): one wide button, about 6 %.
  'g7-min-version': .07,
  'g7-update-required': .07,
  // The kit's switches keep their white knob in both modes (as on every
  // kit page since G1): two switches, 2.1 % of the screen.
  'g7-my-profile': .025,
  // Dark dialogs: the main button turns light with dark words (PROPOSAL),
  // so it still stands out on the dark box: 2.9 % of the screen.
  'g7-dialog': .035,
};

/// LIGHT, below 4.5:1 today (icons 3:1). Kept: light as it is today; owner
/// decides. 'picture: text' -> (ratio today, colours).
const _destQuiet = "Destination's grey #737984 on white (approved picture)";

const _oldGrey = "the old palette's subtitle grey #909090 on white";

const _slateGrey = "the safety sheet's grey #7D898F on white";

const _updateGrey = "the update sheet's grey #7D898F on #F9FBFA";

const _lightToday = <String, (double, String)>{
  'g7-app-update: Install the latest version.': (3.46, _updateGrey),
  'g7-app-update: Installed: dev': (3.46, _updateGrey),
  'g7-app-update: Version 2.0.0': (4.39, 'green #19865C on #F9FBFA'),
  'g7-event-details: Pickup': (4.38, 'the label grey #737984 on white'),
  'g7-safety-toolkit: SOS': (4.28, 'white on the Ride Check red E5372A'),
  'g7-safety-toolkit: Calls 112 and alerts Movera': (
    3.82,
    'white 92 % on the Ride Check red E5372A',
  ),
  'g7-safety-toolkit: On': (4.03, 'green #19865C on its pale pill #E7F4EE'),
  'g7-safety-toolkit: *': (3.59, _slateGrey),
  'g7-safety-sos-question: *': (3.59, _slateGrey),
  'g7-trip-status-banner: Your Match was won': (
    3.52,
    "the banner's grey #7D898F on #FCFDFC",
  ),
  'g7-cleaning-fee: 0': (2.80, "the slider scale's grey #9A9AA0 on white"),
  'g7-cleaning-fee: 2 000,00 kr': (
    2.80,
    "the slider scale's grey #9A9AA0 on white",
  ),
  'g7-cleaning-fee: Send': (
    1.41,
    'white on the grey #D9D9DE of a Send that cannot be pressed yet',
  ),
  'g7-cleaning-fee: Today 13:52 · Ride with Anna': (
    3.43,
    'the faint grey #8A8A90 on white',
  ),
  'g7-ride-requests: Comfort': (
    1.0,
    'white on the dark grey tag: the check reads the white card around it',
  ),
  'g7-ride-completed: Anna · 08:34': (
    4.26,
    'Ride completed grey #6F737B on the grey page',
  ),
  'g7-ride-completed: Comfort': (
    1.0,
    'white on the dark grey chip: the check reads the white band around it',
  ),
  'g7-my-queue-position: About 15–30 min wait': (3.19, _oldGrey),
  'g7-my-queue-position: Category': (3.19, _oldGrey),
  'g7-my-queue-position: Ranks': (3.19, _oldGrey),
  'g7-my-queue-position: Queue unavailable — preview': (
    2.55,
    'CustomButton disabled grey #8A9297 on #E4E7E9 (a button that cannot be '
        'pressed)',
  ),
  'g7-in-airport-queue: Sample: 10 drivers ahead': (
    3.19,
    "the old palette's subtitle grey #909090 on white",
  ),
  'g7-in-airport-queue: view sample details': (
    3.52,
    'the queue link blue #0088FF on white',
  ),
  'g7-destination: Choose one address': (4.38, _destQuiet),
  'g7-destination: 111 57 Stockholm': (4.38, _destQuiet),
  'g7-destination: Results': (3.85, "the picture's grey #737984 on #EFF0F5"),
  'g7-destination: 2 found': (3.85, "the picture's grey #737984 on #EFF0F5"),
  'g7-demo-trip: Cash collected': (
    3.19,
    "the old demo trip page's grey #909090 on white",
  ),
  'g7-demo-trip: Payment Method': (
    3.19,
    "the old demo trip page's grey #909090 on white",
  ),
  'g7-demo-trip: Ride Type': (
    3.19,
    "the old demo trip page's grey #909090 on white",
  ),
  'g7-demo-trip: Tip': (3.19, "the old demo trip page's grey #909090 on white"),
  'g7-demo-trip: You owe Movera': (
    3.19,
    "the old demo trip page's grey #909090 on white",
  ),
  'g7-demo-trip: Your earnings': (
    3.19,
    "the old demo trip page's grey #909090 on white",
  ),
  'g7-demo-trip: Comfort': (
    3.72,
    "the old demo trip page's grey #7C868D on white",
  ),
  'g7-demo-trip: Pickup from': (
    2.52,
    "the old demo trip page's grey #A3A3A3 on white",
  ),
  'g7-demo-trip: Drop off location': (
    2.52,
    "the old demo trip page's grey #A3A3A3 on white",
  ),
  'g7-demo-trip: Settled in your next payout': (
    3.59,
    "the old demo trip page's grey #7D898F on white",
  ),
  'g7-accessibility: The screen flashes when a request arrives.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-accessibility: The phone vibrates when a request arrives.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-my-profile: Pick up to 6.': (4.19, 'kit textSecond #777C86 on white'),
  'g7-my-profile: Svenska': (3.39, 'white on the brand blue #058CFF chip'),
  'g7-my-profile: English': (3.39, 'white on the brand blue #058CFF chip'),
  'g7-my-profile: العربية': (3.39, 'white on the brand blue #058CFF chip'),
  'g7-emergency-contacts: Emergency': (4.19, 'kit textSecond #777C86 on white'),
  'g7-emergency-contacts: Family · 0700000001': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-emergency-contacts: Family · 0700000002': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-notifications: 2 h ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: 20 min ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: 3 days ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: 5 min ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: Yesterday': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: Example Fleet invited you to drive for them.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-notifications: Your driving licence is approved.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-profile: Mercedes-Benz E 220 · ABC 123': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-settings: EN · English': (4.19, 'kit textSecond #777C86 on white'),
  'g7-settings: Unavailable in demo': (4.19, 'kit textSecond #777C86 on white'),
  'g7-sound: Reads new chat messages aloud': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-profile: Active': (3.63, 'Profile card status green #2F8F55 on #F1F2F7'),
  // The white count on the red #E8493F badge (3.9:1 there); the check reads
  // the white chip around the 16 pt badge.
  'g7-notifications: 2': (1.0, 'Messages badge, white on red #E8493F'),
};

/// DARK, named exceptions only. 'picture: text' -> why.
const _darkExceptions = <String, String>{
  // The Fable's named exception: white on the brand blue kit button. The
  // chosen languages are brand blue chips with white words (3.39:1).
  'g7-my-profile: Svenska': 'white on brand blue',
  'g7-my-profile: English': 'white on brand blue',
  'g7-my-profile: العربية': 'white on brand blue',
  // Rule: the SOS red is fixed, the same in both modes (CB424B, 3.86:1 on
  // the dark ground).
  'g7-min-version: SOS': 'SOS red fixed in both modes',
  // The SOS row in the Ride Check red E5372A with white words: fixed, the
  // same in both modes (the rule).
  'g7-safety-toolkit: SOS': 'Ride Check red fixed in both modes',
  'g7-safety-toolkit: Calls 112 and alerts Movera':
      'Ride Check red fixed in both modes',

  'g7-update-required: SOS': 'SOS red fixed in both modes',
};

bool _allowed(String name, ContrastIssue i) {
  // The same two kit-wide rules as g7_screens_dark_test.dart.
  if (i.mode == ThemeMode.light &&
      i.ink == const Color(0xFF777C86) &&
      i.under == const Color(0xFFFFFFFF) &&
      i.ratio >= 4.18) {
    return true;
  }
  if (i.ink == const Color(0xFFFFFFFF) &&
      i.under == const Color(0xFF058CFF) &&
      i.ratio >= 3.38) {
    return true;
  }
  // The Radar's Match bar 0099FF: G2's named brand-blue exception
  // (g2_offer_dark_test.dart, _brandBlue), 3.00:1 in both modes.
  if (i.text == 'Match' &&
      i.ink == const Color(0xFFFFFFFF) &&
      i.under == const Color(0xFF0099FF) &&
      i.ratio >= 2.99) {
    return true;
  }
  final key = '$name: ${i.text}';
  if (i.mode == ThemeMode.dark) return _darkExceptions.containsKey(key);
  // A key with * stands for any words on that page (long sentences).
  final today =
      _lightToday[key] ??
      [
        for (final e in _lightToday.entries)
          if (e.key.contains('*') &&
              RegExp(
                '^${e.key.split('*').map(RegExp.escape).join('.*')}\$',
              ).hasMatch(key))
            e.value,
      ].firstOrNull;
  return today != null && i.ratio >= today.$1 - .01;
}
