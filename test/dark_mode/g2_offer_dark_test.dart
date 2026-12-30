import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_reason_icons.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_check_card.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_start_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/accept%20ride/rider_cancelled_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/waiting_time_sheet.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';

/// Dark mode G2: the offer cards, the live ride's sheets, the waiting
/// sheet and the cancel sheets read their colours from MoveraTokens and
/// every text reads in both modes, with a real offer (its price and its
/// countdown). Pictures for the owner when DARK_SHOTS is set to a folder
/// (never in CI).
void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  final light = moveraLightTheme();
  final dark = moveraDarkTheme();

  setUpAll(() async {
    await loadDesignFonts();
    if (shots != null) {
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
    }
  });

  /// Pumps [builder] in [mode] (phone size), takes the picture when
  /// DARK_SHOTS is set, and returns the texts below 4.5:1 (icons 3:1).
  Future<List<ContrastIssue>> check(
    WidgetTester t,
    WidgetBuilder builder,
    ThemeMode mode,
    String name, {
    Size size = const Size(393, 852),
  }) async {
    t.view.physicalSize = size;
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
          home: Builder(builder: builder),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    if (shots != null) {
      final render =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/$name-${mode.name}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    return contrastIssuesOnScreen(t, key, mode: mode);
  }

  /// Dark reads (4.5:1, icons 3:1) but for the named [_darkExceptions].
  /// Light is today exactly: a text below 4.5:1 today is allowed only when
  /// it is written in [_lightToday] with its ratio.
  Future<void> expectBothModes(
    WidgetTester t,
    String name,
    WidgetBuilder builder, {
    Size size = const Size(393, 852),
  }) async {
    final issues = [
      for (final mode in const [ThemeMode.dark, ThemeMode.light])
        ...await check(t, builder, mode, name, size: size),
    ];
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

  Widget sheet(Widget child) => Scaffold(
    backgroundColor: Colors.black54,
    body: Align(alignment: Alignment.bottomCenter, child: child),
  );

  Widget card(Widget child) => Scaffold(
    backgroundColor: Colors.black54,
    body: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: child,
      ),
    ),
  );

  testWidgets('the Radar offer card reads in both modes: price, trip and '
      'Match', (t) async {
    await expectBothModes(
      t,
      'g2-offer-radar',
      (_) => card(RadarOfferCard(offer: _offer, onMatch: () {})),
    );
  });

  testWidgets('the Exclusive offer reads in both modes, its countdown too', (
    t,
  ) async {
    await expectBothModes(
      t,
      'g2-offer-exclusive',
      (_) => sheet(
        ExclusiveRequestSheet(
          offer: _offer,
          clock: OfferClock.still(12, share: .6),
          onAccept: () {},
          onSkip: () {},
        ),
      ),
    );
    // The countdown and the price are on the card and are read above.
    expect(find.text('12 s'), findsOneWidget);
    expect(find.textContaining('114'), findsWidgets);
  });

  testWidgets('the waiting sheet reads in both modes, free and paid', (
    t,
  ) async {
    final before = WaitingTerms.active;
    WaitingTerms.active = _served;
    addTearDown(() => WaitingTerms.active = before);
    for (final seconds in const [60, 400]) {
      await expectBothModes(
        t,
        'g2-waiting-$seconds',
        (_) => Scaffold(
          body: WaitingTimeSheet(
            readSeconds: () => seconds,
            terms: _served,
            onNoShow: () {},
          ),
        ),
        size: const Size(393, 1100),
      );
    }
  });

  testWidgets('the cancel reasons and the confirm sheet read in both modes', (
    t,
  ) async {
    await expectBothModes(
      t,
      'g2-cancel-reasons',
      (_) => sheet(
        CancelReasonsSheet(
          maxHeight: 760,
          title: 'Why do you cancel?',
          subtitle: 'The rider is told at once.',
          reasons: [
            (
              code: 'no_show',
              title: 'Rider did not come',
              detail: 'You waited the whole time',
              icon: CancelIcon.personCross,
              notCounted: true,
              onTap: () {},
            ),
            (
              code: 'other',
              title: 'Something else',
              detail: 'Tell us in a few words',
              icon: CancelIcon.dots,
              notCounted: false,
              onTap: () {},
            ),
          ],
          onKeep: () {},
        ),
      ),
    );
    await expectBothModes(
      t,
      'g2-cancel-confirm',
      (_) => sheet(
        CancelConfirmSheet(
          maxHeight: 760,
          title: 'Cancel this ride?',
          reason: 'Rider did not come',
          icon: CancelIcon.personCross,
          onChange: () {},
          noShowFee: '65 kr',
          youGet: '52,00 kr',
          note: 'It does not count against you.',
          confirmLabel: 'Cancel ride',
          onConfirm: () {},
          keepLabel: 'Keep the ride',
          onKeep: () {},
        ),
      ),
    );
  });

  testWidgets('collect cash, rider cancelled and ride start read in both '
      'modes', (t) async {
    await expectBothModes(
      t,
      'g2-cash',
      (_) => const Scaffold(
        body: CashCollectSheet(
          fare: '150,00 kr',
          cash: '250,00 kr',
          riderName: 'Anna',
          category: 'Movera',
        ),
      ),
      size: const Size(393, 1000),
    );
    await expectBothModes(
      t,
      'g2-rider-cancelled',
      (_) => sheet(
        RiderCancelledSheet(
          riderName: 'Nils',
          wasOnTrip: false,
          fee: const Money(minorUnits: 4500, currency: 'SEK'),
          feeKind: 'no_show',
          onAcknowledge: () {},
        ),
      ),
    );
    await expectBothModes(
      t,
      'g2-ride-start',
      (_) => sheet(
        const RideStartSheet(
          picture: RideSheet.pinPickup,
          small: 'Trip started',
          title: 'Drive to Liljeholmstorget',
          line: '16 min · 9,4 km',
        ),
      ),
    );
  });

  test('Ride Check keeps its own red in both modes', () {
    expect(RideCheckStyle.red, const Color(0xFFE5372A));
    expect(MoveraSafetyColors.rideCheck, const Color(0xFFE5372A));
  });
}

final _offer = RadarOfferView(
  id: 'p1',
  category: 'Comfort',
  payment: 'Card',
  rating: '4.92',
  fare: '152,40 kr',
  driverEarnings: '114,30 kr',
  pickupMinutes: 4,
  pickupKm: 1.3,
  tripMinutes: 16,
  tripKm: 9.4,
  pickup: 'Birger Jarlsgatan 12, Stockholm',
  dropoff: 'Liljeholmstorget, Stockholm',
);

final _served = DriverAppConfig.fromJson({
  'currency': 'SEK',
  'waiting': {
    'freeWaitMin': 5,
    'perMin': {'amountMinor': 1226, 'currency': 'SEK'},
    'noShowAfterMin': 5,
    'noShowFee': {'amountMinor': 6500, 'currency': 'SEK'},
    'driverSharePct': 80,
  },
}).waiting.base;

/// Light as it is today, below 4.5:1 already before dark mode: the owner
/// decides. 'picture: text' (the waiting sheet's pictures without their
/// seconds) and today's ratio.
const _lightToday = <String, double>{
  // The waiting sheet's grey 7D898F on white (today).
  'g2-waiting: These first minutes are already part of the fare.': 3.59,
  'g2-waiting: The opening minutes stay inside the fare.': 3.59,
  'g2-waiting: Wait time': 3.59,
  'g2-waiting: Added to the fare when this trip is completed.': 3.59,
  'g2-waiting: 12,26 kr / min': 3.59,
  'g2-waiting: Later': 3.59,
  'g2-waiting: No-show': 3.59,
  'g2-waiting: Can be applied after 5 min if the rider has not arrived.': 3.59,
  'g2-waiting: 52,00 kr': 3.59,
  'g2-waiting: The rider is still not here. The no-show amount is now '
          'available.':
      3.59,
  'g2-waiting: Included time': 3.59,
  'g2-waiting: 5 min': 3.59,
  'g2-waiting: Done': 3.59,
  // The cancel reasons' green 1F8A4C on white (today).
  'g2-cancel-reasons: Doesn’t count': 4.38,
  // The waiting sheet's blue words 0079E6 on white (today).
  'g2-waiting: Now': 4.31,
  // The driver's own amount in the confirm sheet, green 2FB35C (today).
  'g2-cancel-confirm: 52,00 kr': 2.72,
  // The ride start sheet's grey 737984 on white (today).
  'g2-ride-start: Trip started': 4.38,
  'g2-ride-start: 16 min · 9,4 km': 4.38,
  // The rider-cancelled sheet's grey 6D797F on F8FAF9 (today).
  'g2-rider-cancelled: TRIP UPDATE': 4.27,
  'g2-rider-cancelled: Nils cancelled this request. The current pickup is no longer active.':
      4.27,
};

/// Measured outside its own tag: the harness reads the ring just around
/// the words, and the dark category tag (54575D) is tighter than that
/// ring, so in light it reads white on the white card. The words are white
/// on 54575D: 7.25:1, both modes (see the pictures).
const _tightTag = <String>{'Comfort'};

/// White words on the brand blue buttons: the same in both modes (the
/// Fable's named exception), 3.39:1 on 058CFF, 3.00:1 on 0099FF, 2.28:1 on
/// the lighter running part 41B4FF of a counting Accept, 3.42:1 on the
/// ride start's 048BFF.
const _brandBlue = <String>{
  'Match',
  'Accept',
  'Close',
  'Keep trip',
  'Keep the ride',
  'Finish ride',
  'OK',
};

/// White words on the ride sheet's red Cancel button (FF4848, not an SOS
/// red): the same in both modes, 3.35:1. Not in the Fable's named
/// exceptions: asked in the G2 report, kept as today until answered.
const _redButton = <String>{'Cancel ride'};

/// Dark texts that may stay below 4.5:1, by name, beyond [_brandBlue].
const _darkExceptions = <String>{};

bool _allowed(String sheet, ContrastIssue i) {
  if (_brandBlue.contains(i.text) ||
      _redButton.contains(i.text) ||
      _tightTag.contains(i.text)) {
    return true;
  }
  if (i.mode == ThemeMode.dark) return _darkExceptions.contains(i.text);
  final today =
      _lightToday['$sheet: ${i.text}'] ??
      _lightToday['${sheet.replaceAll(RegExp(r'-\d+$'), '')}: ${i.text}'];
  return today != null && i.ratio >= today - .01;
}
