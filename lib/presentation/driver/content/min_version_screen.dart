import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:url_launcher/url_launcher.dart';

/// Contract v0.18.154 P16c (`contract.json#appUpdate.apps`): this build is
/// below the zone's minimum version. One full screen over every screen,
/// "Update Movera to continue", with Update (the zone's store link for
/// this platform, else [fallbackStore]) and SOS. It goes away only when a
/// newer driver document says the version is OK.
/// Not opened since 2026-12-25: a reminder in Home's sheet says it
/// (home_update_reminder.dart).
class MinVersionScreen extends StatefulWidget {
  const MinVersionScreen({
    super.key,
    required this.onSos,
    required this.fallbackStore,
    this.openStore,
  });

  final VoidCallback onSos;
  final String fallbackStore;
  final Future<bool> Function(Uri store)? openStore;

  @override
  State<MinVersionScreen> createState() => _MinVersionScreenState();
}

class _MinVersionScreenState extends State<MinVersionScreen> {
  bool _failed = false;

  Future<void> _open() async {
    final uri = MinAppVersion.storeUri(widget.fallbackStore);
    var opened = false;
    try {
      opened =
          await (widget.openStore ??
              (uri) =>
                  launchUrl(uri, mode: LaunchMode.externalApplication))(uri);
    } catch (_) {
      opened = false;
    }
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        key: const ValueKey<String>('min-version-required'),
        color: MoveraTokens.of(context).contentGround,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Icon(
                  Icons.system_update_rounded,
                  size: 56,
                  color: MoveraTokens.of(context).contentInk,
                ),
                const SizedBox(height: 18),
                Text(
                  tr.minVersionTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: MoveraTokens.of(context).contentInk,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  tr.minVersionBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: MoveraTokens.of(context).contentMuted,
                    fontSize: 15,
                    height: 1.45,
                  ),
                ),
                const Spacer(),
                if (_failed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      tr.contentUpdateStoreFailed,
                      key: const ValueKey<String>('min-version-store-failed'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: MoveraTokens.of(context).contentRed,
                      ),
                    ),
                  ),
                FilledButton(
                  key: const ValueKey<String>('min-version-update'),
                  onPressed: _open,
                  style: FilledButton.styleFrom(
                    backgroundColor: MoveraTokens.of(context).contentInk,
                    foregroundColor: MoveraTokens.of(context).contentOnInk,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    tr.minVersionUpdate,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey<String>('min-version-sos'),
                  onPressed: widget.onSos,
                  style: OutlinedButton.styleFrom(
                    // SOS red: fixed, the same in both modes.
                    foregroundColor: MoveraSafetyColors.sos,
                    minimumSize: const Size.fromHeight(50),
                    side: BorderSide(color: MoveraSafetyColors.sos),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.sos_rounded),
                  label: Text(tr.safetySos),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
