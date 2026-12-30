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

## G2 (offer cards, the live ride's sheets, waiting, cancel)

| Picture | What it shows |
|---|---|
| `g2-offer-radar-dark.png` / `-light.png` | **The Radar offer card**, a real offer: driver's price 114,30 kr, the trip, Match. |
| `g2-offer-exclusive-dark.png` / `-light.png` | The Exclusive offer with its countdown ("12 s") and Accept. |
| `g2-waiting-400-dark.png` / `-light.png` | The waiting sheet past the free minutes (no-show can be applied). |
| `g2-cancel-reasons-dark.png` / `-light.png` | "Why do you cancel?" with a "Doesn't count" reason. |
| `g2-cancel-confirm-dark.png` / `-light.png` | "Cancel this ride?" for a no-show (fee and the driver's part). |
| `g2-cash-dark.png` / `-light.png` | Collect cash. |
| `g2-rider-cancelled-dark.png` / `-light.png` | Rider cancelled. |
| `g2-ride-start-dark.png` / `-light.png` | The ride start sheet. |

The pictures come from `test/dark_mode/g2_offer_dark_test.dart` (`DARK_SHOTS=<folder>`; CI does not make them). The test reads every text in both modes. Every dark value is a **PROPOSAL**; light is today's colour exactly (checked token by token in `movera_tokens_test.dart`).

**The same in both modes on purpose:**

- White words on the brand blue buttons (Match, Accept, Close, Keep trip, OK, Finish ride): the Fable's named exception. Accept's lighter running part (41B4FF) is 2.28:1.
- **Asked:** white words on the ride sheet's red Cancel button (FF4848, not an SOS red), 3.35:1. It is not in the named exceptions. It is kept as today until it is answered.
- The navigation banner: black (050505) with white words, and the waiting clock on it (`WaitingClock(onDark: true)` keeps today's colours).
- The Ride Check card (glass, red E5372A), the SOS and Call 112 reds: not touched.
- The offer badges, the dark category tag (54575D with white words, 7.25:1), the answer bar's blues and green, the route marks on the map.
- The ride sheet's coloured round buttons (blue, red, slate, teal, green) and their white icons.
- The dark buttons with white words: the live ride's 252E3A buttons, Rider cancelled's "Return to requests" 202A31, the meter notice 303A3F, the trip top reveal (black).
- The island icons and the ride top (decided with the night map in G3).
- Pictures with a light ground stay light: the ride start's picture tile (F4F5F9 to E6E9F0), the cancel reasons' drawn icons (white face on EFF0F5).

**Light texts that read below 4.5:1 today.** They are kept, as the rule says, and named in the test with their ratio:

- Waiting sheet grey #7D898F on white: 3.59:1 (labels, notes, amounts). Waiting "Now" blue #0079E6: 4.31:1.
- Cancel reasons "Doesn't count" green #1F8A4C: 4.38:1. Confirm sheet "You get" green #2FB35C: 2.72:1.
- Rider cancelled grey #6D797F on #F8FAF9: 4.27:1.
- Ride start grey #737984: 4.38:1.

## G3 (the night map, the route, the marks, the top island)

| Picture | What it shows |
|---|---|
| `g3-ride-dark.png` / `-light.png` | **A running ride on the map** (to the pickup): the route, the car and the pickup pin, night style / day style. |
| `g3-home-dark-island-white.png` | Home by night, the top island and the round buttons **white as today** (the default). |
| `g3-home-dark-island-dark.png` | Home by night, the top island and the round buttons **dark** (`HomeIslandLook.darkWithApp = true`). |
| `g3-home-light.png` | Home by day: as today, whatever the setting. |

The pictures come from `test/dark_mode/g3_night_map_test.dart` (`DARK_SHOTS=<folder>`). **The map in the pictures is a stand-in** (`test/dark_mode/painted_map_platform.dart`): a test cannot load Google's tiles, so it paints streets, water, a park and labels **in the colours of the style the app sends**, and the app's own route lines and marker pictures. It shows the colours, not Google's real drawing.

**The night map (PROPOSAL).** `lib/styles/movera_map_style.dart` has a night style for each zoom band, the same rules as by day (the same things hidden and shown, checked by a test), only the colours change: land 1C242C (the app's dark card), roads 303A3F, main roads 54575E, water 1F495C, parks 1E2F22 / 223F28, labels B4B8C0 with a 111518 outline, town names 8AA5B3. By day the style is today's exactly. It is the same map: no new map call, no new map cost. `CustomGoogleMap` sends the night style when the app is dark; the map keeps running (a style change is an option update, not a new map).

**Auto at sunset during a ride** (tested): the style changes on the same map (one map, never rebuilt), the route and every mark stay (nothing taken off), and back again at sunrise.

**The route line by night.** The line runs from the Movera green to the Movera dark 12201C by day. 12201C cannot be seen on the night land, so by night it ends on the lighter Movera green 8ADBA3 (the offer motion's own green). The straight estimate becomes the dark grey 8E939C at 50 %; the offer card's line becomes C9CCD3 on a 111518 edge. Every night route colour is at least 3:1 on the night land (tested). Only the colour on the map changes; the screens keep their day colours.

**Marks that stay as they are (pictures with their own white ground or white edge):**

- the car (blue arrow with a white edge, `driver_car_marker`);
- pickup / stop / drop-off pins (white drop, `route_mark_pins`);
- the destination mark (`movera_destination_marker`), the rider's pin (`rider_pin_marker`), the event mark (`movera_event_marker`).

They read on the night map as they are (see `g3-ride-dark.png`).

**Not changed:** the navigation banner (black with white words), the trip's black island, the SOS / Call 112 / Ride Check reds, the "Location updating…" chip (white).

**The top island and Home's round buttons: the owner decides.** One line in code, `HomeIslandLook.darkWithApp` in `lib/presentation/driver/home/components/home_island.dart`:

- `false` (today's look, the default): white island and white round buttons on the night map. "LAST TRIP" keeps its light grey 8F9197 on white, 3.15:1 (as in G1).
- `true`: by night the island and the buttons are dark (1C242C, edge 303A3F), words F1F2F7 / B4B8C0, menu and search icons C9CCD3, blue 79A2ED, green 1EB958, fee green 26B950. "LAST TRIP" becomes 8E939C on 1C242C (5.0:1).
- By day it is white either way.

**With a cloud Map ID the map stays light in dark mode until the owner decides.** When a build has a Google cloud Map ID (`--dart-define=MOVERA_GOOGLE_MAP_ID` in the app; the TestFlight workflow passes `vars.DRIVER_MAP_ID`; on the web the `movera-google-map-id` tag), Google draws the map with the style saved in the Google Cloud console, and the app's style is not used. The map package in the app (google_maps_flutter 2.13) cannot switch a cloud map to dark while it runs. So with a Map ID nothing is drawn for a night map: the map, the route lines, the marks and the loading ground stay exactly as by day, in both modes (tested: dark app + Map ID → no app style, the day line colours, the day loading ground). The dark app around the map (sheets, island setting) still follows the mode. The two ways, for the owner to choose:

- (a) builds without a Map ID use the in-app night style above;
- (b) a second, dark cloud style / Map ID, made by the owner in the Google Cloud console (not built here; it is the owner's decision and his console).

On the web the lines and marks are drawn by the map package as on the phone; `web/driver_map_camera.js` drops the app's style when a Map ID is set and draws no line itself; it draws the car's layers (fixed colours, the same in both modes and with or without a Map ID). The app reads the same tag (`driver_map_web_bridge.dart`, `cloudMapId`) so the web follows the same rule.

The island setting does not lean on the map being dark: with `darkWithApp = true` the dark island is its own surface and its words read on it on a light map too.

**Trip chat (accept ride folder):** nothing to change. Its unread badge E0474C with white is the same in both modes, and `TripChatCard` is not used anywhere.

**Light texts below 4.5:1 today** (kept, named in the test): "LAST TRIP" 8F9197 on white, 3.15:1.
