import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_driver_services.dart';

/// Stale standing fix item 4 (lib/core/live/fix_freshness.dart): under the
/// online strip, "Your position is old — open Movera" while the position
/// the server holds nears its limit (the server would drop the driver from
/// dispatch). Nothing otherwise. A tap asks for a new position at once.
class StalePositionBanner extends StatelessWidget {
  const StalePositionBanner({
    super.key,
    this.warning,
    this.onTap,
    this.underStatusBar = false,
  });

  /// On Home nothing stands above the banner: its own colour then goes up
  /// behind the time, the signal and the battery.
  final bool underStatusBar;

  /// Tests pass their own; the app uses [StalePositionWarning.instance].
  final StalePositionWarning? warning;

  /// Default: a fresh send from the live reporter.
  final VoidCallback? onTap;

  static const amber = Color(0xFFFFF4D6);
  static const border = Color(0xFFE9C46A);
  static const ink = Color(0xFF3D2E00);

  void _refresh() {
    final reporter = LiveDriverServices.instance?.reporter;
    if (reporter != null && reporter.running) {
      unawaited(reporter.sendNow(fresh: true));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: (warning ?? StalePositionWarning.instance).stale,
    builder: (context, stale, _) {
      if (!stale) return const SizedBox.shrink();
      return Semantics(
        liveRegion: true,
        button: true,
        child: Material(
          color: MoveraTokens.of(context).staleGround,
          child: InkWell(
            key: const ValueKey('stale-position-banner'),
            onTap: onTap ?? _refresh,
            child: SafeArea(
              top: underStatusBar,
              bottom: false,
              left: false,
              right: false,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: border)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.gps_off_rounded,
                      size: 18,
                      color: MoveraTokens.of(context).staleInk,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr.staleFixBanner,
                        style: TextStyle(
                          color: MoveraTokens.of(context).staleInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
