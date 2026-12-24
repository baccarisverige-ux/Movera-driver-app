import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The grey card at the top of the main menu and of Support (wmenu5,
/// wsup1): the support car with headphones, a title and a blue link.
/// Sizes are wsup1.cjs `.pf` in px / 3.069.
class SupportChatCard extends StatelessWidget {
  const SupportChatCard({
    super.key,
    required this.title,
    required this.link,
    required this.onTap,
  });

  final String title;
  final String link;
  final VoidCallback onTap;

  static const background = Color(0xFFF1F2F7);
  static const linkBlue = Color(0xFF1F6FD6);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 23.5),
      child: Semantics(
        button: true,
        container: true,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(9.8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 78.2),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12.4, 10, 13, 10),
                child: Row(
                  children: [
                    // wsup1.cjs CAR, unchanged.
                    ExcludeSemantics(
                      child: SvgPicture.asset(
                        'assets/icons/support_car.svg',
                        width: 57.3,
                        height: 55.4,
                      ),
                    ),
                    const SizedBox(width: 11.7),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          KeepWordsText(
                            title,
                            style: MoveraPageText.style(14.3).copyWith(
                              fontWeight: FontWeight.w500,
                              height: 20.2 / 14.3,
                              letterSpacing: -0.2,
                              color: MoveraPageColors.ink,
                            ),
                          ),
                          KeepWordsText(
                            link,
                            style: MoveraPageText.style(
                              14,
                            ).copyWith(height: 20.2 / 14, color: linkBlue),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
