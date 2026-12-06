import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '_guest_fixtures.dart';

/// D8 (guest booking, v0.18.205): renders of the guest screens for the
/// owner. With `--dart-define=GUEST_SHOTS=<dir>` the PNGs are written
/// there (pixel ratio 2); without it the screens are only pumped.
const _shots = String.fromEnvironment('GUEST_SHOTS');

/// Optional folder with Poppins-{Regular,Medium,SemiBold,Bold}.ttf, loaded
/// under the family names google_fonts uses, so offline renders show text.
const _poppins = String.fromEnvironment('GUEST_POPPINS');

void main() {
  late String? font;
  setUpAll(() async {
    font = null;
    if (_poppins.isNotEmpty) {
      for (final (family, file) in [
        ('Poppins_regular', 'Regular'),
        ('Poppins_500', 'Medium'),
        ('Poppins_600', 'SemiBold'),
        ('Poppins_700', 'Bold'),
        ('Poppins_800', 'Bold'),
        ('Poppins_900', 'Bold'),
      ]) {
        final ttf = File('$_poppins/Poppins-$file.ttf');
        if (!ttf.existsSync()) continue;
        await (FontLoader(family)..addFont(
              Future.value(ByteData.sublistView(ttf.readAsBytesSync())),
            ))
            .load();
      }
    }
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root == null) return;
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    if (!file.existsSync()) return;
    await (FontLoader('GuestProof')
          ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync()))))
        .load();
    font = 'GuestProof';
  });
  tearDown(() => DriverAppTexts.language = 'en');

  Future<void> save(WidgetTester tester, String name) async {
    if (_shots.isEmpty) return;
    // The whole view (sheets and dialogs included), at pixel ratio 2.
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final dpr = view.flutterView.devicePixelRatio;
    final size = view.size * dpr;
    await tester.runAsync(() async {
      final image = await layer.toImage(
        Offset.zero & size,
        pixelRatio: 2 / dpr,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$_shots/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> pumpApp(WidgetTester tester, String lang, Widget child) async {
    DriverAppTexts.language = lang;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          locale: Locale(lang),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: ThemeData(fontFamily: font),
          home: RepaintBoundary(
            key: const ValueKey('guest-proof'),
            child: child,
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openPanel(WidgetTester tester) async {
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));
    await tester.pump(const Duration(milliseconds: 300));
  }

  PersistedActiveRide ride(ActiveRideStage stage, {String? guest}) =>
      PersistedActiveRide(
        tripId: 'trp_guest',
        stage: stage,
        riderName: 'Maria',
        guestName: guest,
        riderRating: 4.9,
        fare: '128,40 kr',
        category: 'Movera',
        pickupAddress: 'Sergels torg 1, Stockholm',
        dropoffAddress: 'Medborgarplatsen 3, Stockholm',
        pickupLat: 59.3326,
        pickupLng: 18.0649,
        dropoffLat: 59.3139,
        dropoffLng: 18.0738,
      );

  Future<void> trip(
    WidgetTester tester,
    String name,
    String lang,
    ActiveRideStage stage, {
    String? guest,
  }) async {
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    DriverAppTexts.language = lang;
    await pumpApp(
      tester,
      lang,
      AcceptRide.fromPersisted(ride(stage, guest: guest), realtime: bus),
    );
    await openPanel(tester);
    await save(tester, name);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  for (final lang in ['en', 'sv', 'fr']) {
    testWidgets('pickup card guest $lang', (tester) async {
      await trip(
        tester,
        '01-pickup-card-guest-$lang',
        lang,
        ActiveRideStage.headingToPickup,
        guest: 'Ali Omar',
      );
    });
  }
  testWidgets('pickup card ordinary en', (tester) async {
    await trip(
      tester,
      '01-pickup-card-ordinary-en',
      'en',
      ActiveRideStage.headingToPickup,
    );
  });
  for (final (shot, stage) in [
    ('02-waiting', ActiveRideStage.waitingForRider),
    ('03-on-trip', ActiveRideStage.onTrip),
  ]) {
    testWidgets('$shot guest', (tester) async {
      await trip(tester, '$shot-guest-en', 'en', stage, guest: 'Ali Omar');
    });
    testWidgets('$shot ordinary', (tester) async {
      await trip(tester, '$shot-ordinary-en', 'en', stage);
    });
  }

  testWidgets('chat header keeps the holder', (tester) async {
    await pumpApp(
      tester,
      'en',
      const Chat(riderDisplayName: 'Maria', tripId: 'trp_guest'),
    );
    expect(find.textContaining('Maria'), findsWidgets);
    expect(find.textContaining('Ali'), findsNothing);
    await save(tester, '04-chat-header-holder-guest-ride-en');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  Widget island(String title) {
    final (color, icon) = DigitalIslandParts.toneLook(IslandTone.success);
    return Scaffold(
      backgroundColor: const Color(0xFFE9EEF0),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(22),
              ),
              child: DigitalMessageFace(title: title, color: color, icon: icon),
            ),
          ),
        ),
      ),
    );
  }

  for (final lang in ['en', 'sv', 'fr']) {
    testWidgets('leave-now guest $lang', (tester) async {
      DriverAppTexts.language = lang;
      await pumpApp(
        tester,
        lang,
        island(
          HomeIslandNotices.leaveNow('14:00', riderName: 'Ali Omar').title,
        ),
      );
      await save(tester, '05-leave-now-guest-$lang');
    });
  }
  testWidgets('leave-now ordinary en', (tester) async {
    await pumpApp(
      tester,
      'en',
      island(HomeIslandNotices.leaveNow('14:00', riderName: 'Maria').title),
    );
    await save(tester, '05-leave-now-ordinary-en');
  });

  TripHistoryRecord row({String? guest}) => TripHistoryRecord(
    tripId: 'trp_guest',
    riderName: 'Maria',
    guestName: guest,
    whenLabel: 'today',
    pickup: 'Sergels torg 1, Stockholm',
    dropoff: 'Medborgarplatsen 3, Stockholm',
    fare: '128,40 kr',
    paymentMethod: 'Cash',
    category: 'Movera',
    status: TripStatus.completed,
    completedAt: DateTime(2026, 12, 6, 9, 41),
  );

  for (final (name, guest) in [('guest', 'Ali Omar'), ('ordinary', null)]) {
    testWidgets('history $name', (tester) async {
      await pumpApp(
        tester,
        'en',
        DriverRideHistoryDetail(
          record: row(guest: guest),
          loadRideChecks: (_) async => const [],
          loadPath: (_) async => null,
          loadTip: (_) async => null,
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 300));
      await save(tester, '06-history-$name-en');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('waybill $name', (tester) async {
      await pumpApp(
        tester,
        'en',
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showMoveraWaybillSheet(
                  context,
                  guestWaybill(
                    guest: guest,
                  ).copyWith(statusLabel: WaybillRecord.completed),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Passenger'), findsOneWidget);
      await save(tester, '07-waybill-$name-en');
    });
  }

  for (final (name, who) in [('guest', 'Ali Omar'), ('ordinary', 'Maria')]) {
    testWidgets('cash sheet $name', (tester) async {
      await pumpApp(
        tester,
        'en',
        Scaffold(
          backgroundColor: const Color(0xFF9AA3A8),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: CashCollectSheet(
              fare: '128,40 kr',
              cash: '150,00 kr',
              riderName: who,
              category: 'Movera',
            ),
          ),
        ),
      );
      await save(tester, '08-cash-sheet-$name-en');
    });
  }
}
