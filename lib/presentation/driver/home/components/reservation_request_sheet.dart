import 'dart:math' as math;

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/dispatch/pickup_pay.dart';
import 'package:movera/core/scheduled/reservation_when.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/core/scheduled/smart_gap.dart';
import 'package:movera/presentation/driver/home/components/home_offer_sheet.dart';
import 'package:movera/widgets/booked_ride_badges.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/offer_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

/// The accent colour drawn in the flat picture files; replaced at render
/// time by Movera blue. The other greys stay as drawn.
const Color reservationPictureAccent = Color(0xFF4A555E);

/// Replaces the pictures' accent with [accent] while the SVG is parsed.
@immutable
class ReservationAccentMapper extends ColorMapper {
  const ReservationAccentMapper(this.accent, {this.dark});

  final Color accent;

  /// Drawn for the pictures' dark blue; null keeps it.
  final Color? dark;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (dark case final dark? when color.toARGB32() == 0xFF3F3D56) {
      return dark;
    }
    if (color.toARGB32() | 0xFF000000 != reservationPictureAccent.toARGB32()) {
      return color;
    }
    // Keeps the drawn opacity.
    return accent.withValues(alpha: color.a * accent.a);
  }

  @override
  bool operator ==(Object other) =>
      other is ReservationAccentMapper &&
      other.accent == accent &&
      other.dark == dark;

  @override
  int get hashCode => Object.hash(accent, dark);
}

/// The flat picture on the reservation sheet, right of the fare.
enum ReservationPicture {
  /// A booked calendar with ticks.
  booked,

  /// A woman beside a big calendar.
  calendar,

  /// A plane and a traveller with a bag.
  airport;

  /// Airport rides (pickup or drop-off at an airport) get the plane and
  /// the traveller; the others switch between [booked] and [calendar] by
  /// [order], their place among the requests shown.
  static ReservationPicture forRequest(
    ReservationRequestPreview request, {
    int order = 0,
  }) {
    final kind = SmartGap.kindOf(request, ScheduledRideRules.current);
    if (kind == ScheduledRideKind.airport) return airport;
    return order.isEven ? booked : calendar;
  }
}

/// The reservation request on Home (owner 24 Dec, wbook3): the white sheet
/// of the other offers, with every detail inside it and no map (the Home
/// map shows the route). The blue Match bar accepts; the × takes the
/// request off Home. The motion is [HomeOfferSheet]'s, shared with the
/// Exclusive offer.
class HomeReservationSheet extends StatelessWidget {
  const HomeReservationSheet({
    super.key,
    required this.request,
    required this.visible,
    this.claiming = false,
    this.onAccept,
    this.onDecline,
    this.onShown,
    this.onSettled,
    this.onLeaving,
    this.onHidden,
    this.clock,
    this.pickupPay,
    this.maxHeight = double.infinity,
    this.order = 0,
  });

  /// See [ReservationRequestSheet.order].
  final int order;

  /// The reservation to show; null takes the sheet down.
  final ReservationRequestPreview? request;
  final bool visible;

  /// The claim is with dispatch: the bar says "Matching…".
  final bool claiming;

  /// The Match bar; null while a claim is deciding.
  final VoidCallback? onAccept;

  /// The ×: the sheet goes down; the reservation stays open in Scheduled
  /// rides. Null while a claim is deciding.
  final VoidCallback? onDecline;

  /// See [HomeOfferSheet.onShown], [HomeOfferSheet.onSettled],
  /// [HomeOfferSheet.onLeaving] and [HomeOfferSheet.onHidden].
  final VoidCallback? onShown;
  final VoidCallback? onSettled;
  final VoidCallback? onLeaving;
  final VoidCallback? onHidden;
  final DateTime Function()? clock;

  /// Pickup pay added to the price: only for an exclusive reservation.
  /// The Home popup leaves this null.
  final PickupPayQuote? pickupPay;

  /// Taller content scrolls; when the ride is and Match stay in sight.
  final double maxHeight;

  /// Once it may show, the sheet waits this long before it rises, so the
  /// driver sees Radar go live first (and its green flash fade).
  static const Duration riseDelay = HomeOfferSheet.defaultRiseDelay;

  /// The rise: slide up and fade in.
  static const Duration riseDuration = HomeOfferSheet.riseDuration;

  /// Going: the route fades out first, then the sheet slides down.
  static const Duration routeFadeOut = HomeOfferSheet.routeFadeOut;
  static const Duration sinkDuration = HomeOfferSheet.sinkDuration;

  /// From the request going until the sheet is removed.
  static const Duration leaveDuration = HomeOfferSheet.leaveDuration;

  /// The sheet's height in the approved picture, until it is measured.
  static double usualHeight(BuildContext context) =>
      580 / 3 + OfferActionBar.heightOf(context);

  @override
  Widget build(BuildContext context) {
    final request = this.request;
    return HomeOfferSheet(
      id: request?.id,
      visible: visible,
      content: request == null
          ? null
          : (context) => ReservationRequestSheet(
              request: request,
              clock: clock,
              pickupPay: pickupPay,
              order: order,
              claiming: claiming,
              onAccept: onAccept,
              onDecline: onDecline,
            ),
      framed: false,
      onShown: onShown,
      onSettled: onSettled,
      onLeaving: onLeaving,
      onHidden: onHidden,
      maxHeight: maxHeight,
      sheetKey: const ValueKey<String>('home-reservation-sheet'),
    );
  }
}

/// The reservation request: the driver's price with the category, pickup
/// (with its time), stops and drop-off (with the trip's minutes and km),
/// "Booked ride" with its time beside when the ride is, and the blue Match
/// bar down to the screen's edge.
class ReservationRequestSheet extends StatelessWidget {
  const ReservationRequestSheet({
    super.key,
    required this.request,
    this.clock,
    this.details,
    this.pickupPay,
    this.claiming = false,
    this.onAccept,
    this.onDecline,
    this.order = 0,
  });

  final ReservationRequestPreview request;

  /// Its place among the requests shown: which picture it gets.
  final int order;

  /// Which details show (Q14); the admin's choice by default.
  final OfferCardDetails? details;

  /// Now, for when the ride is; defaults to [DateTime.now].
  final DateTime Function()? clock;

  /// Pickup pay added to the price: only for an exclusive reservation
  /// (`PickupPayOfferKind.exclusiveReservation`).
  final PickupPayQuote? pickupPay;

  /// See [HomeReservationSheet].
  final bool claiming;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  static const EdgeInsets _sides = EdgeInsets.only(left: 49 / 3, right: 62 / 3);

  OfferCardDetails get _show => details ?? DriverOfferRules.current.card;

  /// The driver's share of the ride's fare, never the fare itself (owner
  /// decision 2026-10-26; [ReservationRequestPreview.driverPayLabel]).
  String _fare() {
    // v0.18.96 (BQ-M23): a server ride shows only its driverTotal ("—"
    // without it), with its pickup pay already in it: nothing is added.
    final total = request.driverTotal;
    if (total != null) return total;
    // A demo ride: its own written-out earnings; "—" without them (owner
    // decision 2026-11-10).
    final base = _show.fare(request.fareLabel, earnings: request.earnings);
    // One total, like the Radar and Exclusive cards.
    return pickupPay?.totalOf(base) ?? base;
  }

  String get _pickupPlace => _show.pickupAddress
      ? RadarOfferView.street(request.pickupAddress)
      : RadarOfferView.area(request.pickupAddress);

  String get _dropoffPlace => _show.dropoffAreaOnly
      ? RadarOfferView.area(request.dropoffAddress)
      : RadarOfferView.street(request.dropoffAddress);

  @override
  Widget build(BuildContext context) => OfferSheet(
    cardKey: const ValueKey<String>('reservation-popup'),
    details: _details(context),
    foot: _foot(),
    bar: OfferActionBar(
      key: const ValueKey<String>('home-radar-reserve'),
      touchKey: const ValueKey<String>('reservation-radar-touch-target'),
      word: tr.offerMatch,
      askingWord: tr.offerMatching,
      answer: claiming ? OfferAnswer.asking : OfferAnswer.ready,
      breathes: true,
      onTap: onAccept,
    ),
    close: OfferCloseButton(
      touchKey: const ValueKey<String>('reservation-hide'),
      label: tr.hideReservationRequest,
      onTap: onDecline,
    ),
  );

  Widget _details(BuildContext context) {
    final minutes = request.tripMinutes;
    final km = OfferSheetBody.km(request.tripKm);
    final stops = request.stops.isEmpty
        ? request.stopCount
        : request.stops.length;
    // Large text on the smallest phones: the price is big already.
    final head = MediaQuery.withClampedTextScaling(
      maxScaleFactor: OfferSheet.shortScreen(context) ? 1.3 : 2,
      child: Builder(builder: _headLine),
    );
    return Padding(
      padding: _sides,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          head,
          OfferStops(
            keyOf: (part) => 'reservation-$part',
            pickup: OfferStopLine(
              label: driverText(DriverTexts.offerPickup),
              place: _pickupPlace,
              trailing: request.pickupTime,
            ),
            stops: _show.stops && stops > 0 ? tr.stopsCount(stops) : null,
            dropoff: OfferStopLine(
              label: driverText(DriverTexts.offerDropoff),
              place: _dropoffPlace,
              trailing: _show.tripMinutesKm ? '$minutes min · $km' : null,
              spoken: _show.tripMinutesKm
                  ? '${tr.tripMinutesMinTrip(minutes)} · $km'
                  : null,
            ),
          ),
          // Payment only when the rider pays cash (notes R2).
          if (_show.badges && request.paidByCash) ...[
            const SizedBox(height: 9.5),
            OfferFact(
              key: const ValueKey<String>('reservation-cash'),
              icon: AppAssets.offerCash,
              text: tr.cash,
            ),
          ],
        ],
      ),
    );
  }

  /// The price with the category, and a raised fare's badge after it.
  /// The picture stands in the free room right of them, up beside the ×.
  Widget _headLine(BuildContext context) {
    final width = _pictureWidth(context);
    if (width == null) return _priceLine();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(right: width + _pictureRight),
          child: SizedBox(width: double.infinity, child: _priceLine()),
        ),
        Positioned(
          top: (62 - 118) / 3,
          right: _pictureRight,
          width: width,
          height: 172 / 3,
          child: IgnorePointer(
            child: ReservationPictureView(
              picture: ReservationPicture.forRequest(request, order: order),
            ),
          ),
        ),
      ],
    );
  }

  /// From the details' right edge: left of the ×.
  static const double _pictureRight = (146 - 62) / 3;

  /// The width left for the picture beside the price and its badges, up to
  /// the approved one; null when too little is left (large text, a small
  /// phone): the words come first.
  double? _pictureWidth(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    double wide(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    const tagSides = 32 / 3;
    var words =
        wide(_fare(), _priceStyle) +
        4 +
        8 +
        wide(categoryNameText(request.category), OfferLook.label) +
        tagSides;
    if (request.fareBoost case final boost? when _show.badges) {
      // Its small icon and the space after it: 17.
      words +=
          8 +
          wide(OfferBadge.boost(boost).label, OfferLook.label) +
          tagSides +
          17;
    }
    final free =
        MediaQuery.sizeOf(context).width -
        _sides.horizontal -
        _pictureRight -
        words -
        12;
    return free < 48 ? null : math.min(free, 236 / 3);
  }

  static const TextStyle _priceStyle = TextStyle(
    color: OfferLook.ink,
    fontSize: 92 / 3,
    height: 117 / 92,
    fontWeight: FontWeight.w700,
    letterSpacing: -.43,
  );

  Widget _priceLine() => Wrap(
    spacing: 8,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Padding(
        padding: const EdgeInsets.only(right: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _fare(),
            key: const ValueKey<String>('reservation-fare'),
            maxLines: 1,
            style: _priceStyle,
          ),
        ),
      ),
      OfferTag.dark(
        categoryNameText(request.category),
        key: const ValueKey<String>('reservation-category'),
      ),
      // Admin raised the fare (Q13); the price has it.
      if (request.fareBoost case final boost? when _show.badges)
        OfferTag.of(
          OfferBadge.boost(boost),
          key: const ValueKey<String>('reservation-boost'),
        ),
    ],
  );

  /// "Booked ride · 10:35" and when that is ("In 2 h"), over the bar.
  Widget _foot() => Padding(
    padding: _sides.copyWith(top: 12, bottom: 14),
    child: BookedRideBadges(
      time: RegExp(r'\d{1,2}:\d{2}').firstMatch(request.pickupTime)?.group(0),
      when: () =>
          ReservationWhen.ofRequest(request, (clock ?? DateTime.now)()).label,
      keyOf: (part) => 'reservation-$part',
    ),
  );
}

/// The flat picture right of the fare (owner 24 Dec 11:47: wbook-dark for
/// an airport ride, wbook7 for the others). Airport rides combine the plane
/// (top left) with the traveller walking with a bag (bottom right).
class ReservationPictureView extends StatelessWidget {
  const ReservationPictureView({super.key, required this.picture});

  final ReservationPicture picture;

  static const Color _blue = Color(0xFF058CFF);
  static const ReservationAccentMapper _colors = ReservationAccentMapper(_blue);
  static const ReservationAccentMapper _plane = ReservationAccentMapper(
    _blue,
    dark: Color(0xFF0B4F94),
  );

  @override
  Widget build(BuildContext context) {
    final key = ValueKey<String>('reservation-picture-${picture.name}');
    return KeyedSubtree(
      key: const ValueKey<String>('reservation-picture'),
      child: switch (picture) {
        ReservationPicture.booked => SvgPicture.asset(
          AppAssets.reservationBooked,
          key: key,
          fit: BoxFit.contain,
          colorMapper: _colors,
        ),
        ReservationPicture.calendar => SvgPicture.asset(
          AppAssets.reservationCalendar,
          key: key,
          fit: BoxFit.contain,
          colorMapper: _colors,
        ),
        ReservationPicture.airport => LayoutBuilder(
          key: key,
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: w * 0.6,
                  height: h * 0.48,
                  child: SvgPicture.asset(
                    AppAssets.reservationAircraft,
                    fit: BoxFit.contain,
                    colorMapper: _plane,
                  ),
                ),
                Positioned(
                  left: w * 0.5,
                  top: h * 0.22,
                  width: w * 0.5,
                  height: h * 0.78,
                  child: SvgPicture.asset(
                    AppAssets.reservationTravellerCoat,
                    fit: BoxFit.contain,
                  ),
                ),
              ],
            );
          },
        ),
      },
    );
  }
}
