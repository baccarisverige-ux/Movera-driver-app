import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';

class DemoModeBanner extends StatelessWidget {
  const DemoModeBanner({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Semantics(
      label: tr.demoModeNoAccount,
      child: ColoredBox(
        color: MoveraTokens.of(context).rideCanvas,
        child: Padding(
          padding: EdgeInsets.all(4),
          child: Center(
            child: Text(
              tr.demoModeNoAccount,
              style: TextStyle(
                fontSize: 12,
                color: MoveraTokens.of(context).slateInk,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
