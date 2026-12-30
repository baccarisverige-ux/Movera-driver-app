import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// One row of [StraightSheet]'s white card: an icon, words and, at the end,
/// a time.
class StraightSheetRow {
  const StraightSheetRow(
    this.icon,
    this.text, {
    this.label,
    this.trailing,
    this.key,
  });

  final Widget icon;
  final String text;

  /// The small grey line over [text].
  final String? label;
  final String? trailing;
  final Key? key;
}

/// The sheet of the pictures approved on 2026-12-25 (the event, the booked
/// ride's big map): a straight top, a white [head], and on grey one white
/// card of [rows]. Its sizes are the pictures' px x 402 / 920.
class StraightSheet extends StatelessWidget {
  const StraightSheet({
    super.key,
    this.sheetKey,
    required this.head,
    required this.rows,
    required this.maxHeight,
    this.iconWidth = 20.1,
    this.gap = 12.2,
    this.bottom = 14,
    this.footer,
  });

  final Key? sheetKey;
  final Widget head;
  final List<StraightSheetRow> rows;

  /// What does not fit under it scrolls.
  final double maxHeight;
  final double iconWidth, gap;

  /// Under the card, over the phone's own edge.
  final double bottom;

  /// Under the card, always in reach.
  final Widget? footer;

  static const _side = 15.7;

  static TextStyle title(BuildContext context) => MoveraPageText.style(
    color: MoveraTokens.of(context).text,
    19.7,
    weight: FontWeight.w700,
    line: 22.7,
    spacing: -.44,
  );
  static TextStyle text(BuildContext context) => MoveraPageText.style(
    color: MoveraTokens.of(context).text,
    15.3,
    weight: FontWeight.w500,
    line: 19.7,
    spacing: -.13,
  );
  static TextStyle label(BuildContext context) => MoveraPageText.style(
    12.2,
    color: MoveraTokens.of(context).askQuiet,
    line: 14.8,
  );
  static TextStyle _trailing(BuildContext context) => MoveraPageText.style(
    color: MoveraTokens.of(context).text,
    15.7,
    weight: FontWeight.w700,
    line: 19.7,
    spacing: -.17,
  );

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.paddingOf(context).bottom;
    final under = bottom + (edge < 6 ? 6 : edge);
    // A time beside the words would leave them no room.
    final large = isLargeText(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: RideLetters(
        child: Material(
          key: sheetKey,
          color: MoveraTokens.of(context).destGround,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ColoredBox(
                        color: MoveraTokens.of(context).surfaceRaised,
                        child: head,
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          16.2,
                          14.9,
                          16.2,
                          footer == null ? under : 13.1,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: MoveraTokens.of(context).surfaceRaised,
                            borderRadius: BorderRadius.circular(17.5),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, row) in rows.indexed) ...[
                                if (i > 0)
                                  Padding(
                                    padding: EdgeInsetsDirectional.only(
                                      start: _side + iconWidth + gap,
                                    ),
                                    child: SizedBox(
                                      height: .7,
                                      child: ColoredBox(
                                        color: MoveraTokens.of(context).askLine,
                                      ),
                                    ),
                                  ),
                                _row(context, row, large),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (footer case final footer?)
                Padding(
                  padding: EdgeInsets.fromLTRB(16.2, 0, 16.2, under),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 2,
                    child: footer,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, StraightSheetRow row, bool under) {
    final time = switch (row.trailing) {
      final time? => Text(time, style: _trailing(context)),
      null => null,
    };
    return Padding(
      key: row.key,
      padding: const EdgeInsets.fromLTRB(_side, 12.2, 14.9, 12.2),
      child: Row(
        children: [
          SizedBox(
            width: iconWidth,
            child: Center(child: row.icon),
          ),
          SizedBox(width: gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (row.label case final words?) ...[
                  KeepWordsText(words, style: label(context)),
                  const SizedBox(height: 1.7),
                ],
                KeepWordsText(row.text, style: text(context)),
                if (under) ?time,
              ],
            ),
          ),
          if (time != null && !under)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8.7),
              child: time,
            ),
        ],
      ),
    );
  }
}
