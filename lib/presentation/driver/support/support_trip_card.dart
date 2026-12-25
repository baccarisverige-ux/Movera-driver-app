import 'package:flutter/material.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// driver-support-2: the grey card over the writing field and at the top of
/// the conversation: the car, the topic, the day, time and trip, its
/// [status], from, to and the money. Without a trip only the first lines.
/// Sizes: d2.cjs px / 2.341.
class SupportTripCard extends StatelessWidget {
  const SupportTripCard({
    super.key,
    required this.title,
    required this.now,
    this.trip,
    this.sub = '',
    this.status = '',
  });

  final String title;
  final DateTime now;
  final SupportTrip? trip;

  /// The second line when there is no trip.
  final String sub;
  final String status;

  @override
  Widget build(BuildContext context) {
    final trip = this.trip;
    final large = isLargeText(context);
    final grey = MoveraPageText.style(
      12.8,
      line: 17.5,
      color: MoveraPageColors.label,
    );
    final state = status.isEmpty
        ? null
        : KeepWordsText(
            status,
            textKey: const ValueKey<String>('support-card-status'),
            style: grey,
          );
    final under = trip?.whenLine(now) ?? sub;
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KeepWordsText(
          title,
          style: MoveraPageText.style(
            15.8,
            weight: FontWeight.w600,
            line: 20.5,
          ),
        ),
        if (under.isNotEmpty) KeepWordsText(under, style: grey),
        if (large && state != null) state,
      ],
    );
    final places = [
      if (trip != null && trip.pickup.isNotEmpty) (true, trip.pickup),
      if (trip != null && trip.dropoff.isNotEmpty) (false, trip.dropoff),
    ];
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey<String>('support-trip-card'),
        padding: const EdgeInsets.fromLTRB(13.7, 11.1, 13.7, 14.5),
        decoration: BoxDecoration(
          color: SupportBubble.grey,
          borderRadius: BorderRadius.circular(17.1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (trip != null && !large) ...[
                  ExcludeSemantics(
                    child: SizedBox(
                      width: 53.6,
                      height: 53.6,
                      child: Image.asset(tripCarAsset(trip.category)),
                    ),
                  ),
                  const SizedBox(width: 13.7),
                ],
                Expanded(child: head),
                if (!large && state != null) ...[
                  const SizedBox(width: 8),
                  state,
                ],
              ],
            ),
            if (places.isNotEmpty || (trip?.money ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE0E2E9)),
              const SizedBox(height: 5.1),
            ],
            for (final (from, place) in places)
              Padding(
                padding: const EdgeInsets.only(top: 5.1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 6.8,
                      height: 6.8,
                      margin: EdgeInsets.only(
                        top:
                            (MediaQuery.textScalerOf(context).scale(17.5) -
                                6.8) /
                            2,
                        right: 8.5,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: MoveraPageColors.ink,
                          width: 1.7,
                        ),
                        borderRadius: BorderRadius.circular(from ? 3.4 : 1.3),
                      ),
                    ),
                    Expanded(
                      child: KeepWordsText(
                        place,
                        style: MoveraPageText.style(13.2, line: 17.5),
                      ),
                    ),
                  ],
                ),
              ),
            if (trip != null && trip.money.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8.5),
                child: KeepWordsText(trip.money, style: grey),
              ),
          ],
        ),
      ),
    );
  }
}
