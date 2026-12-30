import 'dart:math' as math;
import 'dart:async';

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/sound/offer_sound_sync.dart';
import 'package:movera/core/sound/offer_sounds.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/offer_sound_list.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// Sound & voice (owner-approved mockup 1, 30 Dec 2026; plan section 5.8):
/// every row works. Each value is the driver's own choice once he changed
/// it, else the country's start value (contract v0.18.346 driverSound).
class SoundAndVoice extends StatefulWidget {
  const SoundAndVoice({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<SoundAndVoice> createState() => _SoundAndVoiceState();
}

class _SoundAndVoiceState extends State<SoundAndVoice> {
  double generalVolume = SoundSettings.volume.value;
  bool alwaysPlayRequests = SoundSettings.alwaysPlayRequests.value;
  String offerSound = SoundSettings.offerSound.value;
  bool tripVoice = SoundSettings.tripVoice.value;
  bool voiceNavigation = SoundSettings.navigationVoice.value;
  bool navigationLower = SoundSettings.navigationLower.value;
  bool readRiderMessages = false;
  bool tripEvents = SoundSettings.tripEvents.value;
  bool deviceIssues = SoundSettings.deviceIssues.value;

  /// The section as saved (old keys kept, the driver's own list).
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

  /// The values the rows show: the driver's own, else the start values.
  void _show() {
    generalVolume = SoundSettings.volume.value;
    alwaysPlayRequests = SoundSettings.alwaysPlayRequests.value;
    offerSound = SoundSettings.offerSound.value;
    tripVoice = SoundSettings.tripVoice.value;
    voiceNavigation = SoundSettings.navigationVoice.value;
    navigationLower = SoundSettings.navigationLower.value;
    tripEvents = SoundSettings.tripEvents.value;
    deviceIssues = SoundSettings.deviceIssues.value;
    // Off until the driver turns it on (the admin's chat start value is
    // per trip: chat.readAloudDefault).
    readRiderMessages = SoundSettings.readRiderMessagesOwn ?? false;
  }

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
      _saved = Map<String, Object?>.of(data);
      SoundSettings.takeSaved('sound', _saved);
      setState(() {
        _loading = false;
        _show();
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
    if (!mounted || _loading || _restoreFailed) return false;
    final revision = ++_saveRevision;
    var saved = false;
    try {
      await _settings.save('sound', Map<String, dynamic>.of(_saved));
      saved = true;
    } catch (_) {
      saved = false;
    }
    if (mounted && revision == _saveRevision) {
      setState(() => _saveFailed = !saved);
    }
    return saved;
  }

  /// The driver changed [key]: in use at once, shown, saved.
  void _choose(String key, Object value) {
    if (!_canEdit) return;
    _saved = SoundSettings.choose('sound', key, value);
    // Trip voice off: what is being said stops now.
    if (key == 'tripVoice' && value == false) TripVoice.quiet();
    setState(_show);
    _persistSettings();
  }

  void _openOfferSounds() => pushSingle(
    context,
    RightToLeftTransition(
      OfferSoundList(
        chosen: offerSound,
        onChoose: (id) {
          // Saved from the list page: Sound & voice is not on top there.
          _saved = SoundSettings.choose('sound', 'offerSound', id);
          if (mounted) setState(_show);
          _persistSettings();
          // To the server too, when it can take it (never waited for).
          unawaited(OfferSoundSync.chosen(id));
        },
      ),
    ),
  );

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
    // Is there a man voice for the app language? (the hint, owner V1)
    unawaited(TripVoice.manVoice());
  }

  @override
  Widget build(BuildContext context) {
    ValueChanged<bool>? change(String key) =>
        !_canEdit ? null : (value) => _choose(key, value);
    // The other voice switches work only while Trip voice is on (owner
    // ~19:05 UTC 30 Dec): grey while it is off.
    ValueChanged<bool>? voiceChange(String key) =>
        tripVoice ? change(key) : null;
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
                subtitleWidget: _VolumeWithMark(
                  value: generalVolume,
                  recommended: SoundSettings.defaults.volume,
                  onChanged: !_canEdit
                      ? null
                      : (value) => _choose('generalVolume', value),
                ),
              ),
            ),
            // Owner GO ~19:30 UTC 30 Dec (mockup 6): the new-offer sound,
            // one of 11; the list opens on a tap.
            MoveraRow(
              key: const ValueKey('sound-offer-sound-row'),
              icon: MoveraIcon.musicNote,
              title: tr.soundOfferSound,
              value: OfferSounds.name(offerSound),
              onTap: _canEdit ? _openOfferSounds : null,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.bell,
              title: tr.alwaysPlayTripRequests,
              subtitle: tr.soundAlwaysPlaySubtitle,
              value: alwaysPlayRequests,
              onChanged: change('alwaysPlayRequests'),
            ),
          ],
        ),
        MoveraButtons([
          MoveraButton.white(
            key: const ValueKey('sound-test-alerts'),
            label: tr.testAlerts,
            onTap: _onTestAlerts,
          ),
        ]),
        MoveraSection(tr.voice),
        // Owner ~19:05 UTC 30 Dec (Rules decisions line 47): one man voice,
        // on / off only. Off: the app says nothing (sounds, banner and
        // flash stay).
        MoveraBand(
          children: [
            MoveraSwitchRow(
              key: const ValueKey('sound-voice-row'),
              icon: MoveraIcon.userSpeak,
              title: tr.soundVoiceRowTitle,
              value: tripVoice,
              onChanged: change('tripVoice'),
            ),
          ],
        ),
        // No man voice on this phone for the app language (owner V1).
        ValueListenableBuilder<bool>(
          valueListenable: TripVoice.noManVoice,
          builder: (context, none, _) => none
              ? MoveraNotice(
                  tr.soundNoManVoiceHint,
                  key: const ValueKey('sound-no-man-voice'),
                )
              : const SizedBox.shrink(),
        ),
        MoveraBand(
          children: [
            MoveraSwitchRow(
              icon: MoveraIcon.routing2,
              title: tr.voiceNavigation,
              subtitle: tr.spokenTurnsWhileYouDrive,
              value: voiceNavigation,
              onChanged: voiceChange('voiceNavigation'),
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.volumeLoud,
              title: tr.soundNavigationLower,
              subtitle: tr.soundNavigationLowerSubtitle,
              value: navigationLower,
              onChanged: voiceChange('navigationLower'),
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.chatRoundDots,
              title: tr.readRiderMessages,
              subtitle: tr.readsNewChatMessagesAloud,
              value: readRiderMessages,
              onChanged: voiceChange('readRiderMessages'),
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.taxi,
              title: tr.soundTripEvents,
              subtitle: tr.soundTripEventsSubtitle,
              value: tripEvents,
              onChanged: voiceChange('tripEvents'),
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.smartphone,
              title: tr.soundDeviceIssues,
              subtitle: tr.soundDeviceIssuesSubtitle,
              value: deviceIssues,
              onChanged: voiceChange('deviceIssues'),
            ),
          ],
        ),
        MoveraButtons([
          MoveraButton.white(
            key: const ValueKey('sound-test-voice'),
            label: tr.testVoice,
            onTap: tripVoice && _canEdit ? _onTestVoice : null,
          ),
        ]),
      ],
    );
  }

  /// The offer sound once, as an offer plays it.
  void _onTestAlerts() => unawaited(RadarOfferSound.playTest());

  /// A sample in the trip voice.
  void _onTestVoice() =>
      TripVoice.speak(tr.soundSaySample, kind: VoiceKind.test);
}

/// The volume slider with a small "Recommended" mark under the start
/// value (owner Q9: 70 %).
class _VolumeWithMark extends StatelessWidget {
  const _VolumeWithMark({
    required this.value,
    required this.recommended,
    required this.onChanged,
  });

  final double value;
  final double recommended;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoveraSlider(
          value: value,
          semanticFormatterCallback: (v) => '${(v * 100).round()}%',
          onChanged: onChanged,
        ),
        // A mark for the eyes: the slider says its own percent.
        ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, box) {
              // Wider with large text, so the word never breaks.
              final markWidth = math.min(
                box.maxWidth,
                MediaQuery.textScalerOf(context).scale(140),
              );
              final x = (box.maxWidth * recommended - markWidth / 2).clamp(
                0.0,
                (box.maxWidth - markWidth).clamp(0.0, double.infinity),
              );
              return Padding(
                padding: EdgeInsets.only(left: x, bottom: 4),
                child: SizedBox(
                  width: markWidth,
                  child: Column(
                    children: [
                      Container(width: 1.6, height: 6, color: k.textSecond),
                      const SizedBox(height: 2),
                      // One line at any text size (smaller only if it
                      // must be).
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          tr.soundRecommended,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: MoveraPageText.second.copyWith(
                            fontSize: 12.5,
                            color: k.textSecond,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
