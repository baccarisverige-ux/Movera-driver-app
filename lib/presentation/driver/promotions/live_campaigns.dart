import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_bonuses.dart';
import 'package:movera/presentation/driver/promotions/campaign_area_map.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// BQ-V44 (contract v0.18.110 `bonusCampaigns.apps.driver`): the
/// Campaigns screen of a live build. It reads `GET /driver/bonuses` and
/// shows, per campaign, the server's progress, target, amount and state;
/// "Earned" when the server says so, and NEW from `isNew`. Opening it
/// sends `POST /driver/bonuses/opened` once for the new ones.
///
/// Nothing is worked out here (owner R8): the bar is done / target as the
/// server sends them, the amount is the server's Money.
///
/// New design (approved picture wcam7, 24 Dec 2026): the shared page,
/// sections Active / Upcoming (and Ended), one white band per campaign:
/// date and New, "Bonus (amount) for (target)", the campaign's name, the
/// bar and the progress, or "Earned" in green.
class LiveCampaigns extends StatefulWidget {
  const LiveCampaigns({super.key, required this.bonuses});

  final LiveBonuses bonuses;

  @override
  State<LiveCampaigns> createState() => _LiveCampaignsState();
}

/// The progress line: trips as plain numbers, online hours as the
/// server's minutes in "4 h 20 min" (contract `progressFormat`).
String campaignProgressText(DriverBonus bonus) => switch (bonus.measure) {
  BonusMeasure.trips => tr.campaignProgressTrips(
    '${bonus.done}',
    '${bonus.target}',
  ),
  BonusMeasure.onlineHours => tr.campaignProgressHours(
    campaignDuration(bonus.done),
    campaignDuration(bonus.target),
  ),
};

/// Minutes as `texts.duration` ("4 h 20 min"), or `texts.durationWholeHours`
/// when no minutes are left ("10 h").
String campaignDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? tr.campaignDurationWholeHours(h) : tr.campaignDuration(h, m);
}

class _LiveCampaignsState extends State<LiveCampaigns> {
  static const Color _grey = Color(0xFF7A8090);
  static const Color _earnedBar = Color(0xFF2FA45C);

  late Future<List<DriverBonus>> _load;
  bool _openedSent = false;

  @override
  void initState() {
    super.initState();
    _load = _read();
  }

  Future<List<DriverBonus>> _read() async {
    final items = await widget.bonuses.list();
    if (!_openedSent) {
      final fresh = [
        for (final item in items)
          if (item.isNew) item.bonusId,
      ];
      if (fresh.isNotEmpty) {
        _openedSent = true;
        unawaited(widget.bonuses.opened(fresh));
      }
    }
    return items;
  }

  void _retry() {
    if (!mounted) return;
    setState(() {
      _load = _read();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.campaignsTitle,
      body: FutureBuilder<List<DriverBonus>>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Align(
              alignment: Alignment.topCenter,
              child: MoveraLoadingLine(),
            );
          }
          if (snapshot.hasError) return _failed();
          final items = snapshot.data ?? const <DriverBonus>[];
          if (items.isEmpty) return _message(tr.campaignsEmpty);
          final active = [
            for (final b in items)
              if (b.state == BonusState.active || b.state == BonusState.paused)
                b,
          ];
          final upcoming = [
            for (final b in items)
              if (b.state == BonusState.scheduled) b,
          ];
          final ended = [
            for (final b in items)
              if (b.state == BonusState.ended) b,
          ];
          return ListView(
            key: const ValueKey<String>('campaigns-list'),
            padding: EdgeInsets.only(
              bottom: 28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              for (final (label, group) in [
                (tr.campaignsActive, active),
                (tr.campaignsUpcoming, upcoming),
                (tr.campaignsEndedSection, ended),
              ])
                if (group.isNotEmpty) ...[
                  _section(label),
                  for (final bonus in group) _band(bonus),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(19.5, 11.7, 19.5, 6.5),
    child: Semantics(
      header: true,
      child: KeepWordsText(
        text,
        style: MoveraPageText.style(14, weight: FontWeight.w600, color: _grey),
      ),
    ),
  );

  Widget _message(String text) => ListView(
    padding: const EdgeInsets.only(top: 18.2),
    children: [MoveraNotice(text, center: true)],
  );

  Widget _failed() => ListView(
    padding: const EdgeInsets.only(top: 18.2),
    children: [
      MoveraNotice(tr.campaignsCouldNotLoad, center: true),
      const SizedBox(height: 6),
      Center(
        child: MoveraTextButton(label: tr.retry, onTap: _retry),
      ),
    ],
  );

  String? _dateLine(DriverBonus bonus) => switch (bonus.state) {
    BonusState.scheduled => tr.campaignStartsOn(
      DriverDates.dayMonth(bonus.startDate),
    ),
    BonusState.active ||
    BonusState.paused => tr.campaignEndsOn(DriverDates.dayMonth(bonus.endDate)),
    BonusState.ended => null,
  };

  String _title(DriverBonus bonus) => switch (bonus.measure) {
    BonusMeasure.trips => tr.campaignBonusTrips(
      bonus.amount.formatted,
      '${bonus.target}',
    ),
    BonusMeasure.onlineHours => tr.campaignBonusHours(
      bonus.amount.formatted,
      campaignDuration(bonus.target),
    ),
  };

  Widget _chip(String text, {required bool blue}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5.9),
    decoration: BoxDecoration(
      color: blue ? const Color(0xFFDCEBFF) : const Color(0xFFEEF0F4),
      borderRadius: BorderRadius.circular(4.6),
    ),
    child: KeepWordsText(
      text,
      style: MoveraPageText.style(
        11.7,
        weight: FontWeight.w600,
        line: 17.6,
        color: blue ? const Color(0xFF0A66D6) : MoveraPageColors.label,
      ),
    ),
  );

  Widget _band(DriverBonus bonus) {
    final date = _dateLine(bonus);
    // The bar shows the server's two numbers; nothing is counted here.
    final share = (bonus.done / bonus.target).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7.8),
      child: ColoredBox(
        key: ValueKey<String>('campaign-${bonus.bonusId}'),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(19.5, 13.7, 19.5, 11.7),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (date != null ||
                    bonus.isNew ||
                    bonus.state == BonusState.paused)
                  Wrap(
                    spacing: 6.5,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (date != null)
                        KeepWordsText(
                          date,
                          style: MoveraPageText.style(
                            13.7,
                            line: 18.9,
                            color: _grey,
                          ),
                        ),
                      if (bonus.state == BonusState.paused)
                        _chip(tr.campaignPaused, blue: false),
                      if (bonus.isNew) _chip(tr.campaignNew, blue: true),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 5.2, bottom: 5.9),
                  child: KeepWordsText(
                    _title(bonus),
                    style: MoveraPageText.style(
                      17.3,
                      weight: FontWeight.w600,
                      line: 21.5,
                      spacing: -.42,
                    ),
                  ),
                ),
                KeepWordsText(
                  bonus.nameIn(DriverAppTexts.language),
                  style: MoveraPageText.style(13.4, line: 17.6, color: _grey),
                ),
                // Plan §8: the area on a small map; none when the server
                // sent no usable outline.
                if (bonus.area case final area?) ...[
                  const SizedBox(height: 10),
                  CampaignAreaMap(
                    key: ValueKey<String>('campaign-map-${bonus.bonusId}'),
                    area: area,
                  ),
                ],
                const SizedBox(height: 11),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2.6),
                  child: LinearProgressIndicator(
                    value: share,
                    minHeight: 5.2,
                    backgroundColor: const Color(0xFFE8EAF0),
                    color: bonus.earned ? _earnedBar : MoveraPageColors.blue,
                  ),
                ),
                const SizedBox(height: 5.2),
                KeepWordsText(
                  bonus.earned
                      ? tr.campaignEarned
                      : campaignProgressText(bonus),
                  style: MoveraPageText.style(
                    14,
                    weight: FontWeight.w500,
                    line: 18.2,
                    color: bonus.earned
                        ? MoveraPageColors.green
                        : MoveraPageColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
