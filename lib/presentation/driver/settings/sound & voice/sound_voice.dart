import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page.dart';

class SoundAndVoice extends StatefulWidget {
  const SoundAndVoice({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<SoundAndVoice> createState() => _SoundAndVoiceState();
}

class _SoundAndVoiceState extends State<SoundAndVoice> {
  /// W1-16: these do nothing yet, so they are not shown; their code and
  /// stored values stay.
  static const bool _showUnbuilt = false;

  double generalVolume = 0.35;

  /// Saved before or moved here. The offer sound follows a saved volume, so
  /// another switch must not save the start value.
  bool _volumeChosen = false;
  bool alwaysPlayRequests = true;
  bool voiceNavigation = true;
  bool readRiderMessages = false;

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
      final data = await _settings.read('sound');
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        if (data['generalVolume'] is num) {
          _volumeChosen = true;
          generalVolume = (data['generalVolume'] as num).toDouble().clamp(
            0.0,
            1.0,
          );
        }
        if (data['alwaysPlayRequests'] is bool) {
          alwaysPlayRequests = data['alwaysPlayRequests'] as bool;
        }
        if (data['voiceNavigation'] is bool) {
          voiceNavigation = data['voiceNavigation'] as bool;
        }
        if (data['readRiderMessages'] is bool) {
          readRiderMessages = data['readRiderMessages'] as bool;
        }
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
    try {
      await _settings.save('sound', {
        if (_volumeChosen) 'generalVolume': generalVolume,
        'alwaysPlayRequests': alwaysPlayRequests,
        'voiceNavigation': voiceNavigation,
        'readRiderMessages': readRiderMessages,
      });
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

  /// Sound & voice in the new design (approved picture wsnd1): the same
  /// settings, saving and states as before, with the shared parts.
  @override
  Widget build(BuildContext context) {
    ValueChanged<bool>? change(void Function(bool) set) => !_canEdit
        ? null
        : (value) {
            if (!_canEdit) return;
            setState(() => set(value));
            _persistSettings();
          };
    return MoveraPage(
      title: tr.soundVoice,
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
        // L-a Q3 (owner 2026-11-06): no "Local demo preferences" text.
        MoveraSection(tr.volume),
        MoveraBand(
          children: [
            // One name for a screen reader: the row's own.
            MergeSemantics(
              child: MoveraRow(
                icon: MoveraIcon.volumeLoud,
                title: tr.generalVolume,
                subtitleWidget: MoveraSlider(
                  value: generalVolume,
                  semanticFormatterCallback: (value) =>
                      '${(value * 100).round()}%',
                  onChanged: !_canEdit
                      ? null
                      : (value) {
                          if (!_canEdit) return;
                          setState(() {
                            generalVolume = value;
                            _volumeChosen = true;
                          });
                          _persistSettings();
                        },
                ),
              ),
            ),
            if (_showUnbuilt)
              MoveraSwitchRow(
                icon: MoveraIcon.bell,
                title: tr.alwaysPlayTripRequests,
                subtitle: tr.playsEvenWhenPhoneIsSilent,
                value: alwaysPlayRequests,
                onChanged: change((v) => alwaysPlayRequests = v),
              ),
          ],
        ),
        MoveraSection(tr.voice),
        MoveraBand(
          children: [
            if (_showUnbuilt)
              MoveraSwitchRow(
                icon: MoveraIcon.routing2,
                title: tr.voiceNavigation,
                subtitle: tr.spokenTurnsWhileYouDrive,
                value: voiceNavigation,
                onChanged: change((v) => voiceNavigation = v),
              ),
            MoveraSwitchRow(
              icon: MoveraIcon.chatRoundDots,
              title: tr.readRiderMessages,
              subtitle: tr.readsNewChatMessagesAloud,
              value: readRiderMessages,
              onChanged: change((v) => readRiderMessages = v),
            ),
          ],
        ),
        if (_showUnbuilt)
          MoveraButtons(sideBySide: true, [
            MoveraButton.white(label: tr.testAlerts, onTap: _onTestAlerts),
            MoveraButton.white(label: tr.testVoice, onTap: _onTestVoice),
          ]),
      ],
    );
  }

  void _onTestAlerts() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr.playingAlertSoundMock)));
  }

  void _onTestVoice() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr.playingVoiceSoundMock)));
  }
}
