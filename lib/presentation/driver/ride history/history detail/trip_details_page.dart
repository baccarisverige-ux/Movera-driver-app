import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_l10n.dart';
import 'package:movera/core/safety/ride_check_log.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/common/chat/trip_call.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/cleaning%20fee/cleaning_fee_link.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_map.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_summary.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_waybill.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/widgets/button_label.dart';

/// The masked /path of a past trip for the Trip details map (owner Q1: never
/// the list record's exact pins); null without the live API or a line.
Future<TripPath?> loadTripDetailsPath(String tripId) async {
  final api = LiveDriverServices.instance?.api;
  return api == null ? null : LiveTripPath(api: api).load(tripId);
}

/// v0.18.226 P1c: the Trip details page (owner 2026-12-16, Rules
/// mockups/receipts-2026-12-16/driver-trip-details-sv-v5-closed / -open /
/// -cancelled). Every address, point and number comes from
/// `GET /driver/trips/{tripId}/details` and the masked /path; the list
/// [record] is used for nothing that shows a place (supervisor R9).
class TripDetailsPage extends StatefulWidget {
  const TripDetailsPage({
    super.key,
    required this.details,
    required this.record,
    this.loadRideChecks,
    this.loadPath,
    this.now,
    this.onHelp,
    this.cleaningClaims,
  });

  final DriverTripDetails details;

  /// The list row it was opened from: its rider name for the call only.
  final TripHistoryRecord record;

  /// Ride checks saved on this phone (R1: preferred over the server's).
  final Future<List<RideCheckRecord>> Function(String tripId)? loadRideChecks;

  /// Tests pass their own masked path (by trip id).
  final Future<TripPath?> Function(String tripId)? loadPath;
  final DateTime Function()? now;

  /// "Få hjälp med resan" and the "?" (tests pass their own).
  final Future<void> Function(BuildContext context, String tripId)? onHelp;

  /// "Report a dirty car" (tests pass their own; null = the live server).
  final CleaningClaimService? cleaningClaims;

  @override
  State<TripDetailsPage> createState() => _TripDetailsPageState();
}

/// Support's writing page with this trip (R8); the Support screen in the
/// demo build (no server tickets). Sent, the conversation opens, and back
/// from there leads here (driver-support-2).
Future<void> openTripHelp(BuildContext context, SupportTrip trip) async {
  final tickets = ServerSupportTickets.fromApp();
  // Job 34: one page for four quick taps on either help button (the writing
  // page reads the topics first).
  await openSingle<void>(
    context,
    () => tickets == null
        ? Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => supportScreen()))
        : openSupportTripHelp(context, tickets: tickets, trip: trip),
  );
}

class _TripDetailsPageState extends State<TripDetailsPage> {
  late final Future<TripPath?> _path = (widget.loadPath ?? loadTripDetailsPath)(
    widget.details.tripId,
  ).catchError((Object _) => null).then(_withPins);

  late final Future<List<RideCheckRecord>> _phoneChecks =
      (widget.loadRideChecks ?? PrefsRideCheckLog().forTrip)(
        widget.details.tripId,
      ).catchError((Object _) => const <RideCheckRecord>[]);

  DriverTripDetails get _d => widget.details;
  DateTime _now() => (widget.now ?? DateTime.now)();

  /// No line from the server: the page's own masked pins.
  TripPath? _withPins(TripPath? path) {
    if (path != null) return path;
    final p = _d.pickup.point, q = _d.dropoff.point;
    return p != null && q != null ? TripPath.pinsOnly(p, q) : null;
  }

  Future<void> _help() =>
      widget.onHelp?.call(context, _d.tripId) ??
      openTripHelp(context, SupportTrip.ofDetails(_d));

  String _locale(BuildContext context) =>
      Localizations.localeOf(context).languageCode;

  /// The grey chip under the amount; null on a plain completed ride.
  String? get _chipText {
    if (_d.endedEarly) return tr.g8EndedEarly;
    if (_d.status == 'completed') return null;
    final status = TripStatusWire.tryParse(_d.status);
    return status == null ? null : tripOutcomeText(status);
  }

  // The new design (wall3 13): the shared header, a white band with the
  // amount, the map and the route, a band of rows (Summary, Ride check,
  // help, cleaning, waybill) and the trip id under it. Same reads, words,
  // keys and handlers.
  @override
  Widget build(BuildContext context) => MoveraPage(
    title: tr.tripDetails,
    onBack: () => popOwned(context),
    action: IconButton(
      key: const ValueKey<String>('trip-details-help-top'),
      tooltip: tr.tripDetailsGetHelp,
      onPressed: _help,
      // Job 35: the "?" is a sign like an icon: held at text 1.5 (its
      // tooltip says the words).
      icon: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: Text(
          '?',
          style: MoveraPageText.style(
            20.9,
            color: MoveraTokens.of(context).text,
            weight: FontWeight.w500,
          ),
        ),
      ),
    ),
    body: SingleChildScrollView(
      key: const ValueKey<String>('trip-details-scroll'),
      padding: const EdgeInsets.only(top: 20, bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoveraBand(
            children: [
              DefaultTextStyle.merge(
                style: MoveraPageText.style(
                  15,
                  color: MoveraTokens.of(context).text,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    _header(context),
                    const SizedBox(height: 12),
                    TripDetailsMapCard(details: _d, path: _path),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          MoveraBand(
            children: [
              MoveraInset(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _route(),
                      if (_d.guestName case final guest?) ...[
                        const SizedBox(height: 8),
                        KeepWordsText(
                          tr.guestOfName(_d.riderFirstName ?? '—').isEmpty
                              ? guest
                              : '$guest · ${tr.guestOfName(_d.riderFirstName ?? '—')}',
                          textKey: const ValueKey<String>('trip-details-guest'),
                          style: MoveraPageText.style(
                            15,
                            color: MoveraTokens.of(context).text,
                          ),
                        ),
                      ],
                      if (_d.callOpenUntil case final until?
                          when _now().isBefore(until))
                        _callButton(),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          MoveraBand(
            separator: MoveraSeparator.full,
            children: [
              MoveraInset(
                child: DefaultTextStyle.merge(
                  style: MoveraPageText.style(
                    15,
                    color: MoveraTokens.of(context).text,
                  ),
                  child: TripDetailsSummaryBlock(details: _d),
                ),
              ),
              if (_d.pickedUp) _rideCheckRow(context),
              _helpRow(),
              CleaningFeeLink(
                tripId: _d.tripId,
                completed: _d.status == 'completed',
                rideEndedAt: _d.endedAt,
                riderFirstName: _d.riderFirstName,
                service: widget.cleaningClaims,
                now: widget.now,
              ),
              if (tripDetailsWaybill(_d) case final waybill?)
                MoveraRow(
                  key: const ValueKey<String>('trip-details-waybill'),
                  title: tr.tripDetailsGetWaybill,
                  onTap: () => showMoveraWaybillSheet(context, waybill),
                ),
            ],
          ),
          const SizedBox(height: 14),
          MoveraInset(child: _footer()),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) {
    final at = _d.startTime;
    final date = DateFormat('d MMMM', _locale(context)).format(at);
    final chip = _chipText;
    final feeOnly = !_d.pickedUp && _d.summary.cancelFee != null;
    return Column(
      key: const ValueKey<String>('trip-details-header'),
      children: [
        Text(
          '${_d.categoryText} · $date · ${DriverDates.time(at)}',
          textAlign: TextAlign.center,
          style: MoveraPageText.style(
            13.7,
            color: MoveraTokens.of(context).textSecond,
          ),
        ),
        KeepWordsText(
          _d.summary.earnings.formatted,
          textKey: const ValueKey<String>('trip-details-amount'),
          textAlign: TextAlign.center,
          style: MoveraPageText.style(
            31.3,
            color: MoveraTokens.of(context).text,
            weight: FontWeight.w700,
            line: 38,
          ),
        ),
        Text(
          feeOnly
              ? tr.tripDetailsYourEarningsCancelFee
              : tr.tripDetailsYourEarnings,
          textAlign: TextAlign.center,
          style: MoveraPageText.style(
            14.3,
            color: MoveraTokens.of(context).textSecond,
          ),
        ),
        if (chip != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey<String>('trip-details-status'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).detailChip,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              chip,
              style: TextStyle(
                color: MoveraTokens.of(context).detailInk,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _near(TripDetailsPlace place) =>
      place.address.isEmpty ? '—' : tr.tripDetailsNear(place.address);

  Widget _routeRow(
    String text,
    String? time, {
    required bool start,
    required Key key,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        SizedBox(
          width: 18,
          child: Center(
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: start
                    ? MoveraTokens.of(context).success
                    : MoveraTokens.of(context).danger,
                shape: start ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: start ? null : BorderRadius.circular(1.5),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          // Job 35 (H2): from text 1.6 the place shows whole, its words
          // never broken inside.
          child: isLargeText(context)
              ? KeepWordsText(
                  text,
                  style: MoveraPageText.style(
                    14.3,
                    color: MoveraTokens.of(context).text,
                  ),
                )
              : Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MoveraPageText.style(
                    14.3,
                    color: MoveraTokens.of(context).text,
                  ),
                ),
        ),
        if (time != null) ...[
          const SizedBox(width: 12),
          Text(
            time,
            style: MoveraPageText.style(
              14.3,
              color: MoveraTokens.of(context).text,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _route() {
    final ended = _d.endedAt;
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _routeRow(
          _near(_d.pickup),
          DriverDates.time(_d.startTime),
          start: true,
          key: const ValueKey<String>('trip-details-pickup'),
        ),
        for (var i = 0; i < _d.stops.length; i++)
          _routeRow(
            _near(_d.stops[i]),
            null,
            start: true,
            key: ValueKey<String>('trip-details-stop-$i'),
          ),
        _routeRow(
          _near(_d.dropoff),
          _d.pickedUp && ended != null ? DriverDates.time(ended) : '—',
          start: false,
          key: const ValueKey<String>('trip-details-dropoff'),
        ),
      ],
    );
    return Column(
      key: const ValueKey<String>('trip-details-route'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            // The thin line from the pickup dot to the drop-off square.
            Positioned(
              left: 8.5,
              top: 24,
              bottom: 24,
              child: SizedBox(
                width: 1,
                child: ColoredBox(color: MoveraTokens.of(context).detailRail),
              ),
            ),
            rows,
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 30, top: 2),
          child: KeepWordsText(
            tr.tripDetailsPrivacyNote,
            textKey: const ValueKey<String>('trip-details-privacy'),
            style: MoveraPageText.style(
              12.4,
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
        ),
      ],
    );
  }

  /// Q2: today's "Ring resenär" button, only inside the call window.
  Widget _callButton() => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: HeightOrMore(
      height: 48,
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const ValueKey<String>('history-call-rider'),
        onPressed: () => callRider(
          context,
          tripId: _d.tripId,
          riderName: widget.record.riderName,
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: MoveraTokens.of(context).detailInk,
          side: BorderSide(
            color: MoveraTokens.of(context).detailInk,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.call),
        label: ButtonLabel(
          tr.callRider,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
    ),
  );

  /// R1: the phone's Ride check line when it has one (as today), else the
  /// server's record without the measured number.
  Widget _rideCheckRow(BuildContext context) =>
      FutureBuilder<List<RideCheckRecord>>(
        future: _phoneChecks,
        builder: (context, snapshot) {
          final phone = snapshot.data ?? const <RideCheckRecord>[];
          final server = _d.rideCheck;
          final String time;
          final String line;
          if (phone.isNotEmpty) {
            final check = phone.first;
            final first = check.answers.where(
              (a) => a.question == RideCheckAnswer.first,
            );
            time = DriverDates.time(check.openedAt);
            line = [
              check.reasonText,
              first.isEmpty
                  ? tr.noAnswer
                  : tr.answerAnswer(rideCheckAnswerWords(first.first.answer)),
            ].join(' · ');
          } else if (server != null) {
            time = DriverDates.time(server.askedAt);
            line = [
              ?_serverTrigger(server.trigger),
              switch (server.driverAnswer) {
                'ok' => tr.answerAnswer(tr.iMOk),
                'need_help' => tr.answerAnswer(tr.rcAnswerNo),
                _ => tr.noAnswer,
              },
            ].join(' · ');
          } else {
            return const SizedBox.shrink();
          }
          return Container(
            key: const ValueKey<String>('trip-details-ride-check'),
            padding: const EdgeInsets.symmetric(
              horizontal: 15.64,
              vertical: 14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr.rideCheck,
                        style: MoveraPageText.style(
                          15.6,
                          color: MoveraTokens.of(context).text,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      time,
                      style: MoveraPageText.style(
                        14.3,
                        color: MoveraTokens.of(context).text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                KeepWordsText(
                  line,
                  style: MoveraPageText.second.copyWith(
                    color: MoveraTokens.of(context).textSecond,
                  ),
                ),
              ],
            ),
          );
        },
      );

  static String? _serverTrigger(String wire) => switch (wire) {
    'dropped_far' => RideCheckTrigger.droppedFar.text,
    'long_stop' => RideCheckTrigger.longStop.text,
    'off_route' => RideCheckTrigger.offRoute.text,
    'possible_crash' => RideCheckTrigger.possibleCrash.text,
    _ => null,
  };

  Widget _helpRow() => MoveraRow(
    key: const ValueKey<String>('trip-details-help'),
    title: tr.tripDetailsGetHelp,
    onTap: _help,
  );

  Widget _footer() {
    final ended = _d.endedAt;
    final when = ended == null
        ? null
        : '${DriverDates.numericDate(ended)} ${DriverDates.time(ended)}';
    final style = MoveraPageText.style(
      12.4,
      color: MoveraTokens.of(context).textSecond,
    );
    return Column(
      key: const ValueKey<String>('trip-details-footer'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr.tripDetailsTripId(_d.tripId), style: style),
        if (when != null)
          Text(
            _d.cancelledOrNoShow && !_d.endedEarly
                ? tr.tripDetailsCancelledAt(when)
                : tr.tripDetailsEndedAt(when),
            style: style,
          ),
      ],
    );
  }
}
