part of 'scheduled_rides.dart';

// Base job B8 (2026-11-04): moved word for word out of scheduled_rides.dart
// (no behaviour change).

class _ScheduledRideDetailsScreen extends StatelessWidget {
  const _ScheduledRideDetailsScreen({required this.ride});

  final _ScheduledRide ride;

  static const _gap = SizedBox(height: 9.1);

  @override
  Widget build(BuildContext context) {
    final row = ScheduledRideStore.serverRow(ride.id);
    return MoveraPage(
      title: ride.accepted && ride.id.isEmpty
          ? tr.schedSampleReservation
          : tr.schedReservationDetails,
      onBack: () => _popScheduledRoute<void>(context),
      bottom: _buildBottomAction(context),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          if (row != null && row.asksToKeep) ...[_KeepCard(ride: row), _gap],
          // Without a time to leave (no road time on the server) a late ride
          // still has its start.
          if (row != null &&
              row.accepted &&
              (row.leaveAt != null ||
                  !row.scheduledAt.isAfter(ScheduledRideStore._now)))
            LeaveCountdown(
              leaveAt: row.leaveAt ?? row.scheduledAt,
              pickupAt: row.scheduledAt,
              rideId: row.tripId,
              startableAt: row.mustBeOnlineAt,
              // What the server planned: pickup − drive − leaveAt.
              earlyMin:
                  (row.scheduledAt
                          .difference(row.leaveAt ?? row.scheduledAt)
                          .inSeconds -
                      (row.driveSeconds ?? 0)) ~/
                  60,
            ),
          _buildRouteMap(context),
          _buildHero(context, row),
          _gap,
          _buildRouteCard(context),
          const SizedBox(height: 9.8),
          MoveraSection(ride.accepted ? tr.schedBeforeThisRide : tr.goodToKnow),
          const SizedBox(height: 5),
          _buildPlanCard(context),
          if (ride.accepted) ...[_gap, _buildCommitmentCard()],
        ],
      ),
    );
  }

  Widget _buildRouteMap(BuildContext context) {
    final route = ride.route;
    // Live test 2026-11-03 HIGH 3: a real booking shows the real map with
    // its road route (the same map as the Home popup and the route screen),
    // never the illustrated sample.
    final real = route != null && ride.id.isNotEmpty;
    final way = airportWayOf(route);
    return SizedBox(
      key: real ? const ValueKey<String>('scheduled-details-real-map') : null,
      height: 143.4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (real)
            _RealReservationMap(request: route)
          else
            CustomPaint(
              painter: _BookedRoutePreviewPainter.of(
                route,
                night: Theme.of(context).brightness == Brightness.dark,
              ),
            ),
          PositionedDirectional(
            start: 11.7,
            end: 11.7,
            top: 11.7,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (way != null) AirportPill(way),
                if (!real) RidePill(tr.schedIllustrativeRoute, grey: true),
              ],
            ),
          ),
          // Tapping the map opens the same full route screen as the Home
          // reservation popup (notes R26).
          if (route != null) ...[
            const PositionedDirectional(
              end: 11.7,
              bottom: 11.1,
              child: OpenMapMark(),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  label: tr.schedViewRoute,
                  button: true,
                  child: InkWell(
                    key: const ValueKey<String>('scheduled-route-open'),
                    onTap: () => _openBookedRoute(context, route),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context, ServerReservation? row) => MoveraBand(
    separator: MoveraSeparator.text,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(15.64, 9.8, 15.64, 6.5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                KeepWordsText(
                  ride.price,
                  style: MoveraPageText.style(
                    21.5,
                    color: MoveraTokens.of(context).text,
                    weight: FontWeight.w700,
                    line: 26,
                    spacing: -.5,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (ride.route?.fareBoost case final boost?)
                      RidePill(boost),
                    RidePill(
                      ride.accepted
                          ? (ride.id.isEmpty
                                ? tr.schedDemoAccepted
                                : tr.schedAcceptedBadge)
                          : tr.schedAvailable,
                    ),
                  ],
                ),
              ],
            ),
            KeepWordsText(
              ride.when,
              style: MoveraPageText.style(
                14.3,
                color: MoveraTokens.of(context).profileMeta,
                line: 20,
              ),
            ),
            if (row != null && row.paysInCar) _PayInCarLine(row: row),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(15.64, 5.9, 15.64, 8.5),
        child: Row(
          children: [
            RideCar(ride.category, width: 45.6),
            const SizedBox(width: 8.5),
            Expanded(
              child: KeepWordsText(
                ride.facts,
                style: MoveraPageText.style(
                  14.3,
                  color: MoveraTokens.of(context).profileMeta,
                  line: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildRouteCard(BuildContext context) => MoveraBand(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 9.8),
        child: RideRail(
          edge: 17.6,
          dot: 9.1,
          gap: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (label, address) in [
                (tr.pickup, ride.pickup),
                (tr.dropOff, ride.destination),
              ]) ...[
                KeepWordsText(
                  label,
                  style: MoveraPageText.style(
                    12.1,
                    color: MoveraTokens.of(context).textSecond,
                    line: 16,
                  ),
                ),
                KeepWordsText(
                  address,
                  style: MoveraPageText.style(
                    15.3,
                    color: MoveraTokens.of(context).text,
                    weight: FontWeight.w500,
                    line: 19.5,
                  ),
                ),
                if (label == tr.pickup) const SizedBox(height: 4.2),
              ],
            ],
          ),
        ),
      ),
    ],
  );

  /// From the words of the row (168 px in wsd1).
  static Widget _planLine(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(start: 54.7, end: 15.64),
    child: Divider(
      height: .98,
      thickness: .98,
      color: MoveraTokens.of(context).line,
    ),
  );

  Widget _buildPlanCard(BuildContext context) => MoveraBand(
    separator: MoveraSeparator.none,
    children: [
      _PlanRow(
        icon: MoveraIcon.alarm,
        title: tr.schedBeReadyEarly,
        body: tr.schedGoOnlineMinBefore('${_onlineBefore()}'),
      ),
      _planLine(context),
      _PlanRow(
        icon: MoveraIcon.routing2,
        title: tr.schedTripsOnTheWay,
        body: ScheduledRideRules.current.towardPickupBeforeRide
            ? tr.schedOnlyTripsToward
            : tr.schedStillReceiveRides,
      ),
      _planLine(context),
      _PlanRow(
        icon: MoveraIcon.calendar,
        title: tr.schedPlansChanged,
        // W1: the preview words are the demo's only, never live.
        body: ride.accepted || LiveDriverServices.active
            ? tr.schedDriversNeverPay(_freeCancelLine(ride.route))
            : tr.schedLocalPreviewCancel,
      ),
    ],
  );

  /// Minutes to be online before pickup for this kind of ride (Q10 S4).
  int _onlineBefore() {
    final route = ride.route;
    final rules = ScheduledRideRules.current;
    return route == null
        ? rules.ruleFor(ScheduledRideKind.normal).onlineBeforeMinutes
        : SmartGap.ruleOf(route, rules).onlineBeforeMinutes;
  }

  Widget _buildCommitmentCard() => MoveraBand(
    children: [
      _PlanRow(
        icon: MoveraIcon.bell,
        title: tr.schedReservedForYou,
        body: tr.schedKeepInAccepted,
      ),
    ],
  );

  Widget _buildBottomAction(BuildContext context) => MoveraBottomBar(
    color: MoveraTokens.of(context).surfaceRaised,
    child: ride.accepted
        ? MoveraButton.white(
            label: tr.schedCancelReservation,
            height: 48.9,
            onTap: () => _showCancelReasons(context),
          )
        : MoveraButton(
            label: tr.schedAcceptPrice(ride.price),
            height: 48.9,
            onTap: () =>
                _popScheduledRoute(context, _ScheduledRideAction.accepted),
          ),
  );

  Future<void> _showCancelReasons(BuildContext context) async {
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final reason = await showMoveraSheet<CancelReason>(
      context: context,
      title: tr.whyAreYouCancellingQuestion,
      builder: (sheetContext) => _CancelReasonSheet(ride: ride.route),
    );

    if (reason == null ||
        !context.mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final confirmed = await showMoveraSheet<bool>(
      context: context,
      title: tr.schedCancelThisReservation,
      builder: (sheetContext) => _AtFreeCancelEnd(
        ride: ride.route,
        child: () => _CancelConfirmationSheet(reason: reason, ride: ride.route),
      ),
    );

    if (confirmed == true && context.mounted) {
      ScheduledRideStore.lastGiveBackReason = reason.code;
      // L-c (owner 2026-11-06): every give-back counts.
      _popScheduledRoute(context, _ScheduledRideAction.cancelled);
    }
  }
}

/// A row of "Good to know": it is only read, never opened.
class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.icon, required this.title, required this.body});

  final MoveraIcon icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(15.64, 6.5, 15.64, 6.5),
    child: Row(
      children: [
        MoveraPageIcon(icon, size: 26),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KeepWordsText(
                title,
                style: MoveraPageText.style(
                  15,
                  color: MoveraTokens.of(context).text,
                  weight: FontWeight.w500,
                  line: 19.5,
                ),
              ),
              KeepWordsText(
                body,
                style: MoveraPageText.style(
                  12.7,
                  color: MoveraTokens.of(context).schedNoteBody,
                  line: 16.3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// v0.18.179: the full route screen of a booked ride draws its stored
/// route (or the two pins only), never a route request and never a
/// straight line, not even for the first frame.
void _openBookedRoute(BuildContext context, ReservationRequestPreview route) {
  final points = bookedRoutePoints(route);
  openReservationRoute(
    context,
    route,
    route: Future<List<GeoPoint>>.value(points),
  );
}
