import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import 'offer_sound_mockups.dart';

/// SOUND-VOICE-ACCESSIBILITY, step 0 (plan SOUND-VOICE-PLAN-2026-12-30,
/// section 4b and 5): the MOCKUP of the four screens, made only from the
/// app's own page parts and MoveraTokens, so the pictures are what the
/// build will look like. Nothing here does anything: no saving, no sound,
/// no voice. It lives under test/ on purpose: the app does not show it
/// (owner rule H2.1, mockup first). After the owner's OK the real screens
/// (sound_voice.dart, accessibility.dart, a voice list page) are built
/// from this.

/// The 10 trip voices (owner Q3, 2026-12-30), in this order; `clear` is the
/// start voice.
const soundVoiceIds = [
  'clear',
  'calm',
  'warm',
  'fast',
  'soft',
  'deep',
  'bright',
  'slow',
  'low',
  'strong',
];

String soundVoiceName(String id) => switch (id) {
  'clear' => tr.voiceClear,
  'calm' => tr.voiceCalm,
  'warm' => tr.voiceWarm,
  'fast' => tr.voiceFast,
  'soft' => tr.voiceSoft,
  'deep' => tr.voiceDeep,
  'bright' => tr.voiceBright,
  'slow' => tr.voiceSlow,
  'low' => tr.voiceLow,
  'strong' => tr.voiceStrong,
  _ => id,
};

/// Screen 1: Sound & voice with every row (start values of the plan, 4a).
class SoundVoiceMockup extends StatelessWidget {
  const SoundVoiceMockup({super.key, this.voiceId = 'clear'});

  final String voiceId;

  @override
  Widget build(BuildContext context) {
    void nothing(bool _) {}
    return MoveraPage(
      title: tr.soundVoice,
      children: [
        MoveraSection(tr.volume),
        MoveraBand(
          children: [
            MergeSemantics(
              child: MoveraRow(
                icon: MoveraIcon.volumeLoud,
                title: tr.generalVolume,
                subtitleWidget: const _VolumeWithMark(value: .7),
              ),
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.bell,
              title: tr.alwaysPlayTripRequests,
              subtitle: tr.soundAlwaysPlaySubtitle,
              value: true,
              onChanged: nothing,
            ),
          ],
        ),
        MoveraButtons([MoveraButton.white(label: tr.testAlerts, onTap: () {})]),
        MoveraSection(tr.voice),
        MoveraBand(
          children: [
            MoveraRow(
              icon: MoveraIcon.userSpeak,
              title: tr.soundVoiceRowTitle,
              value: soundVoiceName(voiceId),
              onTap: () {},
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.routing2,
              title: tr.voiceNavigation,
              subtitle: tr.spokenTurnsWhileYouDrive,
              value: false,
              onChanged: nothing,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.volumeLoud,
              title: tr.soundNavigationLower,
              subtitle: tr.soundNavigationLowerSubtitle,
              value: false,
              onChanged: nothing,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.chatRoundDots,
              title: tr.readRiderMessages,
              subtitle: tr.readsNewChatMessagesAloud,
              value: false,
              onChanged: nothing,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.taxi,
              title: tr.soundTripEvents,
              subtitle: tr.soundTripEventsSubtitle,
              value: true,
              onChanged: nothing,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.smartphone,
              title: tr.soundDeviceIssues,
              subtitle: tr.soundDeviceIssuesSubtitle,
              value: true,
              onChanged: nothing,
            ),
          ],
        ),
        MoveraButtons([MoveraButton.white(label: tr.testVoice, onTap: () {})]),
      ],
    );
  }
}

/// The volume slider with a small "Recommended" mark under 70 %.
class _VolumeWithMark extends StatelessWidget {
  const _VolumeWithMark({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoveraSlider(
          value: value,
          semanticFormatterCallback: (v) => '${(v * 100).round()}%',
          onChanged: (_) {},
        ),
        LayoutBuilder(
          builder: (context, box) {
            const markWidth = 140.0;
            final x = (box.maxWidth * .7 - markWidth / 2).clamp(
              0.0,
              box.maxWidth - markWidth,
            );
            return Padding(
              padding: EdgeInsets.only(left: x, bottom: 4),
              child: SizedBox(
                width: markWidth,
                child: Column(
                  children: [
                    Container(width: 1.6, height: 6, color: k.textSecond),
                    const SizedBox(height: 2),
                    Text(
                      tr.soundRecommended,
                      textAlign: TextAlign.center,
                      style: MoveraPageText.second.copyWith(
                        fontSize: 12.5,
                        color: k.textSecond,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Screen 2: the 10 voices; the chosen one has the tick, each has a play
/// button. MoveraIcon has no "play" drawing yet: the speaker icon stands
/// in its place (told to the Fable; none drawn here).
class VoiceListMockup extends StatelessWidget {
  const VoiceListMockup({super.key, this.selected = 'clear'});

  final String selected;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.soundChooseVoice,
      children: [
        MoveraBand(
          children: [
            for (final id in soundVoiceIds)
              MoveraRow(
                key: ValueKey('voice-$id'),
                title: soundVoiceName(id),
                leading: _PlayButton(voice: soundVoiceName(id)),
                selected: id == selected,
                onTap: () {},
                chevron: false,
                trailing: SizedBox(
                  width: 20.9,
                  child: id == selected ? MoveraStrokeIcon.check() : null,
                ),
              ),
          ],
        ),
        MoveraNotice(tr.soundVoicesNote, center: true),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.voice});

  final String voice;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Semantics(
      button: true,
      label: tr.soundPlayVoice(voice),
      child: InkResponse(
        onTap: () {},
        radius: 24,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: k.brand, shape: BoxShape.circle),
          child: MoveraPageIcon(
            MoveraIcon.volumeLoud,
            size: 20,
            color: k.onBrand,
          ),
        ),
      ),
    );
  }
}

/// Screen 3: Accessibility. Hearing stays hidden (owner Q1: 2027).
class AccessibilityMockup extends StatelessWidget {
  const AccessibilityMockup({super.key});

  @override
  Widget build(BuildContext context) {
    void nothing(bool _) {}
    return MoveraPage(
      title: tr.accessibility,
      children: [
        MoveraBand(
          children: [
            MoveraSwitchRow(
              icon: MoveraIcon.bolt,
              title: tr.flashForRequests,
              subtitle: tr.soundFlashSubtitle,
              // Start off (owner Q8): the driver turns it on.
              value: false,
              onChanged: nothing,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.smartphoneVibration,
              title: tr.vibrationForRequests,
              subtitle: tr.phoneVibratesWhenRequestArrives,
              value: true,
              onChanged: nothing,
            ),
          ],
        ),
        MoveraNotice(tr.accessibilitySavedOnPhone, center: true),
      ],
    );
  }
}

/// Screen 4: the flash moment. A new request that rings, the offer sheet,
/// and the soft white blink over the whole screen at its brightest (owner's
/// final choice 2026-12-30 ~16:00 UTC, flash-approved.gif: white about
/// 35 %, 3 blinks of 180 ms on / 180 ms off, plus the torch). Colour = the
/// [MoveraTokens.flashBlink] token, the same in both modes.
class FlashMomentMockup extends StatelessWidget {
  const FlashMomentMockup({super.key, required this.offer});

  final RadarOfferView offer;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Scaffold(
          backgroundColor: Colors.black54,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ExclusiveRequestSheet(
              offer: offer,
              clock: OfferClock.still(12, share: .6),
              onAccept: () {},
              onSkip: () {},
            ),
          ),
        ),
        IgnorePointer(
          child: ColoredBox(
            key: const ValueKey('flash-overlay'),
            color: k.flashBlink,
          ),
        ),
      ],
    );
  }
}

/// Screen 5: the low battery banner (owner FINAL ~16:35 UTC, his picture
/// battery-banner-owner-ai.png). An ORANGE band, full width from the
/// phone's top edge, the status bar inside it; no card, no side margin.
/// Above every page, which starts BELOW it (the pages move down). First at
/// 25 %, again at 15 %; the X closes it until the next level. The same on
/// iPhone and Android. Ground [MoveraTokens.batteryBanner]; words and icon
/// white with [whiteWords] ([MoveraTokens.batteryBannerInk]: owner 30 Dec
/// chose white), else the black of the picture he did not choose (kept as
/// the record of what was shown). The app's banner: LowBatteryBanner.
/// Icon: [MoveraIcon.batteryLow] (Solar battery-low, the app's icon set).
class LowBatteryStrip extends StatelessWidget {
  const LowBatteryStrip({
    super.key,
    required this.percent,
    this.onClose,
    this.whiteWords = false,
    this.critical = false,
  });

  final int percent;
  final VoidCallback? onClose;
  final bool whiteWords;

  /// The red last warning (owner 30 Dec: 5 % and below), white words.
  final bool critical;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final ink = whiteWords || critical ? k.batteryBannerInk : Colors.black;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        key: const ValueKey('battery-strip'),
        color: critical ? k.batteryBannerCritical : k.batteryBanner,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top + 8, 4, 8),
          child: Row(
            children: [
              MoveraPageIcon.thin(MoveraIcon.batteryLow, size: 28, color: ink),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr.soundBatteryBanner(percent),
                  maxLines: 2,
                  style: MoveraPageText.row.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              // Above the app's pages, so no tooltip (it needs their
              // overlay): the X says "Close" to a screen reader.
              Semantics(
                button: true,
                label: tr.close,
                child: InkResponse(
                  onTap: onClose ?? () {},
                  radius: 24,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: MoveraStrokeIcon(
                        MoveraStroke.close,
                        size: 20,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen 6: Sound & voice as built today (one man voice, Trip voice a
/// switch), with the new "Offer sound" row in the Volume band, under
/// General volume, showing the chosen sound.
class OfferSoundPageMockup extends StatelessWidget {
  const OfferSoundPageMockup({super.key, this.chosen = 'movera'});

  final String chosen;

  @override
  Widget build(BuildContext context) {
    void nothing(bool _) {}
    return MoveraPage(
      title: tr.soundVoice,
      children: [
        MoveraSection(tr.volume),
        MoveraBand(
          children: [
            MoveraRow(
              icon: MoveraIcon.volumeLoud,
              title: tr.generalVolume,
              subtitleWidget: const _VolumeWithMark(value: .7),
            ),
            MoveraRow(
              key: const ValueKey('offer-sound-row'),
              icon: MoveraIcon.musicNote,
              title: offerSoundTitle(),
              value: offerSoundName(chosen),
              onTap: () {},
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.bell,
              title: tr.alwaysPlayTripRequests,
              subtitle: tr.soundAlwaysPlaySubtitle,
              value: true,
              onChanged: nothing,
            ),
          ],
        ),
        MoveraButtons([MoveraButton.white(label: tr.testAlerts, onTap: () {})]),
        MoveraSection(tr.voice),
        MoveraBand(
          children: [
            MoveraSwitchRow(
              icon: MoveraIcon.userSpeak,
              title: tr.soundVoiceRowTitle,
              value: true,
              onChanged: nothing,
            ),
            MoveraSwitchRow(
              icon: MoveraIcon.routing2,
              title: tr.voiceNavigation,
              subtitle: tr.spokenTurnsWhileYouDrive,
              value: false,
              onChanged: nothing,
            ),
          ],
        ),
      ],
    );
  }
}
