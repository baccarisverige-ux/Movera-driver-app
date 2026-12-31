import 'dart:async';

import 'package:movera/core/support/support_trip.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/common/chat/call_window_gate.dart';
import 'package:movera/presentation/common/chat/trip_call.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/history/short_trip_id.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/ratings/dont_match_again.dart';
import 'package:movera/core/ratings/rider_rating.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/guest_name_block.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';
import 'package:movera/widgets/movera_page.dart';

/// Ride completed: the menu pages' shared page (wdone7). Trip total,
/// rating, route, the trip's rows, Call rider and Done. After Done the
/// driver is back on Home, online.
class DriverRideCompleted extends StatefulWidget {
  const DriverRideCompleted({
    super.key,
    this.tripId,
    this.waybillRepository,
    this.sessionController,
    this.activeRideRepository,
    this.nextRide,
    this.nextRideLater,
    this.paidByCash,
    this.paymentMethod,
    this.ratingSender,
    this.ratingAllowed = true,
    this.receiptNumber,
    this.cashCollected,
    this.onHelp,
    this.loadDetails,
  });

  /// The trip that ended; Done ends only this one in the session.
  final String? tripId;
  final WaybillRepository? waybillRepository;
  final DriverSessionController? sessionController;
  final ActiveRideRepository? activeRideRepository;
  final Widget? nextRide;

  /// Finder A4: the next trip still being looked up on the server when the
  /// trip ended (null: none). Done waits for it only if it is still coming.
  final Future<Widget?>? nextRideLater;

  /// True for a cash trip, false for one paid in the app (card, Apple Pay
  /// …); null shows a dash.
  final bool? paidByCash;

  /// Contract v0.18.223 `cardPayments.driverApp`: the server's wire
  /// paymentMethod; card / apple_pay / google_pay names the method and
  /// says "Paid by card – collect nothing".
  final String? paymentMethod;

  /// Contract v0.9.0: sends the rating of the rider (stars, tags, comment).
  /// Defaults to the live build's client; the demo sends nothing.
  final RiderRatingSender? ratingSender;

  /// v0.18.10 `finish.ratingAllowed`: false hides the stars.
  final bool ratingAllowed;

  /// Contract v0.18.209 `moveraCredit.receiptNumber` (owner 2026-12-11):
  /// the running receipt number of this paid end (`finish.receiptNumber`),
  /// printed on the trip end; null hides the row (older trip or server).
  final String? receiptNumber;

  /// On a cash trip, the cash the driver took, as the collect page showed
  /// it: the fare less the rider's wallet part and Movera's credit. Null or
  /// no amount: the server's trip details say it, else there is no row.
  final String? cashCollected;

  /// "Get help with the trip": today's trip help ([openTripHelp]); a test
  /// gives its own.
  final Future<void> Function(BuildContext context, String tripId)? onHelp;

  /// Order 12:39 UTC 24 Dec: Date, Ended at, Minutes and Distance come from
  /// the server's trip details after the ride ends (default:
  /// GET /api/v1/driver/trips/{id}/details), never the offer's estimate.
  final Future<TripDetailsResult> Function(String tripId)? loadDetails;

  @override
  State<DriverRideCompleted> createState() => _DriverRideCompletedState();
}

class _DriverRideCompletedState extends State<DriverRideCompleted> {
  double _rating = 0;

  /// Fix job 10 (v0.18.43 §64): "Don't match me with this rider again".
  bool _dontMatch = false;
  final Set<String> _tags = <String>{};
  final TextEditingController _comment = TextEditingController();
  late final RiderRatingSender _ratings =
      widget.ratingSender ?? RiderRatingSender.fromApp();

  /// driver-u153: 'Rating not sent' shows once, not once per drag update.
  bool _ratingNoticeShown = false;
  bool _finishing = false;
  late final WaybillRepository _waybills;

  WaybillRecord? get _record => _waybills.last;

  @override
  void initState() {
    super.initState();
    _waybills = widget.waybillRepository ?? InMemoryWaybillRepository.instance;
    final id = widget.tripId ?? _record?.tripId;
    if (id != null) unawaited(_readDetails(id));
  }

  /// The server's trip details of the ride that ended; null while they load
  /// or when the server has none (an older server, offline): no rows then.
  DriverTripDetails? _details;

  Future<void> _readDetails(String tripId) async {
    final result = await (widget.loadDetails ?? loadDriverTripDetails)(tripId);
    if (!mounted || result is! TripDetailsLoaded) return;
    if (result.details.tripId != tripId) return;
    setState(() => _details = result.details);
  }

  /// The "Du är online" strip never pops the ride-completed screen.
  Route<dynamic>? _stripStop;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _stripStop) {
      DriverOnlineStrip.releaseStop(_stripStop);
      _stripStop = route;
      DriverOnlineStrip.stopAt(route);
    }
  }

  @override
  void dispose() {
    DriverOnlineStrip.releaseStop(_stripStop);
    _comment.dispose();
    super.dispose();
  }

  /// Done: a rating the driver gave goes to Movera first (owner, part 3).
  /// It is optional, so a failed send says so and the driver goes on.
  Future<void> _done() async {
    if (!mounted || _finishing || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final tripId = _record?.tripId;
    if (_rating >= 1 && tripId != null && _ratings.live) {
      setState(() => _finishing = true);
      final outcome = await _ratings.send(
        tripId: tripId,
        stars: _rating.round(),
        tags: [
          for (final tag in RiderRatingTags.aboutRider)
            if (_tags.contains(tag)) tag,
        ],
        comment: _comment.text,
        dontMatchAgain:
            _dontMatch && DontMatchAgain.current.offeredAt(_rating.round()),
      );
      if (!mounted) return;
      if (outcome == RiderRatingOutcome.failed) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr.ratingCouldNotSend)));
      }
      setState(() => _finishing = false);
    }
    _finish();
  }

  void _finish() {
    if (!mounted || _finishing || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _finishing = true);
    final navigator = Navigator.of(context);
    final nextRide = widget.nextRide;
    // R13-5: the driver always stays online after a trip. Only holding the
    // radar or the missed-offers rule takes them offline; endTrip() keeps
    // that rule's offline-after-trip and a suspension.
    widget.sessionController?.stayOnlineAfterTrip(widget.tripId);
    final later = widget.nextRideLater;
    if (nextRide == null && later != null) {
      unawaited(
        later.then((ride) {
          if (!mounted) return;
          if (ModalRoute.of(context)?.isCurrent != true) {
            setState(() => _finishing = false);
            return;
          }
          _leave(navigator, ride);
        }),
      );
      return;
    }
    _leave(navigator, nextRide);
  }

  void _leave(NavigatorState navigator, Widget? nextRide) {
    if (nextRide != null) {
      _waybills.promoteNextToCurrent();
      navigator.pushReplacement(BottomToTopTransition(nextRide));
      return;
    }
    _waybills.clearNext();
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }

    navigator.pushReplacement(
      BottomToTopTransition(
        DriverHome(
          initialOnline: widget.sessionController?.isOnline ?? true,
          waybillRepository: _waybills,
          sessionController: widget.sessionController,
          activeRideRepository: widget.activeRideRepository,
        ),
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static (String, String) _split(String text) {
    final comma = text.indexOf(',');
    if (comma <= 0) {
      return (text.trim(), '');
    }
    return (text.substring(0, comma).trim(), text.substring(comma + 1).trim());
  }

  /// RIDE COMPLETED (approved 11:58 UTC 24 Dec, wdone7.png): the menu
  /// pages' shared parts, title only (no back, no X), the grey middle that
  /// scrolls, Call rider and Done fixed. Money: only Trip total (what the
  /// rider pays). A fact the app does not have = no row, never a dash or a
  /// guess. Today's cases stay in this look: stars with tags, comment and
  /// "don't match again", the guest line, the ended-early line, "collect
  /// nothing" for a card, the tip note and the earlier fee.
  @override
  Widget build(BuildContext context) {
    final record = _record;
    final rider = record?.riderName ?? tr.rider;
    // D2 (v0.18.205): the person picked up (the guest, else the rider);
    // the rating and the call stay with the account holder ([rider]).
    final guest = record?.guestName;
    final passenger = guest ?? rider;
    final issued = record?.issuedAt;
    final when = issued == null
        ? tr.justNow
        : '${_two(issued.hour)}:${_two(issued.minute)}';

    final page = MoveraPage(
      title: tr.rideCompleted,
      backButton: false,
      closeButton: false,
      bottom: MoveraBottomBar(
        color: MoveraTokens.of(context).surfaceRaised,
        child: _buttons(record),
      ),
      // The rows give their value at most half of the screen's width; the
      // page tells them its own width (the same on a phone, narrower on a
      // test surface or a window), so a long value ("Movera partner
      // vehicle") wraps instead of running out of the row.
      body: LayoutBuilder(
        builder: (context, box) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(box.maxWidth, MediaQuery.sizeOf(context).height),
          ),
          child: _body(record, rider, passenger, guest, when),
        ),
      ),
    );
    // Back (Android, browser) takes the same exit as Done: the trip ends
    // and a secured next trip opens. A plain pop left the session on
    // trip, so Home could never go online again (driver-u149/u150).
    // _finish runs once; a second Back while it leaves does nothing.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: page,
    );
  }

  Widget _body(
    WaybillRecord? record,
    String rider,
    String passenger,
    String? guest,
    String when,
  ) => SingleChildScrollView(
    key: const PageStorageKey<String>('ride-completed-scroll'),
    physics: const ClampingScrollPhysics(),
    padding: const EdgeInsets.only(bottom: 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 13),
        MoveraInset(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeepWordsText(
                '$passenger · $when',
                textKey: const ValueKey<String>('ride-completed-subtitle'),
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  14.5,
                  weight: FontWeight.w500,
                  color: MoveraTokens.of(context).doneGrey,
                ),
              ),
              if (guest != null)
                KeepWordsText(
                  tr.guestOfName(GuestNameBlock.firstOf(rider)),
                  textKey: const ValueKey<String>('ride-completed-guest-of'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    13,
                    weight: FontWeight.w600,
                    color: MoveraTokens.of(context).guestGrey,
                  ),
                ),
              if (record?.endedEarlyBy case final by?) ...[
                const SizedBox(height: 6),
                KeepWordsText(
                  '${tr.g8EndedEarly} · '
                  '${by == 'rider' ? tr.g8RiderEnded : tr.g8DriverEnded}',
                  textKey: const ValueKey<String>('ride-completed-early'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    13.5,
                    weight: FontWeight.w700,
                    color: MoveraTokens.of(context).doneEarly,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 11),
        MoveraBand(children: [_money(record)]),
        if (widget.ratingAllowed) ...[
          const SizedBox(height: _gap),
          MoveraBand(children: [_stars(rider)]),
        ],
        if (record != null) ...[
          const SizedBox(height: _gap),
          MoveraBand(
            key: const ValueKey<String>('ride-completed-route'),
            children: [
              _place(MoveraIcon.mapPoint, record.pickup),
              _place(MoveraIcon.flag, record.dropoff),
            ],
          ),
        ],
        const SizedBox(height: _gap),
        MoveraBand(
          key: const ValueKey<String>('ride-completed-facts'),
          children: [
            ..._facts(),
            _FitRow(
              icon: MoveraIcon.user,
              title: tr.passenger,
              value: passenger,
            ),
          ],
        ),
        ..._payment(record),
        ..._ride(record),
        const SizedBox(height: _gap),
        MoveraBand(
          children: [
            if (record != null)
              _FitRow(
                key: const ValueKey<String>('ride-completed-waybill'),
                icon: MoveraIcon.documentText,
                title: tr.waybill,
                value: tr.open,
                onTap: () => showMoveraWaybillSheet(
                  context,
                  record,
                  title: tr.lastWaybill,
                ),
              ),
            if (widget.receiptNumber case final number?)
              _FitRow(
                key: const ValueKey<String>('ride-completed-receipt-number'),
                icon: MoveraIcon.billCheck,
                title: tr.receiptNumberLabel,
                value: number,
              ),
            if (record != null)
              _FitRow(
                icon: MoveraIcon.hashtag,
                title: tr.tripId,
                value: shortTripId(record.tripId),
              ),
            if (record != null)
              MoveraRow(
                key: const ValueKey<String>('ride-completed-help'),
                icon: MoveraIcon.questionCircle,
                title: tr.tripDetailsGetHelp,
                onTap: () =>
                    widget.onHelp?.call(context, record.tripId) ??
                    openTripHelp(context, SupportTrip.ofWaybill(record)),
              ),
          ],
        ),
      ],
    ),
  );

  static const double _gap = 22;
  static const Color _starOn = Color(0xFFF2A12E);

  /// Date, Ended at, Minutes and Distance, from the server's trip details
  /// (the picture's order); a value the server does not send = no row.
  List<Widget> _facts() {
    final d = _details;
    if (d == null) return const [];
    final ended = d.endedAt;
    final seconds = d.durationSeconds;
    final meters = d.distanceMeters;
    return [
      if (ended != null) ...[
        _FitRow(
          key: const ValueKey<String>('ride-completed-date'),
          icon: MoveraIcon.calendar,
          title: tr.rcDateLabel,
          value: DriverDates.dayMonthYear(ended),
        ),
        _FitRow(
          key: const ValueKey<String>('ride-completed-ended-at'),
          icon: MoveraIcon.clockCircle,
          title: tr.rcEndedAtLabel,
          value: DriverDates.time(ended),
        ),
      ],
      if (seconds != null)
        _FitRow(
          key: const ValueKey<String>('ride-completed-minutes'),
          icon: MoveraIcon.stopwatch,
          title: tr.rcMinutesLabel,
          value: tr.tripDetailsMinutes((seconds / 60).round()),
        ),
      // Trip details' "9,4 km": one decimal, in the driver's language.
      if (meters != null)
        _FitRow(
          key: const ValueKey<String>('ride-completed-distance'),
          icon: MoveraIcon.route,
          title: tr.rcDistanceLabel,
          value:
              '${NumberFormat('0.0', tr.localeName).format(meters / 1000)} km',
        ),
    ];
  }

  /// A stop: the street, its area grey at the end.
  Widget _place(MoveraIcon icon, String text) {
    final (street, area) = _split(text);
    return _FitRow(
      icon: icon,
      title: street,
      value: area.isEmpty ? null : area,
    );
  }

  /// Payment and, only when paid in cash, the cash collected (never the
  /// fare: a wallet or Movera may have paid a part). A card names its method and says
  /// "collect nothing" under it, as today. Unknown: no band.
  List<Widget> _payment(WaybillRecord? record) {
    final card =
        widget.paidByCash != true && isCardPaymentMethod(widget.paymentMethod);
    final method = switch (widget.paidByCash) {
      true => tr.cash,
      false when card => paymentMethodText(widget.paymentMethod),
      false => tr.inApp,
      null => null,
    };
    if (method == null) return const [];
    final settled = widget.cashCollected;
    final collected = widget.paidByCash != true
        ? null
        : (settled == null ? null : Money.parseLabel(settled)) ??
              _details?.summary.cashCollected;
    return [
      const SizedBox(height: _gap),
      MoveraBand(
        key: const ValueKey<String>('ride-completed-payment'),
        children: [
          MoveraRow(
            icon: MoveraIcon.banknote2,
            title: tr.payment,
            value: method,
            subtitleWidget: card
                ? KeepWordsText(
                    collectNothingText(PaidInApp.of(record?.tripId)),
                    textKey: const ValueKey<String>(
                      'ride-completed-paid-by-card',
                    ),
                    style: MoveraPageText.style(
                      14,
                      weight: FontWeight.w700,
                      color: MoveraTokens.of(context).doneGreen,
                    ),
                  )
                : null,
          ),
          if (collected != null)
            _FitRow(
              key: const ValueKey<String>('ride-completed-cash-collected'),
              icon: MoveraIcon.walletMoney,
              title: tr.cashCollected,
              value: collected.formatted,
            ),
        ],
      ),
    ];
  }

  /// Ride type, vehicle and plate; a vehicle or plate the app does not
  /// have is no row.
  List<Widget> _ride(WaybillRecord? record) {
    if (record == null) return const [];
    final vehicle = record.vehicle.trim();
    final plate = record.licensePlate.trim();
    return [
      const SizedBox(height: _gap),
      MoveraBand(
        children: [
          _FitRow(
            icon: MoveraIcon.starCircle,
            title: tr.rideTypeLabel,
            value: categoryNameText(record.service),
          ),
          if (vehicle.isNotEmpty && vehicle != WaybillRecord.vehicleUnavailable)
            _FitRow(icon: MoveraIcon.car, title: tr.vehicle, value: vehicle),
          if (plate.isNotEmpty && plate != WaybillRecord.plateUnavailable)
            _FitRow(
              icon: MoveraIcon.card2,
              title: tr.licensePlate,
              value: plate,
            ),
        ],
      ),
    ];
  }

  /// What the rider pays (`riderFare`, the server's final fare after a
  /// live finish); null when the record does not have it.
  static Money? _riderFare(WaybillRecord? record) {
    final fare = record?.riderFare;
    if (fare == null) return null;
    final own = Money.parseLabel(record!.fare);
    return Money.parseLabel(fare, currency: own?.currency);
  }

  /// Owner, 11:58 UTC 24 Dec: Trip total only (what the rider pays); the
  /// driver's share and Movera's fee are on the waybill and in Trip
  /// details, not here. Today's earlier-fee line and its note and the tip
  /// note stay. Without the rider's fare (an older save) no amount.
  Widget _money(WaybillRecord? record) {
    final paid = _riderFare(record);
    final debt =
        paid != null && record!.debtCollected?.currency == paid.currency
        ? record.debtCollected
        : null;
    return Padding(
      key: const ValueKey<String>('ride-completed-money'),
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (paid != null) ...[
            KeepWordsText(
              tr.rcTripTotal,
              textAlign: TextAlign.center,
              style: MoveraPageText.style(
                15,
                weight: FontWeight.w500,
                color: MoveraTokens.of(context).doneGrey,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                paid.formatted,
                key: const ValueKey<String>('ride-completed-total'),
                style: MoveraPageText.style(
                  44,
                  color: MoveraTokens.of(context).text,
                  weight: FontWeight.w700,
                  line: 52,
                ).copyWith(letterSpacing: -1.1),
              ),
            ),
          ] else
            KeepWordsText(
              tr.completed,
              textAlign: TextAlign.center,
              style: MoveraPageText.style(
                26,
                color: MoveraTokens.of(context).text,
                weight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 4),
          MoveraInset(child: _chip(record)),
          if (debt != null) ...[
            const SizedBox(height: 10),
            MoveraValueRow(
              label: tr.g8DebtLine,
              value: '−${debt.formatted}',
              valueKey: const ValueKey<String>('ride-completed-debt'),
              second: tr.fixJob0DebtNote,
              secondKey: const ValueKey<String>('ride-completed-debt-note'),
            ),
          ],
          if (record?.tip case final tipInfo?) ...[
            const SizedBox(height: 8),
            MoveraInset(
              child: KeepWordsText(
                tipInfo.text,
                textKey: const ValueKey<String>('ride-completed-tip-note'),
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  13.5,
                  color: MoveraTokens.of(context).doneGrey,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The category badge (dark, white words) and where the ride came from.
  Widget _chip(WaybillRecord? record) {
    final source = record != null && record.source.trim().isNotEmpty
        ? record.sourceText
        : null;
    return Wrap(
      key: const ValueKey<String>('ride-completed-chip'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF55585F),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              categoryNameText(record?.service ?? 'Movera'),
              style: MoveraPageText.style(
                14,
                weight: FontWeight.w600,
                line: 23,
                color: Colors.white,
              ),
            ),
          ),
        ),
        if (source != null)
          Text(
            source,
            style: MoveraPageText.style(
              14.5,
              weight: FontWeight.w500,
              color: MoveraTokens.of(context).doneGrey,
            ),
          ),
      ],
    );
  }

  Widget _starIcon(String asset, Color color) => SvgPicture.asset(
    asset,
    width: 40,
    height: 40,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );

  Widget _stars(String rider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15.64, 14, 15.64, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeepWordsText(
            tr.rateRider(rider),
            textAlign: TextAlign.center,
            style: MoveraPageText.style(
              16,
              color: MoveraTokens.of(context).text,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          // Q37/Q38: optional, whole stars 1–5; Done without a rating skips.
          // Live G8 a11y: each star is a named button ("3 of 5 stars").
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RatingBar.builder(
                initialRating: _rating,
                minRating: 1,
                allowHalfRating: false,
                glow: false,
                itemCount: 5,
                // The picture's 38 pt stars 55 pt apart; the touch area is
                // the star's box, so most of the gap belongs to a star.
                itemSize: 40,
                itemPadding: const EdgeInsets.symmetric(horizontal: 7),
                itemBuilder: (context, index) => Semantics(
                  key: ValueKey<String>('rider-rating-star-${index + 1}'),
                  button: true,
                  selected: index < _rating.round(),
                  label: tr.g8StarLabel(index + 1),
                  child: index < _rating.round()
                      ? _starIcon(AppAssets.offerStar, _starOn)
                      : _starIcon(
                          AppAssets.solarStar,
                          MoveraTokens.of(context).doneStarOff,
                        ),
                ),
                onRatingUpdate: (rating) {
                  setState(() {
                    _rating = rating;
                    // More stars than the tick allows clear it (fix job 10).
                    if (!DontMatchAgain.current.offeredAt(rating.round())) {
                      _dontMatch = false;
                    }
                  });
                  // Only the demo says the rating is not sent; live sends
                  // it on Done.
                  if (_ratingNoticeShown || _ratings.live) return;
                  _ratingNoticeShown = true;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(tr.ratingNotSentDemo)));
                },
                updateOnDrag: true,
              ),
            ),
          ),
          // Fix job 10 (v0.18.43 §64, owner "Never told"): only at a low
          // rating.
          if (DontMatchAgain.current.offeredAt(_rating.round()))
            CheckboxListTile(
              key: const ValueKey<String>('dont-match-again'),
              value: _dontMatch,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(
                tr.dontMatchRiderAgain,
                style: MoveraPageText.style(
                  14,
                  color: MoveraTokens.of(context).text,
                ),
              ),
              onChanged: (value) => setState(() => _dontMatch = value ?? false),
            ),
          // Contract v0.9.0: optional tags and comment once a star is given.
          if (_rating >= 1) ...[
            const SizedBox(height: 14),
            Wrap(
              key: const ValueKey<String>('rider-rating-tags'),
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in RiderRatingTags.aboutRider)
                  MoveraChoiceChip(
                    key: ValueKey<String>('rider-rating-tag-$tag'),
                    label: RiderRatingTags.label(tag),
                    selected: _tags.contains(tag),
                    onTap: () => setState(() {
                      if (!_tags.remove(tag)) _tags.add(tag);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            MoveraField(
              key: const ValueKey<String>('rider-rating-comment'),
              label: tr.ratingCommentOptional,
              controller: _comment,
              maxLength: RiderRatingTags.commentMaxLength,
              minLines: 1,
              maxLines: 3,
            ),
          ],
        ],
      ),
    );
  }

  /// Call rider (only inside the call window, as today) and Done, side by
  /// side; from large text one under the other.
  Widget _buttons(WaybillRecord? record) {
    final large = isLargeText(context);
    final done = MoveraButton(
      key: const ValueKey<String>('ride-completed-done'),
      label: tr.done,
      height: 50,
      onTap: _finishing ? null : _done,
    );
    // v0.18.38 §62 (fix job 8, owner G15): the rider can be called in the
    // app for a while after the drop-off. v0.18.113 BQ-S13 (owner "Keep
    // call open for 1 hour but not chat"): shown only until the server's
    // callOpenUntil, then hidden by itself.
    final canCall = record != null && LiveDriverServices.instance != null;
    Widget call() => MoveraButton.grey(
      key: const ValueKey<String>('ride-completed-call'),
      label: tr.callRider,
      icon: MoveraIcon.phone,
      onTap: () => callRider(
        context,
        tripId: record!.tripId,
        riderName: record.riderName,
        // Above the Call rider and Done buttons, never over them.
        snackBar: (text) => SnackBar(
          content: ButtonLabel(text),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            MediaQuery.paddingOf(context).bottom + 16 + 50 + 9 + 50 + 12,
          ),
        ),
      ),
    );
    Widget gated(Widget child) => canCall
        ? CallWindowGate(tripId: record.tripId, child: child)
        : const SizedBox.shrink();
    Widget column() => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        gated(
          Padding(padding: const EdgeInsets.only(bottom: 9), child: call()),
        ),
        done,
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: large || !canCall
          ? column()
          : LayoutBuilder(
              builder: (context, box) {
                // Call rider keeps its words whole: the picture's share
                // (100 : 135) when they fit, else the room they need,
                // else one under the other (sv "Ring resenären", 320 wide).
                final need = _callWidth(context);
                final room = box.maxWidth - 12;
                final share = room * 100 / 235;
                if (need > room - _doneLeast) return column();
                return Row(
                  children: [
                    gated(
                      need <= share
                          ? Expanded(
                              flex: 100,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: call(),
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: SizedBox(width: need, child: call()),
                            ),
                    ),
                    Expanded(flex: 135, child: done),
                  ],
                );
              },
            ),
    );
  }

  /// The least room for Done beside Call rider.
  static const double _doneLeast = 110;

  /// The width Call rider needs for its icon and its words on one line.
  double _callWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: tr.callRider,
        style: MoveraPageText.button.copyWith(
          color: MoveraTokens.of(context).text,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final words = painter.width;
    painter.dispose();
    // Button padding 18 + 18, icon 20 and its gap 8.5, and a little air.
    return words + 36 + 28.5 + 4;
  }
}

/// A row of the shared parts whose value stands under its words when the
/// longest word of its title would not fit beside the value (a long word
/// at 320 wide, or Swedish and French at text 1.3 to 1.5): the same place
/// the shared row gives the value from text 1.6, so no word is broken.
/// Otherwise the shared row as it is.
class _FitRow extends StatelessWidget {
  const _FitRow({
    super.key,
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
  });

  final MoveraIcon icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  /// The shared row's room round the words: its side padding, the icon
  /// and the gap after it, the gap before the value and after it, and a
  /// chevron with its gap when the row can be tapped.
  static const double _sides = 15.64 * 2 + 27.4 + 15 + 12 + 2.6;
  static const double _chevron = 9 + 8;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    if (value == null || isLargeText(context)) {
      return MoveraRow(icon: icon, title: title, value: value, onTap: onTap);
    }
    final width = MediaQuery.sizeOf(context).width;
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final words = title.split(RegExp(r'\s+'));
    final longest = words
        .map(
          (w) => measure(
            w,
            MoveraPageText.row.copyWith(color: MoveraTokens.of(context).text),
          ),
        )
        .fold<double>(0, (a, b) => a > b ? a : b);
    final shown = measure(
      value,
      MoveraPageText.value.copyWith(color: MoveraTokens.of(context).textSecond),
    );
    final valueRoom = shown + 12 + 2.6 > width * .5 ? width * .5 : shown;
    final room = width - _sides - valueRoom - (onTap == null ? 0 : _chevron);
    if (longest <= room) {
      return MoveraRow(icon: icon, title: title, value: value, onTap: onTap);
    }
    return MoveraRow(
      icon: icon,
      title: title,
      onTap: onTap,
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: KeepWordsText(
          value,
          textKey: const ValueKey<String>('ride-completed-value-under'),
          style: MoveraPageText.value.copyWith(
            color: MoveraTokens.of(context).textSecond,
          ),
        ),
      ),
    );
  }
}
