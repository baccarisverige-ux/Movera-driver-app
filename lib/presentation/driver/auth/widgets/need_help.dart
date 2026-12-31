import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/support/support_details.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// A small "Need help?" before sign-in (owner 2026-10-29: "It's not help
/// page !! It's only written need help ? When clic user can see info").
/// A tap shows a sheet with Movera's support e-mail, phone and company
/// details, or "Contact details coming soon" while they are not filled in.
class NeedHelpLink extends StatelessWidget {
  const NeedHelpLink({super.key, this.details = moveraSupportDetails});

  /// The built-in details, used while no admin details were ever read.
  final SupportDetails details;

  void _show(BuildContext context) {
    // BQ-V14: the admin's Content › Legal company (`GET /legal/{country}`,
    // kept offline) wins over the built-in details.
    final c = DriverLegal.instance.current?.company ?? const {};
    final admin = SupportDetails.fromLegalCompany(c);
    final details = admin.isEmpty ? this.details : admin;
    // Picture 19 (wall4, approved 24 Dec): the shared sheet over the
    // sign-in screen, Need help? with the X, then one row per detail, the
    // name at the left and the detail at the right.
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: moveraSheetBarrier,
      elevation: 0,
      builder: (context) => MoveraSheet(
        key: const ValueKey('auth-need-help-box'),
        title: tr.authNeedHelp,
        closeKey: const ValueKey('auth-need-help-close'),
        child: details.isEmpty
            ? MoveraInset(
                child: KeepWordsText(
                  tr.authHelpComingSoon,
                  textKey: const ValueKey('auth-need-help-soon'),
                  style: MoveraPageText.second.copyWith(
                    color: MoveraTokens.of(context).textSecond,
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: MoveraTokens.of(context).line,
                  ),
                  MoveraBand(
                    separator: MoveraSeparator.full,
                    bottomLine: false,
                    children: [
                      if (details.email.trim().isNotEmpty)
                        _row(context, tr.authHelpEmail, details.email.trim()),
                      if (details.phone.trim().isNotEmpty)
                        _row(context, tr.authHelpPhone, details.phone.trim()),
                      if (details.company.trim().isNotEmpty)
                        _row(
                          context,
                          tr.authHelpCompany,
                          details.company.trim(),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  /// One detail: its name at the left, the detail at the right (it can be
  /// selected and copied). At large text the detail goes under its name.
  static Widget _row(BuildContext context, String label, String value) {
    final name = KeepWordsText(
      label,
      style: MoveraPageText.row.copyWith(color: MoveraTokens.of(context).text),
    );
    final large = isLargeText(context);
    final detail = SelectableText(
      value,
      textAlign: large ? TextAlign.start : TextAlign.end,
      style: MoveraPageText.style(
        15.64,
        color: MoveraTokens.of(context).textSecond,
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 13),
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, const SizedBox(height: 4), detail],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name,
                  const SizedBox(width: 16),
                  Expanded(child: detail),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      key: const ValueKey('auth-need-help'),
      onPressed: () => _show(context),
      style: TextButton.styleFrom(
        foregroundColor: AuthPalette.of(context).muted,
        minimumSize: const Size(0, 36),
      ),
      child: Text(
        tr.authNeedHelp,
        style: AuthText.of(context).urbanist(
          size: 13,
          weight: FontWeight.w600,
          color: AuthPalette.of(context).muted,
        ),
      ),
    ),
  );
}
