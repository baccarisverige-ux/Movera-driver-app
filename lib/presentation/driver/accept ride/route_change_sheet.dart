import 'dart:async';

export 'package:movera/core/waybill/waybill_route.dart';

import 'package:flutter/material.dart';
import 'package:movera/core/admin/on_trip_config.dart';
import 'package:movera/core/island/trip_island_controller.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/presentation/driver/accept%20ride/bottom_ask_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

// The trip screen's part file reads the zone's on-trip settings with it.
export 'package:movera/core/admin/on_trip_config.dart';
export 'package:movera/core/admin/ride_check_admin_config.dart';

/// Contract v0.18.9 (owner G7 decision 3, `onTrip.routeChange`): the rider
/// asked for a new drop-off or other stops. The driver reads the new route
/// and the new earnings and answers Accept or Refuse before the time is up;
/// no answer keeps the old route (the server's `expired`).
///
/// Owner 2026-12-25 (route-change-APPROVED.png): a sheet at the bottom edge,
/// white head, grey middle with one white card, white foot with the two
/// buttons. No X: the driver answers, or the time runs out.
class RouteChangeSheet extends StatefulWidget {
  const RouteChangeSheet({
    super.key,
    required this.change,
    required this.maxStops,
    required this.onAnswer,
    this.canRefuse = true,
    this.now = DateTime.now,
    this.driverTotal,
    this.maxHeight = double.infinity,
  });

  /// Up to the ride's black part; what does not fit scrolls.
  final double maxHeight;

  /// The new money as one number (earnings + pickup pay + bonus, G8 Q3),
  /// as the server sent it (`TripRouteChange.driverTotal`);
  /// null = the change's `driverEarnings`.
  final Money? driverTotal;

  final TripRouteChange change;

  /// `booking.maxStops` of the zone, shown next to the stop count.
  final int maxStops;

  /// `routeChange.driverCanRefuse`: off hides Refuse.
  final bool canRefuse;

  /// Accept (true) or Refuse (false); the sheet waits while it runs.
  final Future<void> Function(bool accept) onAnswer;
  final DateTime Function() now;

  @override
  State<RouteChangeSheet> createState() => _RouteChangeSheetState();
}

class _RouteChangeSheetState extends State<RouteChangeSheet> {
  Timer? _ticker;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _answer(bool accept) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onAnswer(accept);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final change = widget.change;
    final left = change.secondsLeft(widget.now().toUtc());
    // Price audit 2026-11-14 gap 16 (contract v0.18.89 §90): only the
    // server's `driverTotal` for the whole trip with the new route; the
    // change's `driverEarnings` alone leaves out the pickup pay and bonus,
    // and nothing is added on the phone. No number: the line is hidden.
    final earnings = widget.driverTotal ?? change.driverTotal;
    final stops = [for (final stop in change.stops) ?stop.address];
    final rows = [
      if (change.dropoff case final drop?)
        _PlaceRow(
          pin: RideSheet.pinPickup,
          label: tr.g7RouteNewDestination,
          address: drop.address,
          addressKey: const ValueKey<String>('route-change-dropoff'),
        ),
      if (stops.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              for (final address in stops)
                _PlaceRow(pin: RideSheet.pinStop, address: address, space: 4),
            ],
          ),
        ),
      if (earnings != null)
        _EarningsRow(earnings: earnings, difference: change.earningsDifference),
    ];
    return BottomAskSheet(
      sheetKey: const ValueKey<String>('route-change-sheet'),
      title: tr.g7RouteAsk,
      titleKey: const ValueKey<String>('route-change-title'),
      bodyHeight: 266,
      maxHeight: widget.maxHeight,
      rows: rows,
      belowCard: _under(change, left),
      buttons: _buttons(left),
    );
  }

  /// The stops, the seconds left and the thin bar of the same time.
  Widget _under(TripRouteChange change, int left) => Padding(
    padding: const EdgeInsets.fromLTRB(_Look.inside, 12.2, _Look.inside, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 2,
          children: [
            Text(
              tr.g7RouteStops(change.stops.length, widget.maxStops),
              key: const ValueKey<String>('route-change-stops'),
              style: _Look.under(context),
            ),
            Text(
              tr.g7RouteSecondsLeft(left),
              key: const ValueKey<String>('route-change-timer'),
              style: _Look.under(context),
            ),
          ],
        ),
        const SizedBox(height: 9.6),
        _TimeBar(part: _partLeft(change, left)),
      ],
    ),
  );

  /// Of the whole time to answer: from the server's two times, else the
  /// zone's seconds.
  double _partLeft(TripRouteChange change, int left) {
    final asked = change.askedAt, by = change.answerBy;
    final whole = asked == null || by == null
        ? OnTripConfig.current.answerSeconds
        : by.difference(asked).inSeconds;
    return whole <= 0 ? 0 : (left / whole).clamp(0.0, 1.0);
  }

  Widget _buttons(int left) {
    final off = _busy || left == 0;
    final accept = RideQuestionPill(
      key: const ValueKey<String>('route-change-accept'),
      label: tr.g7RouteAccept,
      color: RideSheet.blue,
      fontSize: 15.3,
      weight: FontWeight.w700,
      onTap: off ? null : () => unawaited(_answer(true)),
    );
    if (!widget.canRefuse) {
      return SizedBox(width: double.infinity, child: accept);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 7,
            child: RideQuestionPill(
              key: const ValueKey<String>('route-change-refuse'),
              label: tr.g7RouteRefuse,
              color: MoveraTokens.of(context).greyButton,
              ink: MoveraTokens.of(context).text,
              fontSize: 15.3,
              weight: FontWeight.w700,
              onTap: off ? null : () => unawaited(_answer(false)),
            ),
          ),
          const SizedBox(width: 7.9),
          Expanded(flex: 13, child: accept),
        ],
      ),
    );
  }
}

/// The approved picture's sizes (its px x 402 / 920).
abstract final class _Look {
  static const inside = BottomAskSheet.inside;
  static Color _quiet(BuildContext c) => MoveraTokens.of(c).askQuiet;
  static Color _ink(BuildContext c) => MoveraTokens.of(c).text;

  static TextStyle label(BuildContext c) =>
      MoveraPageText.style(12.2, color: _quiet(c), line: 14.8);
  static TextStyle place(BuildContext c) => MoveraPageText.style(
    16.6,
    color: _ink(c),
    weight: FontWeight.w700,
    line: 20.1,
    spacing: -.13,
  );
  static TextStyle sum(BuildContext c) => MoveraPageText.style(
    20.1,
    color: _ink(c),
    weight: FontWeight.w700,
    line: 24.3,
    spacing: -.35,
  );
  static TextStyle more(BuildContext c) => MoveraPageText.style(
    14,
    color: _ink(c),
    weight: FontWeight.w700,
    line: 17,
  );
  static TextStyle under(BuildContext c) =>
      MoveraPageText.style(12.7, color: _quiet(c), line: 15.4);
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.pin,
    required this.address,
    this.label,
    this.addressKey,
    this.space = 14,
  });

  final String pin;
  final String? label, address;
  final Key? addressKey;

  /// Over and under the row.
  final double space;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: _Look.inside, vertical: space),
    child: Row(
      children: [
        SizedBox(width: 22.7, child: Center(child: RideSheet.picture(pin, 22))),
        const SizedBox(width: 12.2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label case final label?)
                KeepWordsText(label, style: _Look.label(context)),
              if (label != null) const SizedBox(height: 1.7),
              KeepWordsText(
                address ?? '',
                textKey: addressKey,
                style: _Look.place(context),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// "New earnings": the sum, and beside it what it is more (green) or less.
class _EarningsRow extends StatelessWidget {
  const _EarningsRow({required this.earnings, required this.difference});

  final Money earnings;
  final Money? difference;

  @override
  Widget build(BuildContext context) {
    final difference = this.difference;
    final more = (difference?.minorUnits ?? 0) > 0;
    final row = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepWordsText(tr.g7RouteNewEarnings, style: _Look.label(context)),
            const SizedBox(height: .9),
            KeepWordsText(
              earnings.formatted,
              textKey: const ValueKey<String>('route-change-earnings'),
              style: _Look.sum(context),
            ),
          ],
        ),
        if (difference != null)
          Container(
            key: const ValueKey<String>('route-change-difference-pill'),
            padding: const EdgeInsets.symmetric(horizontal: 11.4, vertical: 6),
            decoration: BoxDecoration(
              color: more
                  ? MoveraTokens.of(context).routeMoreSoft
                  : MoveraTokens.of(context).greyButton,
              borderRadius: BorderRadius.circular(14.9),
            ),
            child: KeepWordsText(
              signedMoneyLabel(difference),
              textKey: const ValueKey<String>('route-change-difference'),
              style: more
                  ? _Look.more(
                      context,
                    ).copyWith(color: MoveraTokens.of(context).routeMore)
                  : _Look.more(context),
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _Look.inside,
        vertical: 13.1,
      ),
      // Read out as the one sentence it was.
      child: difference == null
          ? MergeSemantics(child: row)
          : Semantics(
              label: tr.g7RouteEarnings(
                earnings.formatted,
                signedMoneyLabel(difference),
              ),
              excludeSemantics: true,
              child: row,
            ),
    );
  }
}

class _TimeBar extends StatelessWidget {
  const _TimeBar({required this.part});

  final double part;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(1.75),
      child: ColoredBox(
        key: const ValueKey<String>('route-change-bar'),
        color: MoveraTokens.of(context).routeBar,
        child: SizedBox(
          height: 3.5,
          child: AnimatedFractionallySizedBox(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            alignment: AlignmentDirectional.centerStart,
            widthFactor: part,
            child: DecoratedBox(
              key: const ValueKey<String>('route-change-bar-left'),
              decoration: BoxDecoration(
                color: RideSheet.blue,
                borderRadius: BorderRadius.circular(1.75),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Contract v0.18.9: the island's one line once the rider's route change
/// has an answer (accepted, refused, expired, withdrawn); null while it
/// still waits for the driver.
String? routeChangeIslandLine(TripRouteChange change) =>
    switch (change.status) {
      // Supervisor 2026-11-20 (owner Q4 "driver updates meter to app price"):
      // an accepted change also says the trip's new price, so the driver
      // sets the meter to it (existing words + the server's amount only).
      'accepted' => _withNewPrice(
        change.answeredBy == 'system'
            ? tr.g7RouteChanged
            : tr.g7RouteAcceptedIsland,
        change,
      ),
      'refused' => tr.g7RouteRefusedIsland,
      'expired' => tr.g7RouteExpiredIsland,
      'withdrawn' => tr.g7RouteWithdrawnIsland,
      _ => null,
    };

/// The picture beside [routeChangeIslandLine].
TripNews routeChangeNews(TripRouteChange change) => switch (change.status) {
  'accepted' when change.answeredBy != 'system' => TripNews.routeAccepted,
  'refused' => TripNews.routeRefused,
  'expired' => TripNews.unanswered,
  _ => TripNews.routeChanged,
};

String _withNewPrice(String line, TripRouteChange change) {
  final total = change.total;
  return total == null ? line : '$line · ${total.formatted}';
}

/// The card's trigger and reason line for the server's "Is everything OK?":
/// the contract's words. No number: the server sends none, and the zone's
/// setting is not what was measured (contract v0.18.233 `textsRule`).
(RideCheckTrigger, RideCheckReason) serverRideCheckReason(
  TripRideCheck check,
) => switch (check.trigger) {
  'off_route' => (
    RideCheckTrigger.offRoute,
    const RideCheckReason(RideCheckReasonKind.offRoute),
  ),
  'dropped_far' => (
    RideCheckTrigger.droppedFar,
    const RideCheckReason(RideCheckReasonKind.droppedFar),
  ),
  _ => (
    RideCheckTrigger.longStop,
    const RideCheckReason(RideCheckReasonKind.longStop),
  ),
};
