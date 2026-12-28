import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/navigation_app.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/going_offline_banner.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// Driver group 5, status item 3: the driver's trip settings. Today one
/// choice, the navigation app the trip's map button opens (Google Maps,
/// the default, or Waze), and the way to the ride preferences (car types),
/// which the trip sheet's button opened by mistake before (G5 re-check
/// 2026-10-30 "Reseinställningar in trip sheet opens car types").
class TripSettings extends StatefulWidget {
  const TripSettings({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<TripSettings> createState() => _TripSettingsState();
}

class _TripSettingsState extends State<TripSettings> {
  late final _settings = widget.repository ?? SettingsRepository();

  @override
  void initState() {
    super.initState();
    NavigationAppSetting.load(_settings);
  }

  Future<void> _choose(NavigationApp app) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final saved = await NavigationAppSetting.save(app, _settings);
    if (!saved && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.navigationAppSaveFailed)));
    }
  }

  /// Trip settings in the new design (approved picture wtset1): the same
  /// choice, keys and pages as before, with the shared parts.
  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.tripSettings,
      listKey: const ValueKey<String>('trip-settings'),
      children: [
        MoveraSection(tr.navigationApp),
        ValueListenableBuilder<NavigationApp>(
          valueListenable: NavigationAppSetting.current,
          builder: (context, chosen, _) => MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              for (final (app, key) in const [
                (NavigationApp.googleMaps, 'trip-settings-google-maps'),
                (NavigationApp.waze, 'trip-settings-waze'),
              ])
                KeyedSubtree(
                  key: ValueKey<String>(key),
                  child: MoveraCheckRow(
                    title: app.displayName,
                    selected: app == chosen,
                    onTap: () => _choose(app),
                  ),
                ),
            ],
          ),
        ),
        MoveraNotice(tr.navigationAppHint),
        MoveraBand(
          children: [
            MoveraRow(
              key: const ValueKey<String>('trip-settings-ride-preferences'),
              title: tr.ridePreferences,
              onTap: () => pushSingle(
                context,
                RightToLeftTransition(const Preferences()),
              ),
            ),
          ],
        ),
        // v0.18.37 §61: Go offline after this trip (on a trip only); its
        // own widget, not on the approved picture (no trip there).
        const GoOfflineAfterTripRow(),
      ],
    );
  }
}
