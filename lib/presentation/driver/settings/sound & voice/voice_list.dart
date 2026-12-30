import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/widgets/movera_page.dart';

/// The app's word for one of the 10 trip voices (owner Q3).
String tripVoiceName(String id) => switch (id) {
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

/// Sound & voice › Trip voice (owner-approved mockup 2, 30 Dec 2026): the
/// 10 Movera voices; the chosen one has the tick, each plays a short
/// sample with its button (the speaker icon, owner: no play icon).
class VoiceList extends StatefulWidget {
  const VoiceList({super.key, required this.selected, required this.onChoose});

  final String selected;
  final ValueChanged<String> onChoose;

  @override
  State<VoiceList> createState() => _VoiceListState();
}

class _VoiceListState extends State<VoiceList> {
  late String _selected = widget.selected;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.soundChooseVoice,
      children: [
        MoveraBand(
          children: [
            for (final id in tripVoiceIds)
              MoveraRow(
                key: ValueKey('voice-$id'),
                title: tripVoiceName(id),
                leading: _PlayButton(id: id),
                selected: id == _selected,
                onTap: () {
                  setState(() => _selected = id);
                  widget.onChoose(id);
                },
                chevron: false,
                trailing: SizedBox(
                  width: 20.9,
                  child: id == _selected ? MoveraStrokeIcon.check() : null,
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
  const _PlayButton({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Semantics(
      button: true,
      label: tr.soundPlayVoice(tripVoiceName(id)),
      child: InkResponse(
        key: ValueKey('voice-play-$id'),
        onTap: () => TripVoice.speak(
          tr.soundSaySample,
          kind: VoiceKind.test,
          voiceId: id,
        ),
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
