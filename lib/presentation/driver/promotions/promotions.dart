import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/driver/promotions/live_campaigns.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/presentation/driver/promotions/promotions_badge.dart';
import 'package:movera/widgets/large_text.dart';

/// Plain promotion rows. An admin panel can replace [_catalog] with the
/// same fields: title, detail, reward, window, and whether it is live.
class Promotions extends StatefulWidget {
  const Promotions({super.key, this.copyCode});

  final Future<void> Function(String)? copyCode;

  @override
  State<Promotions> createState() => _PromotionsState();
}

class _Promo {
  const _Promo({
    required this.id,
    required this.title,
    required this.detail,
    required this.reward,
    required this.window,
    required this.code,
  });

  final String id;
  final String title;
  final String detail;
  final String reward;
  final String window;
  final String code;
}

class _PromotionsState extends State<Promotions> {
  static List<_Promo> get _catalog => [
    _Promo(
      id: 'weekday-peak',
      title: tr.promoWeekdayPeak,
      detail: tr.promoWeekdayPeakDetail,
      reward: '+80 kr',
      window: tr.promoWeekdayPeakWindow,
      code: 'PEAK80',
    ),
    _Promo(
      id: 'airport',
      title: tr.promoAirportRuns,
      detail: tr.promoAirportRunsDetail,
      reward: '+120 kr',
      window: tr.promoUntilSunday,
      code: 'ARN120',
    ),
    _Promo(
      id: 'evening',
      title: tr.promoEveningHours,
      detail: tr.promoEveningHoursDetail,
      reward: '+60 kr',
      window: tr.promoTonight,
      code: 'EVE60',
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (!LiveDriverServices.active) PromotionsBadge.markOpened();
  }

  final Set<String> _saved = {'airport'};
  int _tab = 0;
  bool _copying = false;
  bool get _ownsRoute => mounted && ModalRoute.of(context)?.isCurrent == true;

  Future<void> _copyCode(_Promo promo) async {
    if (!_ownsRoute || _copying) return;
    setState(() => _copying = true);
    String message;
    try {
      await (widget.copyCode ??
          (code) => Clipboard.setData(ClipboardData(text: code)))(promo.code);
      message = tr.promoDemoCodeCopied(promo.code);
    } catch (_) {
      message = tr.promoCouldNotCopy;
    } finally {
      if (mounted) setState(() => _copying = false);
    }
    if (!mounted || !_ownsRoute) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            MoveraPageColors.ink, // snack bars: as today in both modes
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<_Promo> get _visible {
    if (_tab == 1) {
      return _catalog.where((item) => _saved.contains(item.id)).toList();
    }
    return _catalog;
  }

  @override
  Widget build(BuildContext context) {
    // BQ-V44: a live build shows the server's campaigns, never the demo's
    // example campaigns or codes (R5, G3-D6).
    final live = LiveDriverServices.instance;
    if (live != null) return LiveCampaigns(bonuses: live.bonuses);
    final items = _visible;
    // New design (wcam7): the demo build's example page in the shared
    // parts; the same tabs, codes and save buttons as before.
    return MoveraPage(
      title: tr.promoPreviewTitle,
      children: [
        MoveraInset(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [_tabChip(tr.preview, 0), _tabChip(tr.promoSavedTab, 1)],
          ),
        ),
        if (items.isEmpty)
          MoveraNotice(tr.promoNothingSaved, center: true)
        else
          for (final item in items) _card(item),
      ],
    );
  }

  // The look of MoveraChoiceChip, with words kept whole at large text
  // (the shared chip splits "Förhandsvisning" at 1.6; asked of 3B in the
  // P5b report). Back to MoveraChoiceChip once it keeps words.
  Widget _tabChip(String label, int index) {
    final selected = _tab == index;
    return Semantics(
      selected: selected,
      child: FilledButton(
        onPressed: () {
          if (!_ownsRoute) return;
          setState(() => _tab = index);
        },
        style: FilledButton.styleFrom(
          backgroundColor: selected
              ? MoveraTokens.of(context).brand
              : MoveraTokens.of(context).surface,
          foregroundColor: selected
              ? Colors.white
              : MoveraTokens.of(context).text,
          elevation: 0,
          minimumSize: const Size(44, 32.6),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          shape: const StadiumBorder(),
          textStyle: MoveraPageText.style(
            14,
            color: MoveraTokens.of(context).text,
            weight: FontWeight.w500,
          ),
        ),
        child: KeepWordsText(label),
      ),
    );
  }

  Widget _card(_Promo promo) {
    final saved = _saved.contains(promo.id);
    return MoveraBand(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(19.5, 13.7, 19.5, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KeepWordsText(
                promo.window,
                style: MoveraPageText.style(
                  13.7,
                  line: 18.9,
                  color: MoveraTokens.of(context).promoGrey,
                ),
              ),
              const SizedBox(height: 5.2),
              LabelValueRow(
                label: KeepWordsText(
                  promo.title,
                  style: MoveraPageText.style(
                    17.3,
                    color: MoveraTokens.of(context).text,
                    weight: FontWeight.w600,
                    line: 21.5,
                    spacing: -.42,
                  ),
                ),
                value: [
                  Text(
                    promo.reward,
                    style: MoveraPageText.style(
                      17.3,
                      color: MoveraTokens.of(context).text,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5.9),
              KeepWordsText(
                promo.detail,
                style: MoveraPageText.style(
                  13.4,
                  line: 17.6,
                  color: MoveraTokens.of(context).promoGrey,
                ),
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  MoveraTextButton(
                    label: promo.code,
                    onTap: _copying ? null : () => _copyCode(promo),
                  ),
                  MoveraTextButton(
                    label: saved ? tr.promoSaved : tr.promoSave,
                    onTap: () {
                      if (!_ownsRoute) return;
                      setState(() {
                        if (saved) {
                          _saved.remove(promo.id);
                        } else {
                          _saved.add(promo.id);
                        }
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
