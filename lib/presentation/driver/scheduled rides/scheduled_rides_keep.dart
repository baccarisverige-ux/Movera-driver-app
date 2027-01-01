part of 'scheduled_rides.dart';

// Base job B8 (2026-11-04): moved word for word out of scheduled_rides.dart
// (no behaviour change).

/// Owner BL-Q6 / live test HIGH 2: "Keep it at the new time?" with the old
/// and new time and the NEW price. True keeps it, false gives it back,
/// null: no answer yet. The list, the notice tap and the details screen
/// all ask with it.
Future<bool?> askKeepAtNewTime(BuildContext context, ServerReservation ride) =>
    showDialog<bool>(
      context: context,
      // G3-D7: Movera black / green, never the default purple.
      builder: (dialogContext) => MoveraDialogTheme(
        child: AlertDialog(
          key: const ValueKey<String>('scheduled-keep-dialog'),
          title: WholeWordsText(tr.schedKeepTitle),
          content: _KeepWords(ride: ride),
          actions: [
            TextButton(
              key: const ValueKey<String>('scheduled-keep-no'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(tr.schedKeepNo),
            ),
            FilledButton(
              key: const ValueKey<String>('scheduled-keep-yes'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(tr.schedKeepYes),
            ),
          ],
          // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
          scrollable: isLargeText(dialogContext),
        ),
      ),
    );

/// Sends the driver's answer, reads the list again and says what happened.
Future<void> answerKeepAtNewTime(
  BuildContext context,
  ServerReservation ride,
  bool keep,
) async {
  final live = LiveDriverServices.instance?.reservations;
  if (live == null) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final refused = await live.keep(ride.tripId, keep: keep);
  await ScheduledRideStore.syncFromServer(live);
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        refused == null
            ? (keep
                  ? tr.schedKeptAt(ServerReservation.clockOf(ride.scheduledAt))
                  : tr.schedGaveBack)
            : refused == ReservationRefusal.network
            ? tr.islandNoConnection
            : tr.islandNoLongerAvailable,
      ),
    ),
  );
}

class _KeepWords extends StatelessWidget {
  const _KeepWords({required this.ride});

  final ServerReservation ride;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        tr.schedKeepBody(
          ServerReservation.clockOf(ride.previousAt ?? ride.scheduledAt),
          ServerReservation.clockOf(ride.scheduledAt),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        tr.schedKeepNewPrice(ride.driverPayLabel),
        key: const ValueKey<String>('scheduled-keep-price'),
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

/// The Keep-it question on the booking details screen (live test HIGH 2).
class _KeepCard extends StatelessWidget {
  const _KeepCard({required this.ride});

  final ServerReservation ride;

  @override
  Widget build(BuildContext context) {
    Future<void> answer(bool keep) async {
      await answerKeepAtNewTime(context, ride, keep);
      if (context.mounted) Navigator.of(context).maybePop();
    }

    return MoveraBand(
      key: const ValueKey<String>('scheduled-keep-card'),
      separator: MoveraSeparator.none,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeepWordsText(
                tr.schedKeepTitle,
                style: MoveraPageText.heading.copyWith(
                  color: MoveraTokens.of(context).text,
                ),
              ),
              const SizedBox(height: 4),
              _KeepWords(ride: ride),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 13),
          child: MoveraButtons(sideBySide: true, [
            MoveraButton.white(
              key: const ValueKey<String>('scheduled-keep-card-no'),
              label: tr.schedKeepNo,
              onTap: () => answer(false),
            ),
            MoveraButton(
              key: const ValueKey<String>('scheduled-keep-card-yes'),
              label: tr.schedKeepYes,
              height: 44,
              onTap: () => answer(true),
            ),
          ]),
        ),
      ],
    );
  }
}

/// W3 (real-screen run 2026-11-07, 2-booked 069/075): the booked ride the
/// driver asked to start by hand (« Starta nu mot upphämtningen »). Home
/// listens, starts it on the server and opens its trip.
final ValueNotifier<String?> startBookedRideNow = ValueNotifier<String?>(null);

/// Owner leave on time: "Start in 12 min", then "Start now towards the
/// pickup", from the server's leaveAt (live position, road route).
class LeaveCountdown extends StatefulWidget {
  const LeaveCountdown({
    super.key,
    required this.leaveAt,
    required this.pickupAt,
    required this.earlyMin,
    this.now,
    this.rideId,
    this.startableAt,
  });

  final DateTime leaveAt;
  final DateTime pickupAt;
  final int earlyMin;
  final DateTime Function()? now;

  /// W3: the booked ride; from [startableAt] (the server's start window,
  /// `scheduledAt − onlineBeforeMin` = `mustBeOnlineAt`) the banner is a
  /// button that starts it.
  final String? rideId;
  final DateTime? startableAt;

  @override
  State<LeaveCountdown> createState() => _LeaveCountdownState();
}

class _LeaveCountdownState extends State<LeaveCountdown> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = (widget.now ?? DateTime.now)();
    final left = widget.leaveAt.difference(now);
    final go = left.inSeconds <= 0;
    final minutes = (left.inSeconds / 60).ceil();
    final id = widget.rideId;
    final from = widget.startableAt;
    final startable =
        id != null && id.isNotEmpty && from != null && !now.isBefore(from);
    final banner = _banner(go, minutes, tap: startable);
    if (!startable) return banner;
    return Semantics(
      button: true,
      label: tr.schedLeaveNowTitle,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey<String>('scheduled-leave-start'),
          // Home starts the ride on the server and opens its trip over
          // these details: they stay until then (live 5+5 run 2, 046).
          onTap: () => startBookedRideNow.value = id,
          child: banner,
        ),
      ),
    );
  }

  /// W1-10: a late ride stays his until the server says otherwise.
  bool get _passed => !widget.pickupAt.isAfter((widget.now ?? DateTime.now)());

  Widget _banner(bool go, int minutes, {required bool tap}) {
    final color = go ? Colors.white : MoveraTokens.of(context).text;
    return Container(
      key: const ValueKey<String>('scheduled-leave-countdown'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 9),
      decoration: BoxDecoration(
        color: go ? _go : MoveraTokens.of(context).surfaceRaised,
        border: Border.symmetric(
          horizontal: BorderSide(
            color: MoveraTokens.of(context).bandLine,
            width: .98,
          ),
        ),
      ),
      child: Row(
        children: [
          MoveraPageIcon(
            MoveraIcon.wheel,
            color: go ? Colors.white : MoveraTokens.of(context).success,
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeepWordsText(
                  go ? tr.schedLeaveNowTitle : tr.schedLeaveIn('$minutes'),
                  style: MoveraPageText.row.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                KeepWordsText(
                  _passed
                      ? tr.schedPickupWas(
                          ServerReservation.clockOf(widget.pickupAt),
                        )
                      : tr.schedLeaveArrive(
                          '${widget.earlyMin}',
                          ServerReservation.clockOf(widget.pickupAt),
                        ),
                  style: MoveraPageText.second.copyWith(
                    color: go ? Colors.white : null,
                  ),
                ),
              ],
            ),
          ),
          if (tap)
            MoveraStrokeIcon.chevron(
              color: go ? Colors.white : MoveraTokens.of(context).chevron,
            ),
        ],
      ),
    );
  }

  /// Dark enough for white words.
  static const _go = Color(0xFF23804A);
}

/// What the server said to a tap on Accept or Match for a booked ride.
/// [refusal] and [words] are null when it was [won] (or already asked).
/// [open]: nothing was decided against him, he may tap again.
typedef BookedRideAnswer = ({
  bool won,
  bool open,
  ReservationRefusal? refusal,
  String? words,
});

/// Asks the server for booked ride [id]: from Scheduled rides and from the
/// pop-up on Home. Contract v0.18.17: the first driver who taps gets it.
Future<BookedRideAnswer> claimBookedRide(
  LiveReservations live,
  String id,
) async {
  // Too old an app accepts nothing (owner 2026-12-25); the server does not
  // refuse a booked ride for the version.
  if (MinAppVersion.mustUpdate.value) {
    return (won: false, open: true, refusal: null, words: tr.minVersionTitle);
  }
  if (!ScheduledRideStore.beginClaim(id)) {
    return (won: false, open: true, refusal: null, words: null);
  }
  // Checker M1: the version this driver saw; the server refuses a ride that changed since.
  final refused = await live.accept(
    id,
    version: ScheduledRideStore.serverRow(id)?.version,
  );
  ScheduledRideStore.endClaim(id);
  BookedRideAnswer no(String words, {bool open = false}) =>
      (won: false, open: open, refusal: refused, words: words);
  switch (refused) {
    case null:
      return (won: true, open: false, refusal: null, words: null);
    case ReservationRefusal.network:
      unawaited(ScheduledRideStore.readAfterLostAnswer(live));
      return no(tr.islandNoConnection, open: true);
    case ReservationRefusal.changed:
      // The rider changed it: show the new time and price, the driver decides again.
      await ScheduledRideStore.syncFromServer(live);
      final now = ScheduledRideStore.serverRow(id);
      return now == null
          ? no(tr.islandNoLongerAvailable)
          : no(
              tr.schedRideChanged(
                ServerReservation.clockOf(now.scheduledAt),
                now.driverPayLabel,
              ),
              open: true,
            );
    default:
      ScheduledRideStore.take(id);
      unawaited(ScheduledRideStore.syncFromServer(live));
      return no(_takeRefusalMessage(refused));
  }
}

/// Why a booked ride was not taken (`POST /driver/reservations/{id}/accept`
/// refused), in the server's reason.
String _takeRefusalMessage(ReservationRefusal refused) => switch (refused) {
  ReservationRefusal.clash => tr.schedServerClash,
  ReservationRefusal.inDispatch => tr.schedTakeInDispatch,
  ReservationRefusal.off => tr.schedTakeOff,
  _ => tr.islandNoLongerAvailable,
};
