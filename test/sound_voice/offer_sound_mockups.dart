import 'package:flutter/material.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/widgets/movera_page.dart';

/// SOUND-VOICE, offer sound picker, MOCKUP (owner ~19:20 UTC 30 Dec, the
/// Fable's order): the driver picks his new-offer sound out of 11; it
/// plays on a locked phone too. Made only from the app's own page parts
/// (MoveraPage, MoveraBand, MoveraRow with the tick, MoveraSwitchRow) and
/// MoveraTokens, like the step-0 mockups; no new design. The 11 ids are
/// the names the owner heard (Rules f448663b offer-sounds-final/).
const List<String> offerSoundIds = <String>[
  'movera',
  'sonar',
  'echo',
  'hop',
  'twin',
  'ladder',
  'blip',
  'signal',
  'glide',
  'knock',
  'wave',
];

/// The names, as the owner heard them (the same in every language; the
/// owner may give fr / sv names).
String offerSoundName(String id) => switch (id) {
  'movera' => 'Movera',
  _ => id[0].toUpperCase() + id.substring(1),
};

/// "Offer sound" in the app language (PROPOSAL; owner gave all three).
String offerSoundTitle() => switch (DriverAppTexts.language) {
  'fr' => 'Son des offres',
  'sv' => 'Ljud för erbjudanden',
  _ => 'Offer sound',
};

/// "Play {name}" for a screen reader (PROPOSAL).
String playOfferSound(String name) => switch (DriverAppTexts.language) {
  'fr' => 'Écouter $name',
  'sv' => 'Spela $name',
  _ => 'Play $name',
};

/// Screen 7: the 11 offer sounds. The chosen one has the tick (the app's
/// list rows); each has a play button (the speaker icon, as the owner
/// chose for the voice samples: no play icon).
class OfferSoundListMockup extends StatelessWidget {
  const OfferSoundListMockup({super.key, this.chosen = 'movera'});

  final String chosen;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: offerSoundTitle(),
      children: [
        MoveraBand(
          children: [
            for (final id in offerSoundIds)
              MoveraRow(
                key: ValueKey('offer-sound-$id'),
                title: offerSoundName(id),
                leading: _PlayButton(name: offerSoundName(id)),
                selected: id == chosen,
                onTap: () {},
                chevron: false,
                trailing: SizedBox(
                  width: 20.9,
                  child: id == chosen ? MoveraStrokeIcon.check() : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Semantics(
      button: true,
      label: playOfferSound(name),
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
