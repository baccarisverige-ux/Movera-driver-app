// Row L-BUTTON-HEIGHT-54, driver part: a button with a fixed height cut its
// label at the largest text. The sheets and pages the walk (job 35) does not
// open, each opened as the app opens it, in en, sv and fr, on 320x568 and
// 390x844, text 1.0, 2.0 and 3.12: no button's label is cut, loses words or
// breaks inside a word, and nothing on the way overflows.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show GoogleMapsFlutterPlatform;
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_hold_button.dart';
import 'package:movera/presentation/driver/accept%20ride/finish_soon_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/rider_cancelled_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_outcome_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/waiting_time_sheet.dart';
import 'package:movera/presentation/driver/add%20vehicle/add_vehicle.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens_io.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_confirm.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/presentation/driver/home/components/app_update_sheet.dart';
import 'package:movera/presentation/driver/home/components/destination_island.dart';
import 'package:movera/presentation/driver/home/components/driver_suspended_sheet.dart';
import 'package:movera/presentation/driver/my%20bank/add%20new%20account/add_new_account.dart';
import 'package:movera/presentation/driver/pin%20verification/pin_verification.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/scheduled%20rides/preferred_areas.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/widgets/offer_sheet_parts.dart';
import 'package:movera/widgets/radar_offer_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '../scheduled_rides/preferred_areas_fakes.dart';
import 'large_text_sweep.dart';

const _offer = RadarOfferView(
  id: 'o1',
  category: 'Comfort',
  payment: 'Cash',
  rating: '4.96',
  riderTrips: 128,
  fare: '104,80 kr',
  pickupMinutes: 2,
  pickupKm: 0.65,
  tripMinutes: 9,
  tripKm: 4.2,
  pickup: 'Kungsgatan 42, Stockholm',
  dropoff: 'Hornstull, Stockholm',
);

Widget _bottom(Widget child) => Scaffold(
  body: SingleChildScrollView(
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  ),
);

final _pages = <String, Widget Function()>{
  'to the pickup': () =>
      const AcceptRide(fare: '104,80 kr', category: 'Comfort'),
  'at the pickup': () => const AcceptRide(
    initialStage: ActiveRideStage.waitingForRider,
    initialWaitSeconds: 420,
  ),
  'on the trip, cash': () => const AcceptRide(
    initialStage: ActiveRideStage.onTrip,
    paidByCash: true,
    cashToCollect: '104,80 kr',
  ),
  'cancel the trip': () => const AcceptRide(
    initialStage: ActiveRideStage.waitingForRider,
    initialWaitSeconds: 420,
  ),
  'ride completed': () => const DriverRideCompleted(),
  'radar card': () => _bottom(RadarOfferCard(offer: _offer, onMatch: () {})),
  // With reduced motion the bar says "Matching…"; else a circle turns there.
  'radar card, matching': () => Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: _bottom(
        RadarOfferCard(
          offer: _offer,
          onMatch: () {},
          state: RadarOfferCardState.matching,
        ),
      ),
    ),
  ),
  'add a car': () => const AddVehicle(),
  'bank account': () => const AddNewAccount(),
  'pin check': () => const PinVerification(),
  'favourite areas': () =>
      PreferredAreasScreen(api: FakeAreasApi(), addresses: FakeAddresses()),
  'destination': () => const DestinationConfirmScreen(
    origin: LatLng(59.3326, 18.0649),
    destination: DriverDestinationResult(
      position: LatLng(59.4030, 17.9440),
      address: 'Kista Galleria, Stockholm',
      name: 'Kista centrum',
    ),
  ),
  'sign-up button': () =>
      _bottom(SignupButton(label: tr.contactSupport, onPressed: () {})),
  'quick sign-in': () => _bottom(
    BiometricQuickBlock(
      method: BiometricMethod.faceId,
      maskedPhone: '+46 70 *** ** 67',
      busy: false,
      onUnlock: () {},
      onOtherMethod: () {},
    ),
  ),
  'signing in': () => _bottom(BiometricSigningInBlock(onCancel: () {})),
};

/// From the open panel to the last question before the trip is cancelled.
const _cancelTaps = [
  'current-trip-more',
  'active-ride-cancel-option',
  'trip-cancel-reason-',
];

final _sheets = <String, Future<void> Function(BuildContext)>{
  'finish so soon': (c) => showFinishSoonSheet(c, minutesSincePickup: 2),
  'rider cancelled': (c) => showRiderCancelledSheet(
    c,
    riderName: 'Nils',
    wasOnTrip: true,
    fee: const Money(minorUnits: 4000, currency: 'SEK'),
  ),
  'rider cancelled before': (c) =>
      showRiderCancelledSheet(c, riderName: 'Nils', wasOnTrip: false),
  'taken by Movera': (c) => showTripOutcomeSheet(
    c,
    status: TripStatus.cancelledByAdmin,
    hasNext: true,
  ),
  'waiting time': (c) =>
      showWaitingTimeSheet(c, readSeconds: () => 420, onNoShow: () {}),
  'destination details': (c) => showDestinationDetailsSheet(
    c,
    place: 'Kista centrum',
    address: 'Kista Galleria, Stockholm',
    summary: '14 min · 9 km',
    until: '16:30',
    onShowRoute: () {},
    onTurnOff: () {},
  ),
  'blocked account': (c) => showModalBottomSheet<void>(
    context: c,
    isScrollControlled: true,
    builder: (_) =>
        DriverSuspendedSheet(onContactSupport: () {}, onSignOut: () {}),
  ),
  'new version': (c) => showModalBottomSheet<void>(
    context: c,
    isScrollControlled: true,
    builder: (_) => AppUpdateSheet(
      update: AppUpdateAdminConfig(
        enabled: true,
        latestVersion: '2.0.0',
        minimumVersion: '1.0.0',
        title: 'Update available',
        message: 'Install the latest version.',
        actionLabel: 'Update now',
        dismissLabel: 'Later',
        mandatory: false,
        updateUrl: 'https://example.com',
      ),
    ),
  ),
};

/// Every label of a button on the screen: the Material buttons, and the
/// app's own two (the held trip step, the quick sign-in).
Set<String> _labels(WidgetTester t) {
  final buttons = find.byWidgetPredicate(
    (w) =>
        w is ButtonStyleButton ||
        // Decision 319: Start trip and Finish trip are held.
        w is RideHoldButton ||
        // The blue bar of an offer: Accept or Match (owner 24 Dec).
        w is OfferActionBar ||
        w.key == const ValueKey('bio-quick-unlock'),
  );
  return {
    for (final e
        in find
            .descendant(of: buttons, matching: find.byType(RichText))
            .evaluate())
      (e.widget as RichText).text.toPlainText(),
  };
}

Future<List<String>> _look(
  WidgetTester t,
  Widget page, {
  required String language,
  required Size size,
  required double text,
  bool sheet = false,
  List<String> taps = const [],
}) async {
  DriverAppTexts.language = language;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final found = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (message.contains('overflowed')) {
      found.add('$language ${message.split('\n').first}');
    } else {
      previous?.call(details);
    }
  };
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => page,
      ),
    ),
  );
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  await settle();
  if (sheet) {
    await t.tap(find.byKey(const ValueKey('open')));
    await settle();
  }
  final labels = <String>{};
  void look() {
    final now = _labels(t);
    labels.addAll(now);
    for (final cut in cutsNow(t)) {
      // A button's label; and at large text no word of the page is broken.
      final counts =
          now.contains(cut.text) || (text > 1 && cut.kind == 'split');
      if (counts && !found.contains('$language $cut')) {
        found.add('$language $cut');
      }
    }
  }

  // The trip's panel half up (its step button) and fully up.
  final panel = find.byType(SlidingUpPanel);
  if (panel.evaluate().isNotEmpty) {
    final controller = t.widget<SlidingUpPanel>(panel.first).controller!;
    controller.animatePanelToSnapPoint().ignore();
    await settle();
    look();
    controller.open().ignore();
    await settle();
  }
  for (final start in taps) {
    // The first that starts so: a list builds only what is in view.
    final target = find.byWidgetPredicate((w) {
      final key = w.key;
      return key is ValueKey<String> && key.value.startsWith(start);
    });
    for (var i = 0; i < 20 && target.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await settle();
    }
    await t.ensureVisible(target.first);
    await settle();
    await t.tap(target.first);
    await settle();
  }
  look();
  // And the lower end of every list (a trip's own step button).
  for (final list in t.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (list.mounted && list.axisDirection == AxisDirection.down) {
      list.position.jumpTo(list.position.maxScrollExtent);
      await settle();
      look();
    }
  }
  expect(labels, isNotEmpty, reason: 'no button found');
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
  FlutterError.onError = previous;
  return found;
}

Widget _opener(Future<void> Function(BuildContext) open) => Scaffold(
  body: Builder(
    builder: (context) => Center(
      child: GestureDetector(
        key: const ValueKey('open'),
        behavior: HitTestBehavior.opaque,
        onTap: () => open(context),
        child: const SizedBox(width: 60, height: 60),
      ),
    ),
  ),
);

void main() {
  setUpAll(() async {
    await loadRealFonts();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    for (final text in const [1.0, 2.0, 3.12]) {
      final at = '${size.width.toInt()}x${size.height.toInt()} text $text';
      for (final page in _pages.entries) {
        testWidgets('${page.key}, $at', (t) async {
          final found = <String>[];
          for (final language in const ['en', 'sv', 'fr']) {
            found.addAll(
              await _look(
                t,
                Builder(builder: (_) => page.value()),
                language: language,
                size: size,
                text: text,
                taps: page.key == 'cancel the trip' ? _cancelTaps : const [],
              ),
            );
          }
          expect(found, isEmpty);
        });
      }
      for (final sheet in _sheets.entries) {
        testWidgets('${sheet.key}, $at', (t) async {
          final found = <String>[];
          for (final language in const ['en', 'sv', 'fr']) {
            found.addAll(
              await _look(
                t,
                _opener(sheet.value),
                language: language,
                size: size,
                text: text,
                sheet: true,
              ),
            );
          }
          expect(found, isEmpty);
        });
      }
    }
  }
}
