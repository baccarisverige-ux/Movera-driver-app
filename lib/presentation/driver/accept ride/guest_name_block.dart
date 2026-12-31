import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// D3 (guest booking, contract v0.18.205 `guestBooking.driver`): the guest's
/// name big, with a grey "Guest of `holder`" under it.
/// Only for a guest ride; an ordinary ride keeps its own one-line name.
/// Spoken as one label: "Ali Omar, guest of Maria".
class GuestNameBlock extends StatelessWidget {
  const GuestNameBlock({
    super.key,
    required this.guestName,
    required this.holderName,
    this.nameStyle,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.textAlign,
  });

  final String guestName;

  /// The account holder's name; only its first word is shown.
  final String holderName;
  final TextStyle? nameStyle;
  final CrossAxisAlignment crossAxisAlignment;
  final TextAlign? textAlign;

  /// The light value of MoveraTokens.guestGrey, for pages not yet on
  /// the tokens.
  static const Color grey = Color(0xFF6B7280);

  /// The holder's first name, as "Guest of" shows it.
  static String firstOf(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? trimmed : trimmed.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    final holder = firstOf(holderName);
    return Semantics(
      label: holder.isEmpty
          ? guestName
          : tr.guestSpokenLabel(guestName, holder),
      excludeSemantics: true,
      child: Column(
        key: const ValueKey<String>('guest-name-block'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: [
          Text(
            guestName,
            key: const ValueKey<String>('guest-name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
            style: nameStyle,
          ),
          if (holder.isNotEmpty)
            Text(
              tr.guestOfName(holder),
              key: const ValueKey<String>('guest-of-holder'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: TextStyle(
                color: MoveraTokens.of(context).guestGrey,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}
