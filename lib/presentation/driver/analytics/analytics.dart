import 'package:movera/core/session/driver_composition_guard.dart';
import 'package:movera/widgets/live_soon_notice.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/presentation/driver/analytics/acceptance%20rate/acceptance_rate.dart';
import 'package:movera/presentation/driver/analytics/cancelation%20rate/cancelation_rate.dart';
import 'package:movera/presentation/driver/earning%20stats/earning_stats.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/large_text.dart';

class Analytics extends StatelessWidget {
  const Analytics({super.key});

  /// The same numbers as the Home performance sheet: the demo's sample,
  /// or a live driver's real ones (G3-D2, "—" until there are enough).
  static DriverPerformanceConfig get _performance =>
      DriverPerformanceConfig.current;

  /// Analytics in the new design (approved picture wsta1, left): the same
  /// parts, conditions and pages as before, in the shared bands.
  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: LiveDriverServices.active ? tr.analytics : tr.anaPreview,
      children: [
        // Audit 2026-11-01: the example total and last trip are the
        // demo's; a live build says what will come instead.
        // With his numbers on the page (approved picture wsta1) nothing is
        // still to come, so the words go; without them they stay.
        if (LiveDriverServices.active) ...[
          if (!_performance.showAny)
            MoveraInset(child: LiveSoonNotice(message: tr.liveAnalyticsSoon)),
        ] else ...[
          MoveraSection(tr.demoDataBadge),
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              MoveraValueRow(label: tr.anaSample3Rides, value: '183,25 kr'),
              MoveraValueRow(
                label: tr.anaSampleTripRoute,
                second: '${tr.anaSampleLastTrip} · Comfort · 21:42',
                value: '126 kr',
              ),
            ],
          ),
        ],
        // v0.11.0 §21: the sample Stockholm areas are the demo's; a live
        // build has no such list.
        if (!LiveDriverServices.active)
          ..._demand(
            const DriverHomeAdminContentService().load().stockholmWork,
          ),
        // G3-D2: each number and each row by its own admin switch.
        if (_performance.showAny)
          MoveraBand(
            children: [
              _Performance(
                title: _performance.isSample
                    ? tr.anaSamplePerformance
                    : tr.anaYourPerformance,
                metrics: [
                  if (_performance.showRating)
                    (tr.rating, _performance.ratingLabel),
                  if (_performance.showAcceptanceRate)
                    (tr.acceptance, _performance.acceptanceLabel),
                  if (_performance.showCancellationRate)
                    (tr.anaCancel, _performance.cancellationLabel),
                ],
              ),
            ],
          ),
        if (driverDemoFeatures ||
            _performance.showAcceptanceRate ||
            _performance.showCancellationRate)
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              // Audit B2: the earnings page is a sample (Stockholm trips, a
              // demo rider); never on a build that signs in to a real server.
              if (driverDemoFeatures)
                MoveraRow(
                  icon: MoveraIcon.graphUp,
                  title: tr.earnings,
                  subtitle: tr.anaSamePeriodHome,
                  onTap: () => _open(context, const EarningStatsScreen()),
                ),
              if (_performance.showAcceptanceRate)
                MoveraRow(
                  icon: MoveraIcon.checkCircle,
                  title: tr.acceptanceRate,
                  subtitle: _performance.isSample
                      ? tr.anaSampleAcceptance(_performance.acceptanceLabel)
                      : _performance.acceptanceRate == null
                      ? tr.anaNotEnoughData
                      : tr.anaAcceptanceDetail(_performance.acceptanceLabel),
                  onTap: () => _open(context, const AcceptanceRate()),
                ),
              if (_performance.showCancellationRate)
                MoveraRow(
                  icon: MoveraIcon.closeCircle,
                  title: tr.cancellationRate,
                  subtitle: _performance.isSample
                      ? tr.anaSampleCancellation(_performance.cancellationLabel)
                      : _performance.cancellationRate == null
                      ? tr.anaNotEnoughData
                      : tr.anaCancellationDetail(
                          _performance.cancellationLabel,
                        ),
                  onTap: () => _open(context, const CancelationRate()),
                ),
            ],
          ),
      ],
    );
  }

  static void _open(BuildContext context, Widget page) =>
      pushSingle(context, RightToLeftTransition(page));

  /// The demo's sample areas: the strongest first, then each area with its
  /// demand words and percent, then the surrounding areas.
  static List<Widget> _demand(StockholmWorkStatsConfig stats) {
    final strongest = stats.innerAreas.reduce(
      (current, next) =>
          next.demandPercent > current.demandPercent ? next : current,
    );
    return [
      MoveraSection(tr.anaSampleStrongestArea),
      MoveraBand(
        separator: MoveraSeparator.text,
        children: [
          MoveraValueRow(
            label: strongest.name,
            value: '${strongest.demandPercent}%',
            valueColor: MoveraPageColors.green,
          ),
          for (final area in stats.innerAreas)
            MoveraValueRow(
              label: area.name,
              second: area.demandText,
              value: '${area.demandPercent}%',
              strong: area.demandPercent >= 75,
            ),
        ],
      ),
      MoveraSection(stats.surroundingTitleText),
      MoveraBand(
        separator: MoveraSeparator.text,
        children: [
          for (final area in stats.surroundingAreas)
            MoveraValueRow(
              label: area.name,
              value: '${area.demandPercent}%',
              strong: area.demand == AreaDemand.busy,
            ),
        ],
      ),
    ];
  }
}

/// "Your performance · last 30 days" and its three numbers with thin lines
/// between them (wsta1). From text 1.6 the numbers stand under each other.
class _Performance extends StatelessWidget {
  const _Performance({required this.title, required this.metrics});

  final String title;
  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    Widget metric((String, String) m) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: large
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        KeepWordsText(
          m.$2,
          style: MoveraPageText.style(24.4, weight: FontWeight.w600, line: 30),
        ),
        KeepWordsText(
          m.$1,
          from: 1,
          style: MoveraPageText.style(
            14.3,
            line: 18,
            color: MoveraPageColors.second,
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 13, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            child: Semantics(
              header: true,
              child: KeepWordsText(
                title,
                style: MoveraPageText.style(
                  14.3,
                  weight: FontWeight.w500,
                  color: MoveraPageColors.label,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (large)
            for (final m in metrics)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: metric(m),
              )
          else
            IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < metrics.length; i++) ...[
                    if (i > 0)
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: MoveraPageColors.separator,
                      ),
                    Expanded(child: metric(metrics[i])),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
