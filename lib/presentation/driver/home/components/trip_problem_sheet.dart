import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';

/// A saved-trip problem the driver has to act on. The island only flashes
/// a heads-up; this sheet stays until the driver retries or closes it.
Future<void> showTripProblemSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
}) {
  final k = MoveraTokens.of(context);
  final ink = k.contentInk;
  final muted = k.problemMuted;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: k.surfaceRaised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        child: Column(
          key: const ValueKey<String>('trip-problem-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                color: ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: TextStyle(color: muted, fontSize: 15, height: 1.35),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey<String>('trip-problem-action'),
              onPressed: () {
                if (!popOwned(sheetContext)) return;
                onAction();
              },
              style: FilledButton.styleFrom(
                backgroundColor: ink,
                foregroundColor: k.contentOnInk,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => popOwned(sheetContext),
              style: TextButton.styleFrom(
                foregroundColor: muted,
                minimumSize: const Size.fromHeight(46),
              ),
              child: Text(tr.notNow),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A saved trip that cannot be read: close it (the raw record stays in
/// quarantine) or not now. True = close. Moved out of home.dart (its line
/// limit) for L-SOS-DIALOG-SCROLL-REST.
Future<bool?> askCloseUnreadableTrip(BuildContext context) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (context) => MoveraDialogTheme(
    child: AlertDialog(
      title: WholeWordsText(tr.savedTripCannotBeRead),
      content: Text(tr.tripSavedOnThisDeviceIs),
      actions: [
        TextButton(
          onPressed: () => popOwned(context, false),
          child: Text(tr.notNow),
        ),
        FilledButton(
          onPressed: () => popOwned(context, true),
          child: Text(tr.closeUnreadableTrip),
        ),
      ],
      // From text 1.6 the long message scrolls and both buttons stay on
      // the screen (as every other dialog since job 35); no text smaller.
      scrollable: isLargeText(context),
    ),
  ),
);
