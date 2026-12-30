import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/constants/appcolors.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract v0.18.37 §61 (go offline after trips): under the trip sheet's
/// header, full width, "Going offline after this trip" with Undo while the
/// server holds the plan (`Driver.offlineAfterTrip`). Nothing while it does
/// not. Screenshot review 2026-11-05: never beside the header (it cut the
/// header text at 390 px).
class GoingOfflineBanner extends StatelessWidget {
  const GoingOfflineBanner({super.key});

  // Owner design 2026-11-29 (Rules plan/screens-2026-11-28/radar-on-trip/
  // banner-simple-sv-fr-en.png): a thin white box, red power icon (the Log
  // out red), black text, black underlined Undo. No amber, no blue.
  // Dark mode G2: white box, red icon, black words and border are
  // MoveraTokens (surfaceRaised, offlineRed, textBlack, offlineBorder).

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: OfflineAfterTrips.pending,
    builder: (context, pending, _) {
      if (!pending) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Container(
          key: const ValueKey('trip-bar-going-offline'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 0, 4, 0),
          decoration: BoxDecoration(
            color: MoveraTokens.of(context).surfaceRaised,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MoveraTokens.of(context).offlineBorder),
          ),
          child: Row(
            children: [
              Icon(
                Icons.power_settings_new_rounded,
                size: 18,
                color: MoveraTokens.of(context).offlineRed,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr.goingOfflineAfterTrip,
                  style: TextStyle(
                    color: MoveraTokens.of(context).textBlack,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              UndoButton(
                key: const ValueKey('trip-bar-going-offline-undo'),
                plain: true,
                onPressed: () =>
                    unawaited(_undo(context, OfflineAfterTrips.undoAction)),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Undo of "Going offline after this trip": a real button (accent colour,
/// at least 48 × 48 px to tap).
class UndoButton extends StatelessWidget {
  const UndoButton({super.key, required this.onPressed, this.plain = false});
  final VoidCallback onPressed;

  /// The trip-sheet banner's look (owner 2026-11-29): black, semibold,
  /// underlined. The Trip settings row keeps the accent button.
  final bool plain;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: plain
          ? MoveraTokens.of(context).textBlack
          : AppColor.primary,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    onPressed: onPressed,
    // Weight on the Text (merged with the theme font), not styleFrom textStyle (it drops the font family).
    child: Text(
      tr.goingOfflineUndo,
      style: plain
          ? TextStyle(
              color: MoveraTokens.of(context).textBlack,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: MoveraTokens.of(context).textBlack,
            )
          : const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    ),
  );
}

Future<void> _undo(
  BuildContext context,
  Future<String?> Function()? run,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failed = await run?.call();
  if (failed != null) messenger?.showSnackBar(SnackBar(content: Text(failed)));
}

/// Trip settings row: "Go offline after this trip" (live build, on a trip),
/// in the same white card and text style as the other rows. He keeps the
/// trip; the server stops new offers at once.
class GoOfflineAfterTripRow extends StatelessWidget {
  const GoOfflineAfterTripRow({super.key});

  @override
  Widget build(BuildContext context) {
    final live = LiveDriverServices.instance?.presence;
    if (live == null || !live.onTrip) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: OfflineAfterTrips.pending,
      // The new design (SPEC-BUILD rule 2: a state the picture does not
      // show gets the same design): one row of the shared parts, as the
      // rows of Trip settings; same words, keys, Undo and handlers.
      builder: (context, pending, _) => MoveraBand(
        children: [
          MoveraRow(
            key: const ValueKey('trip-settings-go-offline'),
            icon: MoveraIcon.logOut,
            title: pending ? tr.goingOfflineAfterTrip : tr.goOfflineAfterTrip,
            titleKey: const ValueKey('trip-settings-go-offline-title'),
            chevron: false,
            trailing: pending
                ? UndoButton(
                    key: const ValueKey('trip-settings-go-offline-undo'),
                    onPressed: () =>
                        unawaited(_undo(context, live.undoGoOffline)),
                  )
                : null,
            onTap: pending
                ? null
                : () => unawaited(_undo(context, live.goOffline)),
          ),
        ],
      ),
    );
  }
}
