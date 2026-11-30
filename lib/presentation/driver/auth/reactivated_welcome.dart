import 'package:flutter/material.dart';
import 'package:movera/core/l10n/profile_l10n.dart';

/// Contract v0.18.188 (`contract.json#deletionFollowUp.reactivation`; owner
/// 2026-11-29): after a sign-in that reactivated a deleted account within the
/// 30 days, one short message (text PROPOSED, waiting for the owner OK).
void showReactivatedWelcome(BuildContext context) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.showSnackBar(
    SnackBar(
      key: const ValueKey('reactivated-welcome'),
      backgroundColor: Colors.black,
      content: Text(
        ptr.acctReactivatedWelcome,
        style: const TextStyle(color: Colors.white),
      ),
      duration: const Duration(seconds: 6),
    ),
  );
}
