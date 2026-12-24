import 'package:flutter/material.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/driver_distance.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/analytics/rate_page.dart';
import 'package:movera/widgets/movera_page.dart';

class AcceptanceRate extends StatelessWidget {
  const AcceptanceRate({super.key, DriverPerformanceConfig? performance})
    : _performance = performance;

  /// The demo's sample numbers, or a live driver's real ones from
  /// `GET /driver/profile` (G3-D2): the same ones as Analytics and the
  /// Home performance sheet (UI-10).
  final DriverPerformanceConfig? _performance;
  DriverPerformanceConfig get performance =>
      _performance ?? DriverPerformanceConfig.current;

  /// The server's two counts (approved picture wsta1: 92 and 8), while it
  /// also gives the rate; null: the shares of 100 % instead.
  (int, int)? get _counts {
    final accepted = performance.offersAccepted;
    final all = performance.offersAnswerable;
    if (performance.acceptanceRate == null ||
        accepted == null ||
        all == null ||
        accepted < 0 ||
        all < accepted) {
      return null;
    }
    return (accepted, all - accepted);
  }

  /// "94%" of the counted offers or trips.
  String get _rateShare =>
      _counts?.$1.toString() ?? performance.acceptanceLabel;

  /// What is left of 100 %.
  String get _otherShare {
    if (_counts case (_, final missed)?) return '$missed';
    final rate = performance.acceptanceRate;
    if (rate == null) {
      return DriverPerformanceConfig.dash;
    }
    final rest = 100 - rate;
    return '${driverDecimal(rest, rest == rest.roundToDouble() ? 0 : 1)}%';
  }

  @override
  Widget build(BuildContext context) => MoveraRatePage(
    title: tr.acceptRateTitle,
    rate: performance.acceptanceRate,
    rateLabel: performance.acceptanceLabel,
    heroWords: tr.exclusiveOffers,
    barColor: MoveraPageColors.green,
    sample: performance.isSample,
    sampleColor: MoveraPageColors.green,
    parts: [
      (tr.acceptedOffersLower, _rateShare),
      (tr.declinedOrMissed, _otherShare),
    ],
    ruleKey: const ValueKey<String>('acceptance-rate-rule'),
    ruleTitle: tr.acceptRateOnlyExclusive,
    ruleBody: tr.acceptRateExclusiveBody,
    info: [
      (title: tr.acceptRateHowCalculated, body: tr.acceptRateHowBody),
      (title: tr.acceptRateWhyMatters, body: tr.acceptRateWhyBody),
    ],
  );
}
