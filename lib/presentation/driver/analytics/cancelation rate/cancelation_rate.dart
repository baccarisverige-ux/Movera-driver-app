import 'package:flutter/material.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/driver_distance.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/analytics/rate_page.dart';
import 'package:movera/widgets/movera_page.dart';

class CancelationRate extends StatelessWidget {
  const CancelationRate({super.key, DriverPerformanceConfig? performance})
    : _performance = performance;

  /// The demo's sample numbers, or a live driver's real ones from
  /// `GET /driver/profile` (G3-D2): the same ones as Analytics and the
  /// Home performance sheet (UI-10).
  final DriverPerformanceConfig? _performance;
  DriverPerformanceConfig get performance =>
      _performance ?? DriverPerformanceConfig.current;

  /// "2.4%" of the counted offers or trips.
  String get _rateShare => performance.cancellationLabel;

  /// What is left of 100 %.
  String get _otherShare {
    final rate = performance.cancellationRate;
    if (rate == null) {
      return DriverPerformanceConfig.dash;
    }
    final rest = 100 - rate;
    return '${driverDecimal(rest, rest == rest.roundToDouble() ? 0 : 1)}%';
  }

  @override
  Widget build(BuildContext context) => MoveraRatePage(
    title: tr.cancelRateTitle,
    rate: performance.cancellationRate,
    rateLabel: performance.cancellationLabel,
    heroWords: tr.tripsConfirmed,
    barColor: MoveraPageColors.red,
    sample: performance.isSample,
    sampleColor: MoveraPageColors.red,
    parts: [
      (tr.completedTripsLower, _otherShare),
      (tr.canceledTrips, _rateShare),
    ],
    ruleKey: const ValueKey<String>('cancel-rate-rule'),
    ruleTitle: tr.cancelRateKeepLow,
    ruleBody: tr.cancelRateEveryCancelCounts,
    info: [
      (title: tr.cancelRateHowCalculated, body: tr.cancelRateHowBody),
      (title: tr.cancelRateWhyMatters, body: tr.cancelRateWhyBody),
    ],
  );
}
