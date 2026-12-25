import 'package:flutter/material.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/content/driver_content_gate.dart'
    show driverStoreUri;
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:url_launcher/url_launcher.dart';

/// Owner 2026-12-25 (must-update-in-sheet-2.png): this version of the app is
/// below the minimum. The first of the Home sheet's reminders, in place of
/// the full page (MinVersionScreen, UpdateRequiredScreen): he cannot go
/// online or accept, everything else is in reach. "Update" opens the store.
class HomeUpdateReminder extends StatefulWidget {
  const HomeUpdateReminder({super.key, this.single = true, this.openStore});

  /// The only reminder: its button is full width, else beside its words.
  final bool single;

  /// Opens the store (tests record it).
  final Future<bool> Function(Uri store)? openStore;

  @override
  State<HomeUpdateReminder> createState() => _HomeUpdateReminderState();
}

class _HomeUpdateReminderState extends State<HomeUpdateReminder> {
  bool _failed = false;

  Future<void> _open() async {
    final store = MinAppVersion.storeUri(driverStoreUri().toString());
    bool opened;
    try {
      opened =
          await (widget.openStore?.call(store) ??
              launchUrl(store, mode: LaunchMode.externalApplication));
    } catch (_) {
      opened = false;
    }
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: InkWell(
      key: const ValueKey<String>('home-reminder-update'),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.single ? 66 : 0),
            child: HomeSheetRow(
              asset: AppAssets.homeBoldDownload,
              name: tr.minVersionTitle,
              status: tr.minVersionTooOld,
              detail: _failed ? tr.contentUpdateStoreFailed : null,
              button: widget.single ? null : tr.minVersionUpdate,
            ),
          ),
          if (widget.single)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                HomeSheetLook.pad,
                0,
                HomeSheetLook.pad,
                14.3,
              ),
              child: HomeSheetButton(tr.minVersionUpdate, wide: true),
            ),
        ],
      ),
    ),
  );
}
