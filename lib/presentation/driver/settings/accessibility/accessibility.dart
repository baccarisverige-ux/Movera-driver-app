import 'package:movera/core/session/driver_composition_guard.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/settings/not_built_options.dart';

class Accessibility extends StatefulWidget {
  const Accessibility({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<Accessibility> createState() => _AccessibilityState();
}

class _AccessibilityState extends State<Accessibility> {
  // SOUND-VOICE: the start values come from the config (driverSound.flash,
  // off; driverSound.vibrate, on); the driver's own choice wins.
  bool _flash = SoundSettings.flash.value;
  // Owner 2026-10-31 (G4): vibration for offers starts on for every
  // driver; he can turn it off.
  bool _vibration = OfferAlertSettings.vibrate.value;

  /// The section as saved (the driver's own list, SoundSettings).
  Map<String, Object?> _saved = const {};

  late final _settings = widget.repository ?? SettingsRepository();
  bool _loading = true;
  bool _restoreFailed = false;
  bool _restoring = false;
  bool _saveFailed = false;
  bool _retryingSave = false;
  int _saveRevision = 0;
  bool get _canEdit =>
      mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      !_loading &&
      !_restoreFailed;
  Future<void> _restoreSettings() async {
    if (_restoring || !mounted) return;
    _restoring = true;
    setState(() {
      _loading = true;
      _restoreFailed = false;
    });
    try {
      final data = await _settings.read('accessibility');
      if (!mounted) {
        return;
      }
      _saved = Map<String, Object?>.of(data);
      // The flash and the vibration play by what this page shows.
      SoundSettings.takeSaved('accessibility', _saved);
      setState(() {
        _loading = false;
        _flash = SoundSettings.flash.value;
        _vibration = OfferAlertSettings.vibrate.value;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _restoreFailed = true;
        });
      }
    } finally {
      _restoring = false;
    }
  }

  Future<bool> _persistSettings() async {
    if (!_canEdit) return false;
    final revision = ++_saveRevision;
    var saved = false;
    // The switch the driver changed becomes his own choice; in use at once.
    // G4-E6: offers (and the web push) vibrate only while this is on.
    final shown = SoundSettings.shown('accessibility');
    if (shown['flash'] != _flash) {
      _saved = SoundSettings.choose('accessibility', 'flash', _flash);
    }
    if (shown['vibration'] != _vibration) {
      _saved = SoundSettings.choose('accessibility', 'vibration', _vibration);
    }
    try {
      await _settings.save('accessibility', Map<String, dynamic>.of(_saved));
      saved = true;
    } catch (_) {
      saved = false;
    }
    if (mounted && revision == _saveRevision) {
      setState(() => _saveFailed = !saved);
    }
    return saved;
  }

  Future<void> _retrySave() async {
    if (!_canEdit || _retryingSave) return;
    setState(() => _retryingSave = true);
    try {
      await _persistSettings();
    } finally {
      if (mounted) setState(() => _retryingSave = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _restoreSettings();
  }

  void _openHearing() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return MoveraDialogTheme(
          child: AlertDialog(
            backgroundColor: MoveraTokens.of(context).dialogBox,
            title: WholeWordsText(tr.hearing),
            content: Text(
              driverDemoFeatures
                  ? tr.demoPreviewNoInformationIsShared
                  : tr.hearingComingSoon,
            ),
            actions: [
              TextButton(
                onPressed: () => popOwned(dialogContext),
                child: Text(tr.notNow),
              ),
              FilledButton(
                onPressed: () => popOwned(dialogContext),
                style: FilledButton.styleFrom(
                  backgroundColor: MoveraTokens.of(context).slateInk,
                  foregroundColor: MoveraTokens.of(context).contentOnInk,
                ),
                child: Text(driverDemoFeatures ? tr.closePreview : tr.close),
              ),
            ],
            // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
            scrollable: isLargeText(dialogContext),
          ),
        );
      },
    );
  }

  ValueChanged<bool>? _change(void Function(bool) set) => !_canEdit
      ? null
      : (value) {
          if (!_canEdit) return;
          setState(() => set(value));
          _persistSettings();
        };

  /// Accessibility in the new design (approved picture wacc1): the same
  /// settings, saving, states and Hearing dialog as before.
  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.accessibility,
      children: [
        if (_loading) const MoveraLoadingLine(),
        if (_saveFailed)
          MoveraInset(
            child: MoveraTextButton(
              key: const ValueKey('settings-save-retry'),
              label: _retryingSave
                  ? tr.savingPreferencesEllipsis
                  : tr.changesNotSavedRetry,
              onTap: _retryingSave ? null : _retrySave,
            ),
          ),
        if (_restoreFailed)
          MoveraInset(
            child: MoveraTextButton(
              label: tr.couldNotLoadSavedPreferencesRetry,
              onTap: _restoreSettings,
            ),
          ),
        // Not built yet, so not shown (owner 2026-12-25).
        if (NotBuiltOptions.hearing)
          MoveraBand(
            children: [
              MoveraRow(
                icon: MoveraIcon.userSpeak,
                title: tr.hearing,
                subtitle: tr.tellRidersIfYouAreDeaf,
                onTap: _openHearing,
              ),
            ],
          ),
        MoveraBand(
          children: [
            MoveraSwitchRow(
              icon: MoveraIcon.bolt,
              title: tr.flashForRequests,
              subtitle: tr.soundFlashSubtitle,
              value: _flash,
              onChanged: _change((v) => _flash = v),
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.smartphoneVibration,
              title: tr.vibrationForRequests,
              subtitle: tr.phoneVibratesWhenRequestArrives,
              value: _vibration,
              onChanged: _change((v) => _vibration = v),
            ),
          ],
        ),
        MoveraNotice(
          driverDemoFeatures
              ? tr.localDemoPreferencesSavedOnThis
              : tr.accessibilitySavedOnPhone,
          center: true,
        ),
      ],
    );
  }
}
