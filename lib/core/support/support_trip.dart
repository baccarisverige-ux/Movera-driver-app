import 'package:flutter/widgets.dart' show Locale;
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/street_without_number.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/short_trip_id.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/trip_picker_logic.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/l10n/app_localizations.dart' show lookupAppLocalizations;

/// The topics that are about a trip (owner 2026-12-25, driver-support-2):
/// the driver chooses the trip first.
const supportTripTopics = <String>{
  'ride_dispute',
  'lost_item',
  'payment',
  'safety',
};

/// The trip a support message is about, with only what the driver already
/// sees of it: never the rider's name, never a house number (owner
/// 2026-12-16), and as money the trip's total (owner 2026-12-24), never his
/// earnings.
///
/// Its details go as text under the driver's own words, so Movera reads them
/// in admin, and also when the server does not take the trip itself:
///
///     Jag hittade en väska
///
///     trp_01JFX2 • 2026-12-24 21:14
///     Från: Sergels torg, Stockholm
///     Till: Centralstationen, Stockholm
///     244 kr • Kontant
class SupportTrip {
  const SupportTrip({
    required this.tripId,
    this.at,
    this.pickup = '',
    this.dropoff = '',
    this.money = '',
    this.category = '',
    this.whole = false,
    this.started,
    this.ended,
  });

  /// A row of the driver's own trips. It has no total, only his earnings:
  /// the money comes with the server's details ([withDetails]).
  factory SupportTrip.ofRecord(TripHistoryRecord record) => SupportTrip(
    tripId: record.tripId,
    at: record.completedAt?.toLocal(),
    pickup: _line(streetWithoutNumber(record.pickup)),
    dropoff: _line(streetWithoutNumber(record.dropoff)),
    money: _join([
      record.status == TripStatus.completed
          ? paymentMethodText(record.paymentMethod)
          : tripOutcomeText(record.status),
    ]),
    category: record.category,
  );

  /// The Trip details page: the places as the server masked them.
  factory SupportTrip.ofDetails(DriverTripDetails details) {
    final status = TripStatusWire.tryParse(details.status);
    final done = status == null || status == TripStatus.completed;
    return SupportTrip(
      tripId: details.tripId,
      at: details.startTime,
      pickup: _line(details.pickup.address),
      dropoff: _line(details.dropoff.address),
      money: _join([
        if (done) details.summary.fare?.formatted,
        done
            ? paymentMethodText(details.paymentMethod)
            : tripOutcomeText(status),
      ]),
      category: details.categoryText,
      whole: true,
      started: details.startTime,
      ended: details.endedAt,
    );
  }

  /// The end of a ride: only the waybill is there yet.
  factory SupportTrip.ofWaybill(WaybillRecord record) => SupportTrip(
    tripId: record.tripId,
    at: record.issuedAt.toLocal(),
    pickup: _line(streetWithoutNumber(record.pickup)),
    dropoff: _line(streetWithoutNumber(record.dropoff)),
    money: _join([
      record.riderFare,
      paymentMethodText(
        record.paymentMethod ?? (record.paidByCash ? 'cash' : ''),
      ),
    ]),
    category: record.service,
    whole: true,
  );

  /// The same trip with what the server's [details] know of it; its time
  /// stays the one he saw in the list.
  SupportTrip withDetails(DriverTripDetails details) {
    final known = SupportTrip.ofDetails(details);
    return SupportTrip(
      tripId: tripId,
      at: at ?? known.at,
      pickup: known.pickup.isEmpty ? pickup : known.pickup,
      dropoff: known.dropoff.isEmpty ? dropoff : known.dropoff,
      money: known.money.isEmpty ? money : known.money,
      category: known.category.isEmpty ? category : known.category,
      whole: true,
      started: known.started,
      ended: known.ended,
    );
  }

  final String tripId;
  final DateTime? at;
  final String pickup;
  final String dropoff;

  /// "244 kr • Kontant", or how the trip ended.
  final String money;

  /// For the picture of the car only.
  final String category;

  /// Everything the server's details would tell is here already.
  final bool whole;

  /// Start and finish as the server's details say them: for the card only,
  /// the text to Movera stays as it is.
  final DateTime? started;
  final DateTime? ended;

  /// The trip as his message told it, with the times of [details].
  SupportTrip withTimes(DriverTripDetails details) => SupportTrip(
    tripId: tripId,
    at: at,
    pickup: pickup,
    dropoff: dropoff,
    money: money,
    category: category,
    whole: whole,
    started: details.startTime,
    ended: details.endedAt,
  );

  static const dot = ' • ';

  /// "2026-12-24 21:14", the same in every language.
  static String _stamp(DateTime at) {
    String two(int n) => '$n'.padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} '
        '${two(at.hour)}:${two(at.minute)}';
  }

  static String _line(String text) {
    final one = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one == '—' ? '' : one;
  }

  static String _join(List<String?> parts) => [
    for (final part in parts)
      if (part != null && part.trim().isNotEmpty && part.trim() != '—')
        part.trim(),
  ].join(dot);

  /// "I dag • 21:14–21:38 • …257077000"; one time while the start and the
  /// finish are not both known.
  String whenLine(DateTime now) => _join([
    if ((started, ended) case (final from?, final to?)) ...[
      supportDay(from, now),
      '${DriverDates.time(from)}–${DriverDates.time(to)}',
    ] else if (at case final at?) ...[
      supportDay(at, now),
      DriverDates.time(at),
    ],
    shortTripId(tripId),
  ]);

  /// The details as they stand under the driver's words, with the whole trip
  /// number: Movera finds the trip by it.
  String get text => [
    _join([if (at case final at?) _stamp(at), tripId].reversed.toList()),
    if (pickup.isNotEmpty) '${tr.from}: $pickup',
    if (dropoff.isNotEmpty) '${tr.to2}: $dropoff',
    if (money.isNotEmpty) money,
  ].join('\n');

  /// [words] with the details under them.
  String under(String words) => '${words.trim()}\n\n$text';

  /// The most the driver himself can write (the server takes 5000).
  int get room => 5000 - text.length - 2;
}

/// "I dag", "I går", else "24 dec".
String supportDay(DateTime at, DateTime now) =>
    switch (tripPickerDay(at, now: now)) {
      TripPickerDay.today => tr.today,
      TripPickerDay.yesterday => tr.yesterday,
      TripPickerDay.earlier => DriverDates.dayMonth(at),
    };

/// The app's subject: the topic and the trip's day and time ([at]).
String supportSubject(String topic, DateTime at) =>
    '$topic${SupportTrip.dot}${DriverDates.dayMonth(at)} '
    '${DriverDates.time(at)}';

/// A first message taken apart: the driver's words and the trip under them.
typedef SupportFirstMessage = ({String words, SupportTrip? trip});

/// Takes [text] apart only when it ends exactly as [SupportTrip.text] writes
/// it (in any of the app's languages); in doubt the message stays whole.
/// Everything taken off is on the trip card.
SupportFirstMessage readSupportMessage(String text) {
  final whole = (words: text, trip: null);
  final cut = text.lastIndexOf('\n\n');
  if (cut <= 0) return whole;
  final lines = text.substring(cut + 2).split('\n');
  final head = _head.firstMatch(lines.first);
  if (head == null) return whole;
  final at = DateTime.tryParse(head[2]!);
  if (at == null || SupportTrip._stamp(at) != head[2]) return whole;
  final trip = _readLines(head[1]!, at, lines.sublist(1));
  return trip == null ? whole : (words: text.substring(0, cut), trip: trip);
}

final _head = RegExp(r'^(\S+) • (\d{4}-\d{2}-\d{2} \d{2}:\d{2})$');

SupportTrip? _readLines(String tripId, DateTime at, List<String> lines) {
  for (final code in const ['sv', 'fr', 'en']) {
    final words = lookupAppLocalizations(Locale(code));
    final left = [...lines];
    String take(String label) {
      if (left.isEmpty || !left.first.startsWith('$label: ')) return '';
      return left.removeAt(0).substring(label.length + 2);
    }

    final pickup = take(words.from);
    final dropoff = take(words.to2);
    // At most the money is left, and at least one place was named.
    if (left.length > 1 || (pickup.isEmpty && dropoff.isEmpty)) continue;
    return SupportTrip(
      tripId: tripId,
      at: at,
      pickup: pickup,
      dropoff: dropoff,
      money: left.isEmpty ? '' : left.single,
    );
  }
  return null;
}
