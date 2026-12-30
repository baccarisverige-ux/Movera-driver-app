import 'dart:math' as math;

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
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
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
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

/// The reservation request on Home (owner 24 Dec, wres9): a white card down
/// to the screen's edge over the darkened Home map, with every detail
/// inside it and no route. The blue Match bar accepts; the × takes the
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
      ReservationRequestSheet.usualHeight;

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

/// The reservation request (owner 24 Dec, wres9): "New reservation" with
/// the × beside it, the badges in one row (category, "Booked ride" with its
/// time, when that is), the driver's price with a picture, pickup, stops
/// and drop-off in straight columns, and the blue Match bar down to the
/// screen's edge. The middle scrolls when it is too tall; the × and Match
/// always stay in sight.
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

  /// The card in the approved picture, 402 x 874.
  static const double usualHeight = 1442 / 3;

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

  static const _corner = BorderRadius.vertical(top: Radius.circular(22 / 3));

  /// How much of the picture's free room is left on a shorter phone.
  static double _airOf(BuildContext context) =>
      ((MediaQuery.sizeOf(context).height - 500) / (874 - 500)).clamp(.3, 1);

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width < 360 ? 16.0 : 24.0;
    // L-DRIVER-LARGE-TEXT (job 7b): text above 2.0 is held at 2.0.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: RideLetters(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: _corner,
            boxShadow: [
              BoxShadow(
                color: Color(0x4D000000),
                blurRadius: 40 / 3,
                offset: Offset(0, -10 / 3),
              ),
            ],
          ),
          child: Material(
            key: const ValueKey<String>('reservation-popup'),
            color: MoveraTokens.of(context).surfaceRaised,
            borderRadius: _corner,
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _head(context),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: _details(context),
                  ),
                ),
                _MatchBar(
                  key: const ValueKey<String>('home-radar-reserve'),
                  claiming: claiming,
                  onTap: onAccept,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "New reservation" in the middle, the × at the right.
  Widget _head(BuildContext context) => Stack(
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(
          56,
          76 / 3 * (.5 + _airOf(context) / 2),
          56,
          34 / 3,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76 / 3),
          child: Center(
            heightFactor: 1,
            // Large text: the title is big already.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: Semantics(
                header: true,
                child: Text(
                  driverText(DriverTexts.islandNewReservation),
                  key: const ValueKey<String>('reservation-title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: MoveraTokens.of(context).text,
                    fontSize: 20,
                    height: 76 / 60,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -.28,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        // 32 pt drawn, 48 pt to touch.
        top: 114 / 3 - 24 - 38 / 3 * (1 - _airOf(context)),
        right: 32 - 24,
        child: _CloseCircle(label: tr.hideReservationRequest, onTap: onDecline),
      ),
    ],
  );

  Widget _details(BuildContext context) {
    final air = _airOf(context);
    final minutes = request.tripMinutes;
    final km = OfferSheetBody.km(request.tripKm);
    final stops = request.stops.isEmpty
        ? request.stopCount
        : request.stops.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 22 * air),
        BookedRideBadges(
          small: true,
          before: [
            RideBadge(
              categoryNameText(request.category),
              key: const ValueKey<String>('reservation-category'),
              color: MoveraTokens.of(context).offerText,
              small: true,
            ),
          ],
          time: RegExp(
            r'\d{1,2}:\d{2}',
          ).firstMatch(request.pickupTime)?.group(0),
          when: () => ReservationWhen.ofRequest(
            request,
            (clock ?? DateTime.now)(),
          ).label,
          keyOf: (part) => 'reservation-$part',
        ),
        SizedBox(height: 10 * air),
        // Large text on the smallest phones: the price is big already.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: OfferSheet.shortScreen(context) ? 1.3 : 2,
          child: _priceLine(),
        ),
        SizedBox(height: math.max(12, 130 / 3 * air)),
        _BookedStops(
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
          gap: 56 / 3 * air,
        ),
        // Payment only when the rider pays cash (notes R2).
        if (_show.badges && request.paidByCash) ...[
          SizedBox(height: math.max(10, 56 / 3 * air)),
          OfferFact(
            key: const ValueKey<String>('reservation-cash'),
            icon: AppAssets.offerCash,
            text: tr.cash,
          ),
          SizedBox(height: math.max(16, 62 / 3 * air)),
        ] else
          SizedBox(height: math.max(16, 178 / 3 * air)),
      ],
    );
  }

  static TextStyle _priceStyle(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).text,
    fontSize: 100 / 3,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -.47,
  );

  /// The price, a raised fare's badge after it, and the picture at the
  /// right in the room they leave; none when that is too little (large
  /// text, a small phone): the words come first.
  Widget _priceLine() => LayoutBuilder(
    builder: (context, box) {
      final picture = ReservationPicture.forRequest(request, order: order);
      final boost = _show.badges ? request.fareBoost : null;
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

      // The badge's sides, icon and the space after it: 28.
      final words = math.max(
        wide(_fare(), _priceStyle(context)),
        boost == null
            ? 0
            : wide(OfferBadge.boost(boost).label, OfferLook.label) + 28,
      );
      final free = box.maxWidth - words - 12;
      final width = math.min(
        free,
        picture == ReservationPicture.airport ? 392 / 3 : 274 / 3,
      );
      final price = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _fare(),
              key: const ValueKey<String>('reservation-fare'),
              maxLines: 1,
              style: _priceStyle(context),
            ),
          ),
          // Admin raised the fare (Q13); the price has it.
          if (boost != null) ...[
            const SizedBox(height: 4),
            OfferTag.of(
              OfferBadge.boost(boost),
              key: const ValueKey<String>('reservation-boost'),
            ),
          ],
        ],
      );
      if (free < 64) return price;
      return Row(
        children: [
          Expanded(
            child: Padding(
              // The price stands a little above the picture's middle.
              padding: EdgeInsets.only(bottom: boost == null ? 4 : 0),
              child: price,
            ),
          ),
          SizedBox(
            width: width,
            height: 200 / 3,
            child: ExcludeSemantics(
              child: ReservationPictureView(picture: picture),
            ),
          ),
        ],
      );
    },
  );
}

/// The × in its light grey circle: 32 pt drawn, 48 pt to touch.
class _CloseCircle extends StatelessWidget {
  const _CloseCircle({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      key: const ValueKey<String>('reservation-hide'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).offerClose,
              shape: BoxShape.circle,
            ),
            child: CustomPaint(
              painter: _CrossPainter(
                onTap == null
                    ? MoveraTokens.of(context).offerCloseOff
                    : MoveraTokens.of(context).offerQuiet,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CrossPainter extends CustomPainter {
  const _CrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 14 / 3;
    final c = size.center(Offset.zero);
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c + const Offset(-arm, -arm), c + const Offset(arm, arm), line)
      ..drawLine(
        c + const Offset(arm, -arm),
        c + const Offset(-arm, arm),
        line,
      );
  }

  @override
  bool shouldRepaint(_CrossPainter oldDelegate) => oldDelegate.color != color;
}

/// Pickup, stops and drop-off in straight columns: grey label, bold place,
/// time or minutes and km at the right. Where a place would get too little
/// room (small phones, large text) every place has a line of its own.
class _BookedStops extends StatelessWidget {
  const _BookedStops({
    required this.pickup,
    required this.dropoff,
    required this.gap,
    this.stops,
  });

  final OfferStopLine pickup;
  final OfferStopLine dropoff;
  final String? stops;

  /// Between two lines.
  final double gap;

  static String _key(String part) => 'reservation-$part';

  static TextStyle _label(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).offerQuiet,
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: -.2,
  );
  static TextStyle _place(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).text,
    fontSize: 44 / 3,
    height: 60 / 44,
    fontWeight: FontWeight.w600,
    letterSpacing: -.2,
  );
  static TextStyle _value(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).offerText,
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: -.2,
  );

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    double wide(String? text, TextStyle style) {
      if (text == null) return 0;
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return LayoutBuilder(
      builder: (context, box) {
        const space = 12.0;
        final labels = [pickup.label, dropoff.label];
        final whole = labels
            .map((l) => wide(l, _label(context)))
            .reduce(math.max);
        final word = labels
            .expand((l) => l.split(' '))
            .map((w) => wide(w, _label(context)))
            .reduce(math.max);
        // A long label takes two lines, never a cut word.
        final column = math.max(
          220 / 3,
          math.max(word, math.min(whole, box.maxWidth * .3)) + space,
        );
        bool tight(OfferStopLine s) {
          final room =
              box.maxWidth -
              column -
              (s.trailing == null
                  ? 0
                  : wide(s.trailing, _value(context)) + space);
          return room <
              math.min(wide(s.place, _place(context)) + 1, scaler.scale(96));
        }

        final own = tight(pickup) || tight(dropoff);
        Widget line(OfferStopLine stop, String key) {
          final label = Text(stop.label, style: _label(context));
          final place = Text(
            stop.place,
            key: ValueKey<String>('$key-place'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _place(context),
          );
          final value = stop.trailing == null
              ? null
              : Text(
                  stop.trailing!,
                  key: ValueKey<String>('$key-trailing'),
                  semanticsLabel: stop.spoken,
                  style: _value(context),
                );
          return MergeSemantics(
            key: ValueKey<String>(key),
            child: own
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: space,
                        children: [label, ?value],
                      ),
                      place,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      SizedBox(
                        width: column,
                        child: Padding(
                          padding: const EdgeInsets.only(right: space),
                          child: label,
                        ),
                      ),
                      Expanded(child: place),
                      if (value != null) ...[
                        const SizedBox(width: space),
                        value,
                      ],
                    ],
                  ),
          );
        }

        final between = SizedBox(height: math.max(8, gap));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            line(pickup, _key('pickup')),
            between,
            if (stops case final stops?) ...[
              Padding(
                padding: EdgeInsets.only(left: own ? 0 : column),
                child: Text(
                  stops,
                  key: ValueKey<String>(_key('stops')),
                  style: _place(context).copyWith(
                    color: MoveraTokens.of(context).offerQuiet,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              between,
            ],
            line(dropoff, _key('dropoff')),
          ],
        );
      },
    );
  }
}

/// Match, edge to edge down to the screen's edge, its word above the home
/// bar. Softly to a lighter blue and back while it can be tapped, as the
/// other offers' bar; still with reduced motion.
class _MatchBar extends StatefulWidget {
  const _MatchBar({super.key, required this.claiming, required this.onTap});

  final bool claiming;
  final VoidCallback? onTap;

  static const Color blue = Color(0xFF058CFF);

  @override
  State<_MatchBar> createState() => _MatchBarState();
}

class _MatchBarState extends State<_MatchBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_MatchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final on =
        widget.onTap != null &&
        !widget.claiming &&
        !MediaQuery.disableAnimationsOf(context);
    if (on == _breath.isAnimating) return;
    if (on) {
      _breath.repeat(reverse: true);
    } else {
      _breath
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final says = widget.claiming ? tr.offerMatching : tr.offerMatch;
    final word = 72 + (256 / 3 - 72) * ReservationRequestSheet._airOf(context);
    // 100 with the iPhone's 34 pt bottom edge.
    final edge = math.max(0.0, MediaQuery.paddingOf(context).bottom - 58 / 3);
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      liveRegion: widget.claiming,
      label: says,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        key: const ValueKey<String>('reservation-radar-touch-target'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _breath,
          builder: (context, child) => ColoredBox(
            key: const ValueKey<String>('offer-action-bar'),
            color: Color.lerp(
              _MatchBar.blue,
              OfferLook.acceptLight,
              Curves.easeInOut.transform(_breath.value),
            )!,
            child: child,
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: edge),
            child: SizedBox(
              height: word,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    says,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 68 / 3,
                      height: 1.24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.32,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The flat picture right of the fare (owner 24 Dec 11:47: wbook-dark for
/// an airport ride, wbook7 for the others). Airport rides combine the plane
/// (left) with the traveller walking with a bag (right), as in wres9.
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
          alignment: Alignment.centerRight,
          colorMapper: _colors,
        ),
        ReservationPicture.calendar => SvgPicture.asset(
          AppAssets.reservationCalendar,
          key: key,
          fit: BoxFit.contain,
          alignment: Alignment.centerRight,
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
                  top: h * .11,
                  width: w * 210 / 392,
                  height: h * .64,
                  child: SvgPicture.asset(
                    AppAssets.reservationAircraft,
                    fit: BoxFit.contain,
                    colorMapper: _plane,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  width: w * 172 / 392,
                  height: h,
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
