import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/widgets/movera_page.dart';

/// The few parts only the sign-up pages need on top of the shared ones
/// (P6, pictures wall4 18 to 22 and wall5, approved 24 Dec). Everything else
/// comes from movera_page.dart.

/// The big heading on the grey of a page without a header title ("Let's set
/// up your account", "Enter your code"): 21.5 pt, weight 600.
final signupHeading = MoveraPageText.style(
  21.5,
  weight: FontWeight.w600,
  line: 27,
  spacing: -.3,
);

/// "Contact support" at the end of a sign-up page, for a driver who is
/// signed in (owner 2026-12-22). [off] while the page is sending.
class SignupSupportLink extends StatelessWidget {
  const SignupSupportLink({super.key, this.off = false});

  final bool off;

  @override
  Widget build(BuildContext context) => MoveraTextButton(
    key: const ValueKey('signup-contact-support'),
    label: tr.contactSupport,
    onTap: off
        ? null
        : () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => supportScreen())),
  );
}
