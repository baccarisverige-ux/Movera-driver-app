import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/sound/offer_sounds.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/widgets/movera_page.dart';

/// Sound & voice › Offer sound (owner GO ~19:30 UTC 30 Dec, mockup
/// 7-offer-sounds-fr.png): the 11 new-offer sounds. A tap on a row picks
/// it (the tick); the round button plays it once. [onChoose] saves the
/// pick (Sound & voice's own save); the page shows it at once.
class OfferSoundList extends StatefulWidget {
  const OfferSoundList({
    super.key,
    required this.chosen,
    required this.onChoose,
  });

  final String chosen;
  final ValueChanged<String> onChoose;

  @override
  State<OfferSoundList> createState() => _OfferSoundListState();
}

class _OfferSoundListState extends State<OfferSoundList> {
  late String _chosen = widget.chosen;

  void _pick(String id) {
    if (id == _chosen) return;
    setState(() => _chosen = id);
    widget.onChoose(id);
  }

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.soundOfferSound,
      children: [
        MoveraBand(
          children: [
            for (final id in OfferSounds.ids)
              MoveraRow(
                key: ValueKey('offer-sound-$id'),
                title: OfferSounds.name(id),
                leading: _PlayButton(id: id),
                selected: id == _chosen,
                onTap: () => _pick(id),
                chevron: false,
                trailing: SizedBox(
                  width: 20.9,
                  child: id == _chosen ? MoveraStrokeIcon.check() : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The round play button (the speaker icon: MoveraIcon has no play
/// drawing), in the brand colour as on the mockup.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Semantics(
      button: true,
      label: tr.soundPlayOfferSound(OfferSounds.name(id)),
      excludeSemantics: true,
      child: InkResponse(
        key: ValueKey('offer-sound-play-$id'),
        onTap: () => unawaited(RadarOfferSound.playSample(id)),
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
