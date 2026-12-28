import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The light card at the top of the main menu and of Support (wmenu5,
/// wsup1): the AI support robot, a title and a blue link.
/// Sizes are wsup1.cjs `.pf` in px / 3.069. T16 (owner approved,
/// APPROVED-driver-menu-ai.png): the robot replaces the car, the card is
/// lighter; words, layout and tap unchanged.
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

  static const background = Color(0xFFF8F8FB);
  static const linkBlue = Color(0xFF1F6FD6);
  static const robotAsset = 'assets/images/support_robot.png';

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
                    // T16: the AI robot (the rider app's picture), a 50 px
                    // circle in the car's old place: 55.4 high, and as wide
                    // as the car drew (its 176 x 170 shape), so the words
                    // stay exactly where they were.
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 55.4 * 176 / 170,
                        height: 55.4,
                        child: Center(
                          child: ClipOval(
                            child: Image.asset(
                              robotAsset,
                              key: const ValueKey<String>('support-card-robot'),
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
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
