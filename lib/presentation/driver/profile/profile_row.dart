import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// Driver new design (P3, wprof1.png): the Profile row. The same as the
/// shared [MoveraRow.thin] (thin icon 24.1, text 15.6 / 500, second line,
/// dark chevron, button with its screen reader name) but as low as the
/// picture: 141 px = 45.9 pt, 196 px = 63.9 pt with a second line (the main
/// menu's rows are 61.6 pt). A missing shared part: asked of 3B in the
/// report; until then it lives here. Large text makes it grow.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.chevron = true,
    this.tone = MoveraTone.normal,
    this.onTap,
  });

  final MoveraIcon icon;
  final String title;

  /// The second line ([ProfileRow.detail]).
  final Widget? subtitle;
  final Widget? trailing;
  final bool chevron;
  final MoveraTone tone;
  final VoidCallback? onTap;

  static const double height = 45.94;
  static const double heightTwoLines = 63.86;

  /// The second line's look (wbase .w2 span: 42 px #777C86, line 62 px);
  /// [strong] = dark and medium (G30's "Not verified").
  static TextStyle detailStyle({bool strong = false}) =>
      MoveraPageText.second.copyWith(
        fontSize: 13.69,
        height: 20.2 / 13.69,
        color: strong ? MoveraPageColors.ink : null,
        fontWeight: strong ? FontWeight.w500 : null,
      );

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: subtitle == null ? height : heightTwoLines,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 6),
        child: Row(
          children: [
            MoveraPageIcon(
              icon,
              thin: true,
              size: 24.1,
              color: tone == MoveraTone.normal
                  ? MoveraPageColors.thinIcon
                  : tone.icon,
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    title,
                    style: MoveraPageText.row.copyWith(color: tone.text),
                  ),
                  ?subtitle,
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            if (chevron) ...[
              const SizedBox(width: 9),
              MoveraStrokeIcon.chevron(color: MoveraPageColors.ink),
            ],
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      child: InkWell(onTap: onTap, child: body),
    );
  }
}
