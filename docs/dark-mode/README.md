# Dark mode, driver app: proof pictures

Plan: Rules `plan/reports/DARK-MODE-DRIVER-PLAN-2026-12-30.md` (branch `claude/dark-mode-driver-plan`). Work branch: `claude/driver-dark-mode`, on the TestFlight line `claude/ny-driver-tf`.

## S1 (tokens, the mode, the hidden switch)

| Picture | What it shows |
|---|---|
| `s1-tokens-light.png` | Every token in light. These are today's exact colours. |
| `s1-tokens-dark.png` | Every token in dark. **All dark values are a PROPOSAL** (Fable 2026-12-30) for the owner: keep it or change it? |
| `s1-settings-row-flag-off.png` | App settings with the build flag OFF (every release): the Dark mode row as before. |
| `s1-settings-row-flag-on.png` | The flag ON (`--dart-define=MOVERA_DARK_MODE=true`): the row shows the chosen mode, Auto by default. |
| `s1-settings-picker-flag-on.png` | The flag ON: the picker with Auto / Light / Dark. The English words are the owner's; fr (Auto / Clair / Sombre) and sv (Auto / Ljust / Mörkt) are a PROPOSAL. |

No screen reads the tokens yet. Home, the offer card, earnings and the rest move to them in groups G1 to G7, each with its own light and dark pictures. Until then a dark picture of those screens would look the same as light.

The safety reds are fixed and look the same in both modes: Call 112 D93A30, SOS CB424B, Ride Check E5372A.

## G1 (Home, online strip, top edge, side menu)

| Picture | What it shows |
|---|---|
| `g1-home-dark.png` | **Home in dark** (offline, sheet down). The map is still the day placeholder: the night map is G3. |
| `g1-home-light.png` | The same in light: today, unchanged. |
| `g1-home-sheet-dark.png` / `-light.png` | The Home sheet open ("Today"). |
| `g1-menu-dark.png` / `-light.png` | The side menu. |

The pictures come from `test/dark_mode/g1_home_dark_test.dart`. Run it with `DARK_SHOTS=<folder>` to make them again; CI does not make them.

Every dark value is a **PROPOSAL** (the Fable's rule). Light is today's colour exactly.

**The same in both modes on purpose.** These are open questions for the owner or for G3:

- The top island ("LAST TRIP", messages) and Home's four round white buttons (menu, search, shield, position) keep their white face over the map. They are one family (`HomeIslandLook`) and sit on the map. Should they turn dark together with the night map (G3)?
- The Go button, the quick-pages glass with its pastel colours, and the online strip (black with white words, as today).
- The menu's support card stays light (#F8F8FB): its robot picture sits on a light disc.
- The waybill keeps its dark status bar, because it is a white picture.
- The safety reds: Call 112 D93A30 with white words, SOS CB424B, Ride Check E5372A. Tests check them.

**Light texts that read below 4.5:1 today.** They are kept, as the rule says, and named in the test:

- Menu "dev" tag: #A9AEB8 on white.
- Sheet values "Paused" and "None yet": #7A818C on white.
- Page grey: #777C86 on white.
- Reason card's warning orange: #E08A00 on white, 2.7:1.
- Island label: #8F9197 on white.
