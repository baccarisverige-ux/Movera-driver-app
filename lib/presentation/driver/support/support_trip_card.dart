import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/history/short_trip_id.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/widgets/large_text.dart';

/// The small card over the messages (chat-normal-1): the trip, and what it
/// is about once he has said it. White with a thin ring.
class SupportTripCard extends StatelessWidget {
  const SupportTripCard({
    super.key,
    required this.now,
    this.trip,
    this.topic = '',
  });

  /// True: every line about the trip (its day, time and number, from, to and
  /// the money). False: only the address, as the pictures have it.
  static const wholeTrip = true;

  final DateTime now;
  final SupportTrip? trip;
  final String topic;

  static TextStyle _textOf(BuildContext context) => SupportLook.text(
    13.3,
    line: 18,
    color: SupportColours.of(context).cardText,
    spacing: -.1,
  );

  @override
  Widget build(BuildContext context) {
    final trip = this.trip;
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey<String>('support-trip-card'),
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: SupportLook.cardOf(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (trip != null)
              _row(
                context,
                SupportLook.carSign,
                wholeTrip ? _whole(context, trip) : _line(_address(trip)),
              ),
            if (trip != null && topic.isNotEmpty)
              Divider(
                height: 1,
                thickness: .67,
                color: SupportColours.of(context).ring,
              ),
            if (topic.isNotEmpty)
              _row(context, SupportLook.tagSign, _line(topic)),
          ],
        ),
      ),
    );
  }

  static String _address(SupportTrip trip) => [
    trip.dropoff,
    trip.pickup,
    shortTripId(trip.tripId),
  ].firstWhere((text) => text.isNotEmpty);

  static Widget _line(String text) => Builder(
    builder: (context) => KeepWordsText(text, style: _textOf(context)),
  );

  Widget _row(BuildContext context, String sign, Widget child) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: _middle(context, 16.7)),
          child: ExcludeSemantics(
            child: SvgPicture.asset(sign, width: 16.7, height: 16.7),
          ),
        ),
        const SizedBox(width: 9.3),
        Expanded(child: child),
      ],
    ),
  );

  /// Where something [height] high stands in the middle of the first line.
  static double _middle(BuildContext context, double height) =>
      (MediaQuery.textScalerOf(context).scale(18) - height).clamp(0, 99) / 2;

  Widget _whole(BuildContext context, SupportTrip trip) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _line(trip.whenLine(now)),
      for (final (from, place) in [
        if (trip.pickup.isNotEmpty) (true, trip.pickup),
        if (trip.dropoff.isNotEmpty) (false, trip.dropoff),
      ])
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 6.8,
                height: 6.8,
                margin: EdgeInsets.only(top: _middle(context, 6.8), right: 8.5),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: SupportColours.of(context).cardText,
                    width: 1.6,
                  ),
                  borderRadius: BorderRadius.circular(from ? 3.4 : 1.3),
                ),
              ),
              Expanded(child: _line(place)),
            ],
          ),
        ),
      if (trip.money.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: _line(trip.money),
        ),
    ],
  );
}
