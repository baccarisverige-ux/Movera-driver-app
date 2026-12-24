import 'package:flutter/material.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The ride card in Support (owner 24 Dec, whelp1): above Subject and
/// Message of a ride's ticket, and on top of its sent chat. Every fact is
/// the server's: `GET /driver/trips/{id}/details`, the call Trip details
/// already makes ([ServerSupportTickets.rideFacts]). The trip number is
/// always shown; a fact the server did not give has no row (nothing is
/// guessed), and offline the card is the trip number alone. Its places
/// are the server's, so house numbers stay hidden in past rides (SC-2).
/// No rider name. Price = the trip total (`summary.fare`), never his
/// earnings.
class SupportRideCard extends StatefulWidget {
  const SupportRideCard({
    super.key,
    required this.tripId,
    required this.tickets,
  });

  final String tripId;
  final ServerSupportTickets tickets;

  @override
  State<SupportRideCard> createState() => _SupportRideCardState();
}

class _SupportRideCardState extends State<SupportRideCard> {
  late Future<DriverTripDetails?> _facts = widget.tickets.rideFacts(
    widget.tripId,
  );

  @override
  void didUpdateWidget(SupportRideCard old) {
    super.didUpdateWidget(old);
    if (old.tripId != widget.tripId) {
      _facts = widget.tickets.rideFacts(widget.tripId);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<DriverTripDetails?>(
    future: _facts,
    builder: (context, snapshot) =>
        _Card(tripId: widget.tripId, facts: snapshot.data),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.tripId, required this.facts});

  final String tripId;
  final DriverTripDetails? facts;

  @override
  Widget build(BuildContext context) {
    final facts = this.facts;
    final price = facts?.summary.fare;
    final started = facts != null && facts.pickedUp ? facts.pickedUpAt : null;
    final finished = facts?.endedAt;
    final date = facts?.startTime;
    final head = MoveraPageText.style(17, weight: FontWeight.w600);
    final second = MoveraPageText.style(14, color: MoveraPageColors.second);
    return Container(
      key: const ValueKey<String>('support-ride-card'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MoveraPageColors.separator),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 2,
            children: [
              KeepWordsText(tr.supportRideTrip(tripId), style: head),
              if (price != null)
                KeepWordsText(
                  price.formatted,
                  key: const ValueKey<String>('support-ride-price'),
                  style: head,
                ),
            ],
          ),
          if (date != null) ...[
            const SizedBox(height: 2),
            KeepWordsText(
              DriverDates.dayMonthYear(date.toLocal()),
              style: second,
            ),
          ],
          if (facts != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: MoveraPageColors.separator),
            ),
            _Stop(
              dot: const _Dot(round: true),
              place: facts.pickup.address,
              time: started == null
                  ? null
                  : tr.supportRideStarted(DriverDates.time(started.toLocal())),
            ),
            const SizedBox(height: 8),
            _Stop(
              dot: const _Dot(round: false),
              place: facts.dropoff.address,
              time: finished == null
                  ? null
                  : tr.supportRideFinished(
                      DriverDates.time(finished.toLocal()),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({required this.dot, required this.place, this.time});

  final Widget dot;
  final String place;
  final String? time;

  @override
  Widget build(BuildContext context) {
    final placeText = KeepWordsText(
      place,
      style: MoveraPageText.style(15, weight: FontWeight.w600),
    );
    final timeText = time == null
        ? null
        : KeepWordsText(
            time!,
            style: MoveraPageText.style(14, color: MoveraPageColors.second),
          );
    // Large text: the time goes under the place, never cut.
    final large = isLargeText(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 5, right: 10), child: dot),
        Expanded(
          child: large || timeText == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [placeText, ?timeText],
                )
              : Row(
                  children: [
                    Expanded(child: placeText),
                    const SizedBox(width: 8),
                    timeText,
                  ],
                ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.round});

  /// Round green: the pickup; a black square: the drop-off.
  final bool round;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: round ? MoveraPageColors.green : MoveraPageColors.ink,
      shape: round ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: round ? null : BorderRadius.circular(2),
    ),
  );
}
