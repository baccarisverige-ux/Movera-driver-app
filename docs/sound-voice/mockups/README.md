# Sound & voice: step 0 mockups (30 Dec 2026)

Plan: Rules repo, branch claude/sound-voice-plan, plan/reports/SOUND-VOICE-PLAN-2026-12-30.md (4a, 4b, 5).
Made from the app's own page parts and MoveraTokens (test/sound_voice/sound_voice_mockups.dart),
by the widget test test/sound_voice/sound_voice_mockups_test.dart:

    SOUND_SHOTS=docs/sound-voice/mockups flutter test test/sound_voice

Each picture: light | dark side by side, phone width. `-fr` for the owner; `-sv`, `-en` for the word check.

1. `1-sound-voice-*`: Sound & voice, every row with its start value (volume 70 % with the Recommended mark,
   voice navigation off, 30 % lower off, trip events and device issues on). Taller than a phone to show all rows.
2. `2-voices-*`: the 10 voices, Clear chosen, a play button on each row.
3. `3-accessibility-*`: flash and vibration. Hearing stays hidden (owner: 2027).
4. `4-flash-*`: a new request with the flash at its brightest: the owner's approved soft white
   (about 35 % in light, 22 % in dark; 3 blinks of 180 ms; Rules flash-approved.gif).

Nothing here is in the app yet: no logic is built until the owner says OK.
MoveraIcon has no "play" icon: the speaker icon stands in its place in the voice list.
