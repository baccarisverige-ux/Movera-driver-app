import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens.dart';
import 'package:movera/presentation/driver/pin%20verification/pin_verification.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/settings/trip_settings.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/movera_page.dart';

class Settings extends StatefulWidget {
  const Settings({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<Settings> createState() => _SettingsState();
}

/// App settings in the new design (approved picture wset3, 2026-12-24):
/// the shared parts of movera_page.dart; the same rows, order, keys and
/// handlers as before.
class _SettingsState extends State<Settings> {
  late final _settings = widget.repository ?? SettingsRepository();

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.appSettings,
      children: [
        MoveraBand(
          children: [
            MoveraRow(
              icon: MoveraIcon.volumeLoud,
              title: tr.soundVoice,
              onTap: () => pushSingle(
                context,
                RightToLeftTransition(const SoundAndVoice()),
              ),
            ),
            // G5 status item 3: the navigation app (Google Maps / Waze).
            MoveraRow(
              key: const ValueKey<String>('settings-trip-settings'),
              icon: MoveraIcon.routing2,
              title: tr.tripSettings,
              onTap: () => pushSingle(
                context,
                RightToLeftTransition(const TripSettings()),
              ),
            ),
            // Dark mode S1: with the build flag off the row is exactly as
            // before; with it on, it shows and changes Auto / Light / Dark.
            if (DriverAppearance.isOn)
              _darkModeRow()
            else
              MoveraRow(
                icon: MoveraIcon.moon,
                title: tr.darkMode,
                value: LiveDriverServices.active
                    ? tr.acctComingSoon
                    : tr.unavailableInDemo,
              ),
            _languageRow(),
          ],
        ),
        MoveraBand(
          children: [
            MoveraRow(
              icon: MoveraIcon.accessibility,
              title: tr.accessibility,
              onTap: () => pushSingle(
                context,
                RightToLeftTransition(const Accessibility()),
              ),
            ),
            MoveraRow(
              icon: MoveraIcon.password,
              title: tr.pinVerification,
              onTap: () => pushSingle(
                context,
                RightToLeftTransition(const PinVerification()),
              ),
            ),
            MoveraRow(
              icon: MoveraIcon.phone,
              title: tr.emergencyContacts,
              onTap: () => pushSingle(
                context,
                RightToLeftTransition(const EmergencyContactsScreen()),
              ),
            ),
            MoveraRow(
              icon: MoveraIcon.shield,
              title: tr.safety,
              onTap: () => showSafetyToolKitSheet(context),
            ),
            // v0.18.189 (contract.json#biometricSignIn.apps.switch): hidden
            // on the web, in the demo and without biometrics. Its own look
            // is package P6's (sign-in), not changed here.
            const BiometricSettingRow(),
          ],
        ),
      ],
    );
  }

  /// Round 4 (Q48/Q49): the app's language, "SV · Svenska". The zone sets
  /// the default; the driver's pick is saved and wins.
  Widget _languageRow() {
    return ValueListenableBuilder<String>(
      valueListenable: DriverLanguage.current,
      builder: (context, code, _) => KeyedSubtree(
        key: const ValueKey<String>('settings-language'),
        child: MoveraRow(
          icon: MoveraIcon.global,
          title: tr.language,
          value: DriverLanguage.label(code),
          onTap: _pickLanguage,
        ),
      ),
    );
  }

  static String _modeWord(AppearanceMode mode) => switch (mode) {
    AppearanceMode.auto => tr.appearanceAuto,
    AppearanceMode.light => tr.appearanceLight,
    AppearanceMode.dark => tr.appearanceDark,
  };

  /// Dark mode S1 (behind MOVERA_DARK_MODE: shown in the iOS and Android
  /// builds, not on the web; owner 2026-12-31 "iOS and android").
  Widget _darkModeRow() => ValueListenableBuilder<AppearanceMode>(
    valueListenable: DriverAppearance.mode,
    builder: (context, mode, _) => KeyedSubtree(
      key: const ValueKey<String>('settings-dark-mode'),
      child: MoveraRow(
        icon: MoveraIcon.moon,
        title: tr.darkMode,
        value: _modeWord(mode),
        onTap: _pickAppearance,
      ),
    ),
  );

  Future<void> _pickAppearance() async {
    final picked = await showMoveraSheet<AppearanceMode>(
      context: context,
      title: tr.darkMode,
      builder: (sheet) => MoveraBand(
        bottomLine: false,
        separator: MoveraSeparator.text,
        children: [
          for (final mode in AppearanceMode.values)
            KeyedSubtree(
              key: ValueKey<String>('settings-dark-mode-${mode.name}'),
              child: MoveraCheckRow(
                title: _modeWord(mode),
                selected: mode == DriverAppearance.mode.value,
                onTap: () => Navigator.of(sheet).pop(mode),
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    try {
      await DriverAppearance.choose(picked, _settings);
    } catch (_) {
      // Used now all the same; only the save on the phone failed.
    }
  }

  Future<void> _pickLanguage() async {
    final picked = await showMoveraSheet<String>(
      context: context,
      title: tr.languageTitle,
      builder: (sheet) => MoveraBand(
        bottomLine: false,
        separator: MoveraSeparator.text,
        children: [
          for (final code in DriverLanguage.available)
            KeyedSubtree(
              key: ValueKey<String>('settings-language-$code'),
              child: MoveraCheckRow(
                title: DriverLanguage.label(code),
                subtitle: code == DriverLanguage.zoneDefault
                    ? tr.languageZoneDefault
                    : null,
                selected: code == DriverLanguage.current.value,
                onTap: () => Navigator.of(sheet).pop(code),
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    try {
      await DriverLanguage.choose(picked, _settings);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.languageSaveFailed)));
    }
  }
}
