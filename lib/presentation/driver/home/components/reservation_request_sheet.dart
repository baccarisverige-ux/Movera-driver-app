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
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_radar_orb.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/offer_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

/// The accent colour drawn in the flat picture files; replaced at render
/// time by the reservation orb's ink. The other greys stay as drawn.
const Color reservationPictureAccent = Color(0xFF4A555E);

/// Replaces the pictures' accent with [accent] while the SVG is parsed.
@immutable
class ReservationAccentMapper extends ColorMapper {
  const ReservationAccentMapper(this.accent);

  final Color accent;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (color.toARGB32() | 0xFF000000 != reservationPictureAccent.toARGB32()) {
      return color;
    }
    // Keeps the drawn opacity.
    return accent.withValues(alpha: color.a * accent.a);
  }

  @override
  bool operator ==(Object other) =>
      other is ReservationAccentMapper && other.accent == accent;

  @override
  int get hashCode => accent.hashCode;
}

/// The flat picture that stood on the reservation sheet, right of the fare.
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
  });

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
              claiming: claiming,
              onAccept: onAccept,
              onDecline: onDecline,
            ),
      framed: false,
      // As the Exclusive sheet: a tap meant for the map is no answer.
      touchHold: const Duration(milliseconds: 400),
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
  });

  final ReservationRequestPreview request;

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
    return Padding(
      padding: _sides,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large text on the smallest phones: the price is big already.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: OfferSheet.shortScreen(context) ? 1.3 : 2,
            child: _headLine(),
          ),
          OfferStops(
            keyOf: (part) => 'reservation-$part',
            pickup: OfferStopLine(
              label: driverText(DriverTexts.offerPickup),
              place: _pickupPlace,
              trailing: request.pickupTime,
            ),
            stops: _show.stops && request.stops.isNotEmpty
                ? tr.stopsCount(request.stops.length)
                : null,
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
  Widget _headLine() => Wrap(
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
            style: const TextStyle(
              color: OfferLook.ink,
              fontSize: 92 / 3,
              height: 117 / 92,
              fontWeight: FontWeight.w700,
              letterSpacing: -.43,
            ),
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
  Widget _foot() {
    final when = ReservationWhen.ofRequest(request, (clock ?? DateTime.now)());
    final booked = OfferBadge.reservation(
      RegExp(r'\d{1,2}:\d{2}').firstMatch(request.pickupTime)?.group(0),
    );
    return Padding(
      padding: _sides.copyWith(top: 12, bottom: 14),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          // Owner 2026-11-03: a booked ride always shows its badge.
          _RideBadge(
            booked.label,
            key: const ValueKey<String>('reservation-booked'),
            color: OfferLook.text,
            icon: 'assets/icons/solar/bold/calendar.svg',
          ),
          Semantics(
            label: tr.pickupWhenLabel(when.label),
            excludeSemantics: true,
            child: _RideBadge(
              when.label,
              key: const ValueKey<String>('reservation-when'),
              color: whenRed,
            ),
          ),
        ],
      ),
    );
  }

  /// Behind when the ride is (owner 24 Dec).
  static const Color whenRed = Color(0xFFE5342B);
}

/// White bold words on [color], in the row over the Match bar.
class _RideBadge extends StatelessWidget {
  const _RideBadge(this.label, {super.key, required this.color, this.icon});

  final String label;
  final Color color;
  final String? icon;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 24),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final icon?) ...[
          SvgPicture.asset(
            icon,
            width: 46 / 3,
            height: 46 / 3,
            excludeFromSemantics: true,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: KeepWordsText(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: OfferLook.label.copyWith(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// The flat picture that stood right of the fare; the approved sheet of
/// 24 Dec has none (kept, not shown). Airport rides combine the plane
/// (top left) with the traveller walking with a bag (bottom right).
class ReservationPictureView extends StatelessWidget {
  const ReservationPictureView({super.key, required this.picture});

  final ReservationPicture picture;

  /// Drawn in place of [reservationPictureAccent]: the orb's ink.
  static const ReservationAccentMapper _colors = ReservationAccentMapper(
    MoveraRadarOrb.reserveInk,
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
                    colorMapper: _colors,
                  ),
                ),
                Positioned(
                  left: w * 0.5,
                  top: h * 0.22,
                  width: w * 0.5,
                  height: h * 0.78,
                  child: SvgPicture.asset(
                    AppAssets.reservationTraveller,
                    fit: BoxFit.contain,
                    colorMapper: _colors,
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
