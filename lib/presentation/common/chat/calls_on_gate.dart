import 'package:flutter/widgets.dart';
import 'package:movera/core/calls/trip_calls_on.dart';

/// The call button of a ride, gone while calls are off in its zone
/// ([TripCallsOn]).
class CallsOnGate extends StatelessWidget {
  const CallsOnGate({super.key, required this.tripId, required this.child});

  final String? tripId;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: TripCallsOn.listenable,
    builder: (_, _, child) =>
        TripCallsOn.of(tripId) ? child! : const SizedBox.shrink(),
    child: child,
  );
}
