# Sound & voice: step 0 mockups (30 Dec 2026)

Plan: Rules repo, branch claude/sound-voice-plan, plan/reports/SOUND-VOICE-PLAN-2026-12-30.md (4a, 4b, 5).
Made from the app's own page parts and MoveraTokens (test/sound_voice/sound_voice_mockups.dart),
by the widget test test/sound_voice/sound_voice_mockups_test.dart:

    SOUND_SHOTS=docs/sound-voice/mockups flutter test test/sound_voice

(mockup 5: test/sound_voice/battery_strip_mockup_test.dart, same command).

Each picture: light | dark side by side, phone width. `-fr` for the owner; `-sv`, `-en` for the word check.

1. `1-sound-voice-*`: Sound & voice, every row with its start value (volume 70 % with the Recommended mark,
   voice navigation off, 30 % lower off, trip events and device issues on). Taller than a phone to show all rows.
2. `rejected/2-voices-*`: the 10 voices, Clear chosen, a play button on each row. REJECTED: owner
   ~19:05 UTC 30 Dec (Rules decisions line 47) "Yes, one man voice, on/off only"; kept here (Rule 21).
3. `3-accessibility-*`: flash (start off) and vibration (start on). Hearing stays hidden (owner: 2027).
4. `4-flash-*`: a new request with the blink at its brightest: the owner's approved soft white,
   token `MoveraTokens.flashBlink` (white at 35 %, the same in light and dark; 3 blinks of
   180 ms on / 180 ms off, plus the torch; Rules flash-approved.gif).
5. `5-battery-black-*`, `5-battery-white-*`: the ORANGE low battery banner (owner's final picture,
   Rules battery-banner-owner-ai.png): full width from the phone's top edge, the status bar inside it,
   the page starting BELOW it; drawn above the real Home (MoveraApp; the map is the dark mode G3
   painted stand-in, no Google tiles in a test). Token `MoveraTokens.batteryBanner` (light #FE6E00 =
   the owner's orange, dark #E06200 a little softer: PROPOSAL). Icon `MoveraIcon.batteryLow` (Solar
   battery-low, same set and version as the other icons). Words: black (`batteryBannerInk`, 7.4:1
   light, 5.9:1 dark) or white as in his picture (2.8:1 light, 3.6:1 dark, under 4.5:1): the owner
   picks. First at 25 %, again at 15 % (same words with 15); X closes it until the next level. The
   row of dark/white boxes under the banner is Home's own top line in a font the tests do not load
   (it is in the dark mode G3 pictures too). Made by test/sound_voice/battery_strip_mockup_test.dart.

Nothing here is in the app yet: no logic is built until the owner says OK.
Voice rows keep the speaker icon (owner: keep, no play icon).

rejected/: earlier mockup 5 versions, kept (Rule 21): Home's warning card, then the amber strip over the page.

## Offer sound picker (owner GO ~19:30 UTC 30 Dec: "Correct, build it")

- `6-offer-sound-row-fr.png`, `7-offer-sounds-fr.png`: the approved mockups; built in
  `lib/presentation/driver/settings/sound & voice/offer_sound_list.dart`.
- The 11 sounds come from Rules f448663b, `plan/reports/sound-voice-2026-12-30/offer-sounds-final/`.
- Movera was made louder (+22.3 dB, same sound). The quieter files it replaced are kept in
  `../rejected/offer-sound-before-louder/` (Rule 21): `radar_offer.mp3` (also Android's
  `res/raw/movera_offer.mp3`, the same bytes) and the iOS `movera_offer.caf`.
