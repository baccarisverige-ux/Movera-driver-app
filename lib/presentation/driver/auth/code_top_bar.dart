import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_language_button.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The top of the code page in the new design (picture 18, wall4, approved
/// 24 Dec): back, the step dots in blue with "n / 3", and the language
/// switch. The same parts and names as [AuthTopBar], which the first
/// sign-in screen (17) keeps unchanged.
class CodeTopBar extends StatelessWidget {
  const CodeTopBar({
    super.key,
    required this.step,
    required this.totalSteps,
    required this.onBack,
  });

  final int step;
  final int totalSteps;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: onBack == null
                ? null
                : IconButton(
                    key: const ValueKey('auth-back'),
                    tooltip: tr.back,
                    padding: EdgeInsets.zero,
                    icon: MoveraStrokeIcon(
                      MoveraStroke.back,
                      size: 21.5,
                      color: MoveraTokens.of(context).text,
                    ),
                    onPressed: onBack,
                  ),
          ),
          Expanded(
            child: Semantics(
              label: tr.authStepOf('$step', '$totalSteps'),
              excludeSemantics: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= totalSteps; i++) ...[
                    if (i > 1) const SizedBox(width: 6),
                    AnimatedContainer(
                      duration: still
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      width: i == step ? 22 : 14,
                      height: 3.3,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: i == step
                            ? MoveraTokens.of(context).brand
                            : MoveraTokens.of(context).track,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: Padding(
              padding: EdgeInsets.only(right: isLargeText(context) ? 5 : 0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '$step / $totalSteps',
                  textAlign: TextAlign.right,
                  style:
                      MoveraPageText.style(
                        13,
                        color: MoveraTokens.of(context).textSecond,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
            ),
          ),
          const AuthLanguageButton(),
        ],
      ),
    );
  }
}
