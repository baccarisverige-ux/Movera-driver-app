import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// One more-information row that opens under itself (wsta1, right).
typedef RateInfo = ({String title, String body});

/// Acceptance rate and Cancellation rate in the new design (approved picture
/// wsta1, right): the big number with its words and bar, the two counted
/// parts, the rule, and "More information" that opens under each row. The
/// numbers and words are the ones each page had before.
class MoveraRatePage extends StatelessWidget {
  const MoveraRatePage({
    super.key,
    required this.title,
    required this.rate,
    required this.rateLabel,
    required this.heroWords,
    required this.barColor,
    required this.sample,
    required this.sampleColor,
    required this.parts,
    required this.ruleKey,
    required this.ruleTitle,
    required this.ruleBody,
    required this.info,
  });

  final String title;

  /// 0 to 100, or null when there are not enough offers or trips (no bar).
  final double? rate;
  final String rateLabel;
  final String heroWords;
  final Color barColor;

  /// The demo's numbers: "Sample" and "not your real rate yet".
  final bool sample;
  final Color sampleColor;
  final List<(String, String)> parts;
  final Key ruleKey;
  final String ruleTitle;
  final String ruleBody;
  final List<RateInfo> info;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: title,
      children: [
        MoveraBand(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 20, 26, 16),
              child: Column(
                children: [
                  KeepWordsText(
                    rateLabel,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      52,
                      weight: FontWeight.w600,
                      line: 60,
                      spacing: -1,
                    ),
                  ),
                  KeepWordsText(
                    heroWords,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      15.6,
                      line: 20,
                      color: MoveraPageColors.second,
                    ),
                  ),
                  // G3-D2: only the demo's numbers are labelled "Sample".
                  if (sample) ...[
                    const SizedBox(height: 4),
                    KeepWordsText(
                      '${tr.sample} · ${tr.notYourRealRateYet}',
                      textAlign: TextAlign.center,
                      style: MoveraPageText.style(13, color: sampleColor),
                    ),
                  ],
                  if (rate != null) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: (rate! / 100).clamp(0, 1),
                        minHeight: 4,
                        backgroundColor: MoveraPageColors.track,
                        color: barColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        MoveraBand(
          separator: MoveraSeparator.text,
          children: [
            for (final (label, value) in parts)
              MoveraValueRow(label: label, value: value, strong: false),
          ],
        ),
        if (sample) MoveraNotice(tr.sampleNumbersNotReal),
        MoveraBand(
          children: [
            Padding(
              key: ruleKey,
              padding: const EdgeInsets.fromLTRB(15.64, 13, 15.64, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    ruleTitle,
                    style: MoveraPageText.style(15.6, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  KeepWordsText(
                    ruleBody,
                    style: MoveraPageText.style(
                      14.3,
                      line: 20,
                      color: MoveraPageColors.second,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        MoveraSection(tr.moreInformation),
        MoveraBand(
          separator: MoveraSeparator.text,
          children: [for (final i in info) _OpenRow(i)],
        ),
      ],
    );
  }
}

class _OpenRow extends StatefulWidget {
  const _OpenRow(this.info);

  final RateInfo info;

  @override
  State<_OpenRow> createState() => _OpenRowState();
}

class _OpenRowState extends State<_OpenRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          expanded: _open,
          child: MoveraRow(
            title: widget.info.title,
            chevron: false,
            trailing: AnimatedRotation(
              turns: _open ? .5 : 0,
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: MoveraPageColors.chevron,
              ),
            ),
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 14),
            child: KeepWordsText(
              widget.info.body,
              style: MoveraPageText.style(
                14.3,
                line: 20,
                color: MoveraPageColors.second,
              ),
            ),
          ),
      ],
    );
  }
}
