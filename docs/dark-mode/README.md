# Dark mode, driver app: proof pictures

Plan: Rules `plan/reports/DARK-MODE-DRIVER-PLAN-2026-12-30.md` (branch `claude/dark-mode-driver-plan`). Work branch: `claude/driver-dark-mode`, on the TestFlight line `claude/ny-driver-tf`.

## Where dark mode is on (owner 2026-12-31, about 01:40 UTC)

Asked "Dark mode after the release?", the owner answered **"iOS and android"**; told there is no real Android driver build, he answered (about 01:45 UTC) **"Put dark mode in the test APK now"**.
- **ON in every iOS and Android driver build**: `MOVERA_DARK_MODE=true` in
  the release APK and App Bundle and the Test Lab APKs
  (`android-test-apk.yml`), in TestFlight (`ios-testflight.yml`: the
  `dark_mode` input is kept, now default true; untick only for a light-only
  comparison build), and in the CI compile checks that stand for the
  shipped app (`drider-ci.yml` internal preview APK, `drider-ios.yml`
  release compile).
- **OFF on the web**: `deploy-pages.yml` and the CI web builds have no flag,
  the web stays light, byte for byte as before.
- The code's default stays off (tests and local runs as before).
- Today there is no production Android driver build, only the test APK
  workflow (owner 2026-12-31 about 01:45 UTC: "Put dark mode in the test
  APK now"). **A future real Play Store build must set
  `--dart-define=MOVERA_DARK_MODE=true` too**; the workflow-reading test
  below fails for a new phone build until it is listed with the flag.
- `test/dark_mode/release_builds_flag_test.dart` reads the workflows: every
  phone build for people carries the flag, no web build does.

## S1 (tokens, the mode, the hidden switch)

| Picture | What it shows |
|---|---|
| `s1-tokens-light.png` | Every token in light. These are today's exact colours. |
| `s1-tokens-dark.png` | Every token in dark. **All dark values are a PROPOSAL** (Fable 2026-12-30) for the owner: keep it or change it? |
| `s1-settings-row-flag-off.png` | App settings with the build flag OFF (the web; before 2026-12-31 every release): the Dark mode row as before. |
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

**Phones: by day the cloud map, by night the app's own night map (owner, 30 Dec, TestFlight 123).** When a build has a Google cloud Map ID (`--dart-define=MOVERA_GOOGLE_MAP_ID`; the TestFlight workflow passes `vars.DRIVER_MAP_ID`), the light app shows the usual cloud map (the Map ID, no app style). The dark app shows the map exactly as build 123: no Map ID, the in-app night style, night lines and marks, the night loading ground.

A Map ID is fixed when a map is created (iOS `GoogleMapController.m` reads it once at creation; Android `GoogleMapOptions` likewise), so the map is rebuilt once at sunset or sunrise (Auto) or when the driver picks Light / Dark. Only then: zooming, panning and every other rebuild keep the same map (the map's key is its Map ID). Without a Map ID in the build, nothing is rebuilt (the night style is put on the same map, as before).

On a rebuild the new map opens on the last camera, gets the same marks and lines, and every screen that kept the old map's controller drops it before the new one arrives (`CustomGoogleMap.onMapGone`; the camera's `DriverCameraController.detach()`), so nothing is sent to a map taken down. The holders: Home (`home_map_sheet.dart`: `_mapController`, the camera port, both map places), the running ride (`accept_ride.dart` via `accept_ride_widgets.dart`: the camera port), the reservation route map (`reservation_route_map.dart`), trip details (`trip_details_map.dart`, `history_detail_legacy.dart`). Destination confirm (`destination_confirm.dart`) keeps no controller (it moves the camera once, on creation). Tested: `test/dark_mode/map_mode_test.dart` (day + Map ID, night + Map ID, day -> night -> day, no Map ID, zoom day and night) and `g3_night_map_test.dart` (a running ride, day -> night -> day).

**Web: unchanged.** The page's Map ID (the `movera-google-map-id` tag) cannot change while the page runs; with one, the web map stays as by day in both modes, as before.

On the web the lines and marks are drawn by the map package as on the phone; `web/driver_map_camera.js` drops the app's style when a Map ID is set and draws no line itself; it draws the car's layers (fixed colours, the same in both modes and with or without a Map ID). The app reads the same tag (`driver_map_web_bridge.dart`, `cloudMapId`) so the web follows the same rule.

The island setting does not lean on the map being dark: with `darkWithApp = true` the dark island is its own surface and its words read on it on a light map too.

**Trip chat (accept ride folder):** nothing to change. Its unread badge E0474C with white is the same in both modes, and `TripChatCard` is not used anywhere.

**Light texts below 4.5:1 today** (kept, named in the test): "LAST TRIP" 8F9197 on white, 3.15:1.

## G4 (earnings, payouts, wallet, bank)

Each picture has a `-light.png` and a `-dark.png`. They come from `test/dark_mode/g4_money_screens_test.dart`. Run it with `DARK_SHOTS=<folder>` to make them again; CI does not make them.

| Picture | Screen |
|---|---|
| `g4-wallet` | Wallet: the earnings card, what he owes Movera, cash, the two latest weeks, the payout account |
| `g4-payouts` | Recent payouts |
| `g4-payout-week-paid`, `g4-payout-week-waiting` | One payout week, paid with Other, and waiting |
| `g4-year-statement` | Year statement for the tax office |
| `g4-bank-stripe-none`, `g4-bank-stripe-active` | My bank in a Stripe zone: no bank yet, and bank added |
| `g4-bank-typed-none`, `-in_review`, `-refused`, `-approved` | My bank where he types his bank: the four pill states |
| `g4-bank-bank-hold`, `g4-bank-paused` | My bank with payouts paused: after a bank change, and paused by Movera (the amber box) |
| `g4-bank-form` | The bank details form |
| `g4-add-bank` | Add bank account (the older Sweden / International form) |
| `g4-earning-stats` | Earnings preview (Analytics). It shows sample rides only; that sample data is not part of G4 |

The money screens' own colours are in `lib/widgets/movera_money_colours.dart` (`MoneyColours`). Light is today's colour exactly. Every dark value is a **PROPOSAL** (the Fable's rules): for the owner, keep it or change it?

**The same in both modes on purpose:**

- The bank status pills: grey #6B7079 and red #C2352A ("Rejected"), with white words.
- The blue page buttons (white on #058CFF, 3.39:1, as today).
- The tick of Add bank account (#1FA463).
- Earning stats' round pickup and drop-off marks and its map are pictures (PNG), drawn the same in both modes. Their dark blue reads weakly on the dark page.

**Light texts that read below 4.5:1 today.** They are kept, as the rule says, and named in the test:

- Page grey #777C86 on white, 4.19:1 (dates, "30 trips", "To be paid", "Paid out", "No payout account connected").
- "Paid" #2F8F55 on white, 4.05:1; "Waiting" #B0700B on white, 4.06:1.
- White on the blue button, 3.39:1 ("See more payouts", "Share", "Add bank", "Save details").
- Add bank account: labels #8A9390 on white, 3.15:1; "International" #8A9390 on #F2F3F3, 2.84:1; empty-field hints #B4BBB8, 1.96:1.
- Earning stats: second line #909090, 3.19:1; "Pickup from" and "Drop off location" #A3A3A3, 2.52:1.
- Year statement's chevron glyph #B4B8C0, 1.99:1 (a decoration).

Left for the last sweep: `WalletOldNextPayoutCard` (no screen uses it; its six colours stay).

## G5 (support, trip chat, in-app call)

Each picture has a `-light.png` and a `-dark.png`. They come from `test/dark_mode/g5_support_screens_test.dart`. Run it with `DARK_SHOTS=<folder>` to make them again; CI does not make them.

| Picture | Screen |
|---|---|
| `g5-support` | Support: the menu card, one open ticket, the topics |
| `g5-support-chat` | A support conversation |
| `g5-support-safety` | The safety topic |
| `g5-support-trip-picker`, `g5-support-days` | Choosing the trip: the list, and the days shown |
| `g5-trip-picker-calendar` | The trip picker's calendar, several days chosen |
| `g5-support-write`, `g5-support-sent`, `g5-support-solved` | Writing to Movera, sent, and solved with the rating |
| `g5-support-local` | Support on the phone only (demo) |
| `g5-chat`, `g5-chat-notice` | The trip chat with the rider, and its notice line |
| `g5-call-calling`, `g5-call-incoming`, `g5-call-muted`, `g5-call-failed` | The in-app call: calling, the rider calls, in call (muted), failed |

The colours of these screens are in `lib/widgets/movera_support_colours.dart` (`SupportColours`). Light is today's colour exactly. Every dark value is a **PROPOSAL** (the Fable's rules): for the owner, keep it or change it?

**The same in both modes on purpose:**

- The call's End / Decline red #E8493F and Answer green #2E7D32, with white marks.
- The call person picture keeps its own white ground (the picture has dark lines).
- The light menu support card at the top of Support (as G1 left it) and the drawn support robot.
- The blue buttons and own trip chat bubbles (white on #058CFF, 3.39:1, as today).
- The dark call notice #252E3A and the quick replies on dark #2E3942, with white words.
- Support on the phone (demo): the dark top card #202A30 and the green #2FBE7B mark.
- Photos people send are pictures and stay as they are.

**Light texts that read below 4.5:1 today.** They are kept, as the rule says, and named in the test:

- Page grey #777C86 on white, 4.19:1 (chat times, "Automatic", the weekday letters); "Send message…" #777C86 on #F1F2F7, 3.75:1.
- Support field hints #8A93A0 on #F1F4F8, 2.82:1; "Movera Support" #737984, 4.38:1; "Closed" #6E7683 on #F4F5F8, 4.20:1; the initial #0573E0 on #E6F3FF, 4.11:1.
- Buttons that cannot be used: the rating "Send" 2.14:1, days to come in the calendar 1.87:1, a failed call's Mute / End / Speaker 2.60:1 (marks 2.20:1).
- White on the blue button or bubble, 3.39:1; the demo's white mark on green #2FBE7B, 2.39:1 (asked).

## G6 (sign-in, sign-up, documents, details, cars, vehicles, PIN)

Each picture has a `-light.png` and a `-dark.png`. They come from `test/dark_mode/g6_signin_screens_test.dart` and `test/dark_mode/g6_onboarding_screens_test.dart`. Run them with `DARK_SHOTS=<folder>` to make them again; CI does not make them.

| Picture | Screen |
|---|---|
| `g6-sign-in`, `g6-sign-in-ready` | Sign-in: the phone step; terms ticked and a number typed |
| `g6-sign-in-face-id`, `g6-sign-in-signing` | Welcome back with Face ID (with an error line); signing in after the scan |
| `g6-code` | The SMS code step |
| `g6-face-id-choice` | Face ID: the choice after the first sign-in |
| `g6-gate` | Signed in, the account does not load |
| `g6-need-help`, `g6-country-sheet`, `g6-language-sheet` | The Need help? sheet, the country list, the language sheet |
| `g6-signup-checklist`, `g6-signup-profile`, `g6-signup-details` | Sign-up: the checklist, your profile, your details |
| `g6-signup-documents`, `g6-signup-add-sheet` | Sign-up: your documents, and the add sheet |
| `g6-details`, `g6-country` | The details step (account type cards, boxes) and the country |
| `g6-documents`, `g6-document-guide` | Documents when signed in, and a document's guide |
| `g6-documents-demo`, `g6-virtual-session`, `g6-info-session` | Documents in the demo, the virtual session sheet, the info session |
| `g6-add-car`, `g6-vehicles`, `g6-vehicles-demo`, `g6-add-vehicle`, `g6-vehicle-documents` | Add a car, Vehicles (signed in and demo), add vehicle and its documents (demo) |
| `g6-contact-change`, `g6-pin` | Change e-mail, PIN verification |

Sign-in is seen **before** a driver is signed in. Auto with no position follows the phone's own setting, so a phone set to dark shows sign-in dark. The test checks this.

The colours of these screens are in `lib/widgets/movera_auth_colours.dart` (`AuthPalette`), read with `AuthPalette.of(context)`, `AuthText.of(context)` and `AccountStyle.of(context)`. The static `AuthColors`, `AuthText` and `AccountStyle` stay exactly as today for the screens not yet moved. Light is today's colour exactly. Every dark value is a **PROPOSAL** (the Fable's rules): for the owner, keep it or change it?

**Proposals to look at first:**

- The Movera wordmark: only its black follows the mode (white in dark). Its green "vera", pin and balloon stay the brand green.
- Black buttons and black chosen chips are turned round in dark: #F1F2F7 ground, #111518 words (Continue, Sign in with Face ID, Add car, the fuel chips).
- Green words in dark #39AF68; the done step bar #2F6B4E; amber words #D7890D on #363227; a grey tile #303A3F (the code boxes, photo boxes, fields).
- The account-type card in dark: chosen #203734 with a #39AF68 tile and a dark mark.

**The same in both modes on purpose:**

- The drawn sign-in scene (the city, the car, the sun) keeps its light ground: a picture with a baked white ground.
- The document capture view stays dark in both modes (it already was), with its white words and white button.
- Photos of documents, licence and ID pictures, the camera view and scanned pages are pictures and stay as they are.
- The guide's drawn examples (`guide_example_drawing.dart`) and the virtual session camera picture keep their white ground.
- The remove-vehicle red button #C4473A with white words (5.0:1).
- The blue buttons: white on #058CFF, 3.39:1, as today.
- The "discard changes" dialogs of the details and country steps follow `MoveraDialogTheme`, which is light today (dialogs are G7).

**Light texts that read below 4.5:1 today.** They are kept, as the rule says, and named in the tests:

- Page grey #777C86 on white, 4.19:1 (field labels, hints, "Resend code in…", "2 / 3"); the old grey #7D898F, 3.59:1; "DRIVER" #65716B on #EEF1E8, 4.45:1.
- Hints #9AA79F on white, 2.50:1 (the phone field), on #F1F4F2, 2.26:1 (country search); "YYYY-MM-DD" #9AA49D on #F5F7F4, 2.39:1.
- "Added" and "Approved" #2F8F55, 4.05:1; "In review" #B0700B, 4.06:1; "Waiting for Movera" #B8740F on #F6EEE2, 3.29:1; the blue links #0A73E0 on #F1F2F7, 4.14:1.
- Buttons that cannot be used: Continue #A6A7A9, 2.11:1; Verify and Add car, white on #8ECBFF, 1.73:1; Material's disabled Continue and Remove vehicle.
- Chevrons #B4BBB8 (1.96:1), #B4B8C0 (1.99:1) and a radio not chosen #C7CFC9 (1.59:1) are decoration.

## G6b (My fleet and the company)

Each picture has a `-light.png` and a `-dark.png`. They come from `test/dark_mode/g6b_fleet_screens_test.dart`.

| Picture | Screen |
|---|---|
| `g6b-my-fleet`, `g6b-my-fleet-member` | My fleet: the owner (company, code, invitations, drivers, cars); a member |
| `g6b-company-details` | The company details (shown, never changed) |
| `g6b-start-company`, `g6b-join-fleet` | Start my own company; join a fleet |
| `g6b-yes-no-sheet` | The yes/no sheet (here: Log out) |

These screens read `AccountStyle.of(context)`, `FleetWords.smallIn(context)` and `MoveraTokens`. `PlusIcon` and `RowWord` take the page's ink and blue when given no colour. `askInSheet` (the Log out sheet) follows the mode; `bandSentenceOf(context)` is the mode-following `bandSentence` for the profile screens to switch to (G7). Light is today exactly; dark is a **PROPOSAL**.

**The same in both modes on purpose:** the invitation count badge, white on red #D03A2B.

**Car colour picker:** in dark, each colour dot has a 1 px ring #B4B8C0 (PROPOSAL) and the names follow the mode; light is exactly as today (`g6b-colour-picker`).

**Make logo:** `BrandLogo` (`lib/widgets/car_picture.dart`) is tinted with the page's ink when no tint is given: #1B1C20 in light as before, #F1F2F7 in dark (PROPOSAL). A caller's own tint is kept. Seen in `g6b-my-fleet` and `g6-vehicles`.

**Light texts that read below 4.5:1 today** (named in the test): page grey #777C86 on white, 4.19:1 (labels, "Offline · Active", hints); "Approved" #2F8F55, 4.05:1; "Ask to join" and "Send to Movera" while they cannot be used, white on #8ECBFF, 1.73:1.

## G7 (profile, settings, notifications, dialogs, the web start, and every screen no other group owns)

| Picture | What it shows |
|---|---|
| `g7-profile-dark.png` / `-light.png` | Profile. |
| `g7-settings-dark.png` / `-light.png` | App settings. |
| `g7-notifications-dark.png` / `-light.png` | Notifications, with the Messages badge. |
| `g7-dialog-dark.png` / `-light.png` | A dialog (the same theme for every dialog in the app). |
| `g7-contact-sheet-dark.png` / `-light.png` | Emergency contacts with the add sheet open. |
| `g7-scheduled-rides-dark.png` / `-light.png` | Scheduled rides (approved picture wsch3). |
| `g7-history-dark.png` / `-light.png` | Earnings & history (whis1). |
| `g7-campaigns-dark.png` / `-light.png` | Campaigns (wcam7). |
| `g7-driving-logs-dark.png` / `-light.png` | Driving logs (wlog3). |
| `g7-destination-dark.png` / `-light.png` | Destination mode, the picker with places. |
| `g7-airport-queue-dark.png` / `-light.png` | In the airport queue. |
| `g7-ride-requests-dark.png` / `-light.png` | Ride requests (the Radar list). |
| `g7-ride-completed-dark.png` / `-light.png` | Ride completed. |
| `g7-cleaning-fee-dark.png` / `-light.png` | Cleaning fee. |
| `g7-safety-toolkit-dark.png` / `-light.png` | The safety toolkit sheet. |
| `g7-terms-dark.png` / `-light.png` | New terms. |
| `g7-app-update-dark.png` / `-light.png` | Home's app update sheet. |
| `g7-event-details-dark.png` / `-light.png` | Home's event details sheet. |

The pictures come from `test/dark_mode/g7_screens_dark_test.dart` (the approved design tests run again in both modes) and `test/dark_mode/g7_rest_dark_test.dart` (the other screens, sheets and dialogs); together 50 screens in both modes. Run them with `DARK_SHOTS=<folder>` (`DARK_DUMP=1` prints every contrast issue); CI does not make them. The pictures here are reduced to 64 colours to keep the repo small. Both tests read every text in both modes: dark must reach 4.5:1 (icons 3:1), and a dark screen may keep only small light parts (2 % by default; the larger ones are named below with the reason).

Every dark value is a **PROPOSAL**. Light is today's colour exactly (checked token by token in `movera_tokens_test.dart`). Coloured words take today's hue, lifted just enough to read on the dark ground.

**Named exceptions in dark** (the Fable's list only):

- White on the brand blue kit button 058CFF (3.39:1): Accept, the chosen language chips, the event's Drive there.
- The Radar's Match bar 0099FF with white (3.00:1, G2's exception).
- The SOS red CB424B and the Ride Check red E5372A, fixed in both modes (min-version and update-required SOS buttons, the toolkit's SOS row).

**The same in both modes on purpose:**

- Snack bars and the update toast (dark with white words, as today).
- The waybill: a white paper picture, it stays white at night (its status bar stays dark, as in G1).
- The terms picture and the reservation pictures (their own light grounds).
- Cleaning fee: the done circle green 1E8E5A, the slider knob, the photo X on its dark disc, and the error red (`AuthColors.error`).
- The white map buttons (reservation route, trip details) and the map marks.
- The car paint colours and the colour swatches.
- Shadows, the dim behind sheets, and the black loading screen before the mode is known.

**Proposal for the owner: the ink buttons.** Today the main buttons are near-black (252E3A / 111614) with white words. In dark they turn light (F1F2F7) with dark words, so they still stand out on the dark ground. This is the same choice for the dialogs, content screens, cleaning fee, Home's update / trip problem / destination sheets and the min-version Update button. It is why those screens keep a little more light (up to 7.5 %, named in the test).

**The web start.** The app remembers the look it shows (in this browser only) and `web/index.html` paints its loading page in that look before the first frame, so no white page flashes at night. The light boot page is unchanged. The phone's own start screen: see point 4 below.

**Light texts below 4.5:1 today.** They are kept, as the rule says, and each is named in the test with its ratio and reason. Two rules hold for the whole kit: the kit grey 777C86 on white is 4.19:1, and white on the brand blue 058CFF is 3.39:1. The rest:

| Screen | Text | Ratio | Why |
|---|---|---|---|
| Scheduled rides | NEW | (badge) | white on the blue badge; the check reads the chip ground |
| History | All rides | 4.14 | kit link blue 0A73E0 on the grey page |
| History | Online — • 1 rides | 3.75 | kit grey 777C86 on the grey page |
| Campaigns | Active, Upcoming | 3.53 | campaigns grey 7A8090 on the grey page |
| Campaigns | dates, campaign names | 3.95 | the promotions grey |
| Campaigns | Earned – added to your next payout | 4.05 | kit green 2F8F55 on white |
| App update | the message, "Installed" | 3.46 | the update grey 7D898F on F9FBFA |
| App update | Version 2.0.0 | 4.39 | green 19865C on F9FBFA |
| Event details | Pickup | 4.38 | the label grey 737984 on white |
| Safety toolkit | SOS, "Calls 112 and alerts Movera" | 4.28 / 3.82 | white on the Ride Check red E5372A |
| Safety toolkit | On | 4.03 | green 19865C on its pale pill E7F4EE |
| Safety toolkit, SOS question | the sentences | 3.59 | the slate grey 7D898F on white |
| Trip status banner | Your Match was won | 3.52 | the banner grey 7D898F on FCFDFC |
| Cleaning fee | 0, 2 000,00 kr | 2.80 | the slider scale grey 9A9AA0 on white |
| Cleaning fee | Send (cannot be pressed yet) | 1.41 | white on the grey D9D9DE |
| Cleaning fee | Today 13:52 · Ride with Anna | 3.43 | the faint grey 8A8A90 on white |
| Ride completed | Anna · 08:34 | 4.26 | grey 6F737B on the grey page |
| Airport queue | the old palette's labels | 3.19 | the old subtitle grey 909090 on white |
| Airport queue | view sample details | 3.52 | the queue link blue 0088FF on white |
| Airport queue | the disabled button | 2.55 | CustomButton disabled grey 8A9297 on E4E7E9 |
| Destination mode | Choose one address, postcodes | 4.38 | the picture's grey 737984 on white |
| Destination mode | Results, 2 found | 3.85 | the picture's grey 737984 on EFF0F5 |
| Demo trip page | labels | 2.52–3.72 | the old demo page's greys (909090, A3A3A3, 7C868D, 7D898F) |
| Profile | Active | 3.63 | the card's status green 2F8F55 on F1F2F7 |

**Decided by the owner (30 Dec, pictures in `decide/`):**

1. **The line between listed offers in Ride requests: dark.** G2's `OfferSheet` now draws it in the new token `offerListLine`: light = today's ink 1B1C20, dark = the line colour 303A3F (no light seam).
2. **The main buttons: light with dark words in dark** (as above), kept.
3. **The tokens' copy** (technical, fine): the per-token copy is `MoveraTokensCopy.copyWithColors({...})` in the values part (`movera_tokens_values.dart`), because the class file was over the 1,500-line rule. `copyWith()` with no arguments still works.
4. **The phone's start screen follows the phone's own dark setting.** Android: `values/colors.xml` white, `values-night/colors.xml` 111518 (`movera_launch_ground`), read by both `launch_background.xml` files; in night mode the window behind the first frame is the same ground. iOS: `LaunchScreen.storyboard` reads the named colour `LaunchBackground` (white, dark look 111518). It cannot know the app's own Auto / Light / Dark choice: it is drawn before the app runs. Checked by `test/dark_mode/start_screen_test.dart`; not tried on a phone here (no Android or iOS build in this container).

   **To know:** the start screen follows the phone in **every** build of this line: also a build **without** the dark-mode flag, and also for a driver who picked Light. There a dark phone shows the dark start screen, then the light app. This is the owner's answer; it is not changed.

   **What it was before on Android.** `drawable-v21/launch_background.xml` (Android 5 and later, nearly every phone) drew `?android:colorBackground`, the system ground of the launch theme. By day that theme is `Theme.Light.NoTitleBar`, whose ground is white (`background_light`, #FFFFFF): a light phone shows the same pure white as before. In the phone's night mode the launch theme is `Theme.Black.NoTitleBar` (`values-night/styles.xml`, already there), whose ground is black (`background_dark`, #000000). So a dark phone used to show a **black** start screen on Android, and now shows 111518. The window behind the first frame was the MaterialComponents dark ground (#121212) in night mode; it is now 111518 too. The old `drawable/` file (Android 4) was always white; it is now white by day and 111518 at night. iOS was always white.

**Not shown in the app, so not changed:** the destination set panel (nothing opens it), the old side menu `DriverSideMenuV1` (never built), `TripChatCard`, `RateRuleNote`, the hearing dialog (behind `NotBuiltOptions.hearing`, off; its colours were still moved to tokens).

**Files not mine that still read the static light styles** (for the sweep): `account_look.dart` (`bandSentence`; these pages set the colour themselves), the session gate, and the legal / delete texts' base styles. The cleaning fee page reads `AuthText` / `AuthColors` (auth's files) for its error text, which stays the same in both modes.

**The hard-coded colours the guard still counts** in the G1, G2, G3 and G7 folders, each with its reason: `hard-coded-colours.md`.

## For S9: hard-coded colours still counted in builder 2's folders

These are the colours the guard (`test/dark_mode/hard_coded_colours_test.dart`) still counts in the G4, G5, G6 and G6b folders. Each has its reason. Kinds: **fixed** (the same in both modes on purpose), **picture** (a drawing or a picture ground), **dead** (no screen shows it), **static** (the light-only static copy kept for screens not yet moved, or read by a test), **sweep** (to move in the last sweep).

**G4: `my wallet` (6)**
- `wallet_old_next_payout_card.dart` (6): **dead**. No screen uses it; only `test/wallet/wallet_old_next_payout_card_test.dart` reads it. Sweep: remove with its test, or move it.

**G5: `support` (13), `common/chat/components` (1)**
- `support_ai.dart` (11): **picture**, the drawn support robot.
- `support_chat_card.dart` (2): **fixed**, the light support card at the top of Support (as G1 left it).
- `chat_look.dart` (1): **fixed**, a soft shadow (rgba 40,44,56 at 22%).

**G6: `auth` (2), `auth/biometric` (1), `auth/widgets` (58)**
- `reactivated_welcome.dart` (2): **fixed**, a black screen with white words in both modes.
- `biometric_screens_io.dart` (1): the grey #8E8E93 of `_CrossedPainter` is **dead** (no screen draws it). The Settings Face ID row follows the mode since G7 (builder 1); the unused `_ink` was removed in the S9 join.
- `auth_scene.dart` (36): **picture**, the drawn sign-in scene with its light ground.
- `auth_style.dart` (16): **static**, the static `AuthColors`, still read by `cleaning fee/cleaning_fee_page.dart` (**sweep**) and by the pictures (scene, balloon, the wordmark's fixed green).
- `auth_scaffold.dart` (4) and `auth_controls.dart` (1): **fixed**, black shadows and a shade at low alpha.
- `balloon_brand_intro.dart` (1): **picture**, the balloon's white shine.

**G6: `signup` (15), `documents` (19), `add vehicle` (1)**
- `signup_documents_screen.dart` (14): **fixed**, the capture view, dark in both modes (#111A17, white words and button, #FF8A80 error).
- `signup_profile_screen.dart` (1): **fixed**, the white lock on the grey #8E939C dot (the same token in both modes).
- `guide_example_drawing.dart` (11): **picture**, the guide's drawn examples with a white ground.
- `live_documents_screen.dart` (7): **static**, the old `DocumentRow` / `DocumentCard` constants. The screen now reads `AuthPalette`; `DocumentCard.border` is read once outside it. Sweep: remove the unused ones.
- `virtual_session_sheet.dart` (1): **fixed**, the sheet's scrim #05080B at 68%.
- `add_vehicle.dart` (1): **fixed**, the remove-vehicle red button #C4473A with white words (5.0:1).

**G6 / G6b: `account` (21)**
- `account_style.dart` (5): **static**, the static `AccountStyle` (line, field, amber, the hint, the app bar's white). Kept as the Fable asked; sweep once nobody reads it.
- `car_picker.dart` (6): **static**, the `CarFormStyle` constants (a test reads `border`). The screens read `AuthPalette`.
- `driver_details_screen.dart` (4): `DetailsStyle.field` / `label_` are **static** and unused (sweep). The "leave sign-up" dialog's white is **sweep** (`MoveraDialogTheme`, G7). The sheet shadow #000000 at 8% is **fixed**.
- `driver_country_screen.dart` (3): **sweep**, the "discard changes" dialog (white, black Stay, red Leave) inside `MoveraDialogTheme` (G7).
- `account_look.dart` (1): **static**, the light `bandSentence`. `bandSentenceOf(context)` follows the mode; the profile screens move to it in G7.
- `fleet_invitations.dart` (2): **fixed**, the invitation badge, white on red #D03A2B.

**`lib/widgets/color_picker.dart`** (G6b, counted under `lib/widgets`): the twelve car colours themselves (red, blue, …) are **fixed**, as data. The dot's ring and the names follow the mode (`AuthPalette.pickerRing` / `pickerName`).

## S9 (the sweep, the switch, the TestFlight input, the web limit)

**B1, the sweep** (on the join with builder 2's G4–G6b, merge 6e99685):

- The 32 "to move in sweep" colours are done; `hard-coded-colours.md` now has none left:
  - `TextWidget` with no colour reads the token `legacyTitle` (light 333333, as before). The unused `AppColor` colours (secondary, red, green, textfieldFill, liteBlue, liteGrey) are kept and listed as not used (Rule 21: nothing is deleted without the owner).
  - New tokens (light = today): `sheetGround` F7F9F9 (the driver suspended sheet was light in dark: fixed, now tested), `versionLine` A9AEB8 (the menu's version line), `riderShareTint` E8F5EC (the rider-sharing chip on the live ride).
  - Ride completed's "Guest of" reads `guestGrey`; `GuestNameBlock.grey` is kept, not used (Rule 21). `StalePositionBanner.amber` / `.ink` (not used since G7 (12)) are back too. The demo banner and `LiveSoonNotice` read tokens.
  - Kept, with the reason in the list: `TripCard`'s marks read on both grounds; `CustomTextField` is not used anywhere; `AppColor`'s last readers are the light theme ground, `CustomButton`'s blue with white words, and unused widgets.
- Cleaning fee no longer reads the static `AuthText` / `AuthColors`: `AuthText.of(context)`, and the error red is `AuthPalette.of(context).error` (light B3261E as before, dark DC665D).
- Legal and delete account read `bandSentenceOf(context)`.
- The Ride requests seam: already done (owner, point 1).
- **Every page pumped once in dark** (`test/dark_mode/every_page_dark_test.dart`, the 33 pages of the large-text walk lists): SideMenu, Profile, Wallet, RideHistory, EarningStats, Analytics, AcceptanceRate, CancelationRate, MyBank, AddNewAccount, Promotions, DrivingLogs, Preferences, Settings, Accessibility, SoundAndVoice, EmergencyContacts, PinVerification, Notifications, Documents, Vehicles, SupportInbox, ScheduledRides, SignIn, MyFleet, MyFleetNoFleet, JoinFleet, LiveDocuments, AddCar, LiveSupport, PayMovera, PayoutCard, TripDetails. No page has a light ground. Pages above 2 % light, each named in the test with why: Preferences 2.3 % (white switch knobs), SideMenu 8.6 % (the light support card, G1), SignIn 14.8 % (G6's light picture), EarningStats 3.1 % (G4's light selected chip), LiveSupport 9.4 % (support's light chat card, as the menu's), SupportInbox 3.7 % and AddNewAccount 5.4 % (the light main button, owner's point 2). The pages of the Home map, the live ride and the sheets are checked in the G1–G3 and G7 tests.

**B2, the switch.** `test/dark_mode/build_flag_test.dart` reads the real flag (nothing faked) and runs both ways. In the default build there is no Auto / Light / Dark row, and the app stays light even with Dark picked. Built with `--dart-define=MOVERA_DARK_MODE=true`, the row is on Settings with Auto by default. Both runs are green. CI runs the default build only, so the flag-on run is by hand: `flutter test test/dark_mode/build_flag_test.dart --dart-define=MOVERA_DARK_MODE=true`.

**B3, TestFlight.** `ios-testflight.yml` has one new manual input, `dark_mode` (off by default). On: that build adds `--dart-define=MOVERA_DARK_MODE=true`, nothing else; the Map ID is passed as in every build (owner 2026-12-30, 18:50 UTC; at first, "Build without Map ID" emptied it, now the app drops the Map ID by night itself). Off: the build command is exactly as before. Nothing was removed and no build was started. Checked by `test/dark_mode/testflight_dark_input_test.dart`, which runs the new shell lines with the input off and on (on: the flag, and the Map ID kept).

**B4, the web limit** (owner 2026-12-30, "Raise the limit"). The demo `main.dart.js` measured on the final code is 6,022,254 raw and 1,772,481 gzip. The demo gzip limit is now 1,772,481 (old: budget 1,760,256, hard 1,760,000). Not crossed, so not changed: the demo raw limits (6,188,032 / 6,200,000) and the live variant (1,818,091 gzip of 1,828,864; 6,186,840 raw of 6,423,552).

## TestFlight 123 (owner's two bugs, 30 Dec)

### Bug 1: the map flashed light while zooming out

- Cause: three zoom bands each had their own style (far / near / close).
  Crossing 12.4 or 15.4 sent the map a new style string, and on the phone
  a new style redraws the base map, light for a moment.
- Fix: by night ONE style for every zoom (`moveraNightStyle` = the near
  parks). The camera never swaps it. By day the bands are exactly as before.
- The close band's bolder roads are not drawn by night (PROPOSAL, the
  simplest). The far and close night styles stay in the code, unused.
- From the first frame: the night style is in the map's creation settings,
  and the iOS plugin applies it inside the map's init, before the first draw.
  Test: `night_map_zoom_test.dart` (one style from creation, 16 → 5 → 16).
- Looked at, not changed: the map view's own ground under tiles not yet
  loaded. Neither google_maps_flutter_ios 2.15.5 nor android 2.18.2
  passes a background colour to the native map (iOS GMSMapViewOptions is
  built with frame, camera and Map ID only; Android's
  GoogleMapOptions.backgroundColor is never set). Setting it needs a forked
  plugin (a dependency override with native changes), not a small line.
  Before the map exists, the Flutter loading ground is already night land
  1C242C.

### Bug 2: Auto stayed light at night, flipped, and started light

- Owner: Auto stayed light at 18:40; "sometimes dark sometimes white";
  "dark, close and reopen: white again, then dark". His answer: always the
  real sunset ("coucher de soleil"), never fixed hours, never the phone's
  setting.
- Cause: Auto read the sun only at the live reporter's fix or the start
  position of this run. Without either (fresh install, offline, a reporter
  restart, logout clearing the memory, every cold start before GPS) it fell
  back to the phone's own setting, light on the owner's phone, and turned
  dark only at the next minute tick with a position. So it flipped, and
  every start showed light first.
- Fix: Auto reads the sun at the first known of:
  1. the live reporter's fix;
  2. the start position of this run (`DriverStartPosition.cached`);
  3. Home's own GPS fix (memory only, nothing saved, no new permission);
  4. the last of 1-3 seen in this run: a fix lost later never sends Auto
     back;
  5. the centre of the zone or country the phone already knows (the last
     working zone, else the zone's, the last fix's or the phone region's
     country: Sweden, France or Tunisia), enough for sunset within about
     half an hour;
  6. the point of the phone's time zone (`DriverAppearance.timeZonePoint`).
  Auto never answers "the phone's setting" any more.
- The time-zone point: the app has no time-zone NAME (no package for it;
  none added), only the UTC offset. Longitude = 15 degrees per hour of the
  zone's standard offset (the smaller of January's and July's, so the
  summer hour is off); latitude = the centre of the app's default country
  (Sweden unless the phone says France or Tunisia). Sunset moves 4 minutes
  per degree: in the UTC+1 zone (longitude 15) Stockholm is about 12
  minutes off, Tunis about 19, Paris about 50; the latitude adds more far
  from the default country. Used only with no fix and no hint at all.
- Before the first frame: `DriverAppearance.boot()` (main.dart, before
  runApp) restores the pick, reads the saved start position from the
  phone (0.8 s at most) and decides; if the pick does not load in time it
  still decides by the sun. A night start is dark from its first frame.
- Auto re-checks at once when a position first becomes known (a second
  listener on `DriverStartPosition`; the live services keep `onMoved`) and
  when the app comes back from the background. The minute timer still runs
  while the app is open.
- The 18:00-07:00 clock PROPOSAL of the first fix is gone (owner's answer).
- Looked at for the flipping, clean: no screen or dialog forces light (each
  local `Theme` copies the app's theme: home_top_edge, ride_sheet_style,
  year_statement, upload_guide_screen, MoveraDialogTheme; one MaterialApp;
  nothing reads `platformBrightness`); the status-bar styles set per screen
  change only the bar's icons (G1); the web loading ground follows the
  look the app last showed; the sun maths reads `toUtc()`.
- Tests: `appearance_sources_test.dart`, `appearance_night_test.dart`
  (stays dark through a lost fix, a new fix, pause and resume, 30 ticks; a
  night cold start is dark from the first frame, with a saved position and
  with only the time zone; dialogs and sheets read dark), and the walk
  (`every_page_dark_test.dart`: inside all 33 pages one app, every Theme
  and Material dark).
- What only a phone can show: the native start screen (dark 111518 at
  night, set by the phone's dark setting, not by Auto) handing over to the
  first Flutter frame. The tests prove the first Flutter frame is dark;
  on a phone set to light at night the start screen itself is still white
  before that frame (the native screen cannot know the sun).

## When this branch meets main (colour guard)

- DONE in the real join (merge of main 5da613e, 30 Dec): the recount on the
  joined tree, not the patch below, sets the guard. Main's radarGreen counts
  in home/components, and one island literal left with the islands work
  (the hidden money dots now read the island's amount colour), so
  home/components stays 121; home went 16 -> 15 (the location dot's border
  is the island fill). `join-with-main.patch`: applied in the merge f47bf50 (by its recount on the joined tree, not by `git apply`), kept for the record (Rule 21).

- Apply `join-with-main.patch` (git apply) in the commit that merges main into the dark-mode work, not before. Main's `new_year_island.dart:45` `NoticeLook.radarGreen = Color(0xFF22C55E)` (train D, #855) is a fixed colour (the island stays light in both modes).
- It raises `lib/presentation/driver/home/components` from 121 to 122 (total 840 → 841) and regenerates hard-coded-colours.md (fixed 502 → 503, all 703 → 704).
- Proven on a local trial merge with origin/main of 30 Dec: the guard is green with the patch. If main changes before the join, recount instead of applying blindly.

## Islands and Home's round buttons by night (TestFlight 123, owner option B)

- Owner, 30 Dec: "All island must same color and also icons in home page",
  "All same as B but don't add edge only to those who already have".
- `HomeIslandLook.darkWithApp` is now `true` (kept as a setting, Rule 21):
  by night every island face (the home island and its faces: money / LAST
  TRIP, reservation, Exclusive, radar offers, destination, New Year
  faces), the trip island and Home's round buttons take ONE fill, the new
  token `MoveraTokens.islandFill` (light FFFFFF as today, dark 1C242C, the
  dark sheet colour).
- Edges: the offer ring (radar offers, an Exclusive; the only blue edge
  today) is 1.5 px by night, 2 px by day as today, brand blue 058CFF (4.6:1
  on the fill). No edge is added anywhere else. Edges of another kind keep
  their kind in a dark token colour: the 0.5 px grey edge of the island and
  the round buttons, and the trip island's white contour, become
  `MoveraTokens.line` (303A3F); the location dot's white border becomes the
  island fill.
- Words: the island's dark text (white-ish); pill icons light blue
  `islandBlue` 79A2ED (6.1:1). "LAST TRIP" reads `textMuted` 8E939C (5.1:1
  on the fill) and is no longer an exception.
- Shared code: every face draws on `HomeTopSurface` / `HomeIslandShell`
  (one place for fill, edge and ring); the trip island has its own shell
  (`DigitalIslandShell`), set to the same token.
- Unchanged: light mode everywhere; the black navigation banner; safety
  reds; main's green radar (22C55E, fixed, 6.9:1 on the fill).
- Tests: `island_fill_test.dart` (each kind and the round buttons, day and
  night: fill token, edge kind and width, ring 2 / 1.5, words and icon
  colours). Pictures, day | night: `pictures/islands/island-*.png`.

## Main's designs merged on 30 Dec (driver main 5da613e)

Main's new content since this branch's base: the New Year Go button
(`home_go_button.dart`: green "ON" with a white outline, the red stop
button, the radar light following the button), the New Year islands
(`new_year_island.dart`: the island radar now green, the eye on the
money island), the island eye on Home (`home_map_island.dart`), and
sound-only changes (`accept_ride_offer_sound.dart`, trip cover). No logic
of main's was changed.

- Light: main's look exactly.
- Dark: every island face takes the one island fill (above); words read
  (4.5:1). Fixed colours, the same in both modes, named:
  `HomeGoLook.onGreen` 22C55E and its white outline (on the blue button,
  not a surface), `HomeGoLook.stopRed`, the radar light (`stopRed` /
  `blue`, follows the button), `NoticeLook.radarGreen` 22C55E (6.9:1 on
  the night fill), main's reversed red / green islands with white words
  (the red one 3.08:1 in both modes, main's design).
- One literal changed for dark: the hidden money dots read the island's
  amount colour (was 111111, unreadable on the night fill).
- Tests: `test/dark_mode/main_designs_dark_test.dart` (the Go button ON
  and OFF, ten island faces, the searching island with the green radar;
  both modes, dark contrast). Pictures, day | night:
  `pictures/main/main-*.png`.
- Colour guard: recounted on the joined tree (radarGreen and onGreen are
  counted as fixed colours in home/components).

## The phone's start screen after a dark app (TestFlight 124)

Owner, TestFlight 124: "when close and reopen its black but for less than
second its white". Cause: everything white is native, before Flutter's
first frame (the first frame is dark: `appearance_night_test.dart`). The
start screen followed the phone (iOS colour `LaunchBackground`, white
unless the phone is dark; Android `values` / `values-night`), and his
phone is light.

**Owner's answer (about 21:35 UTC): "Start With the color of the mode in
that moment".** So the start shows the app's own look BOTH ways: dark at
night and light by day, whatever the phone's setting.

**Fixed (phones):** the app saves the look it shows, `dark` or `light`
(`lib/core/appearance/boot_ground_stub.dart`, shared_preferences key
`movera.bootLook`; native `flutter.movera.bootLook`), at boot and on every
change, written only when it changes and only with the dark-mode flag on.
- iOS (`AppDelegate.swift`): before the window shows (after the crash
  catcher), a saved `dark` sets the window's look to dark and a saved
  `light` to light, so Flutter's splash view (the launch storyboard until
  the first frame, which covers the engine start and everything main()
  waits for) draws 111518 or white whatever the phone's setting. Right
  after the first frame the look is given back (`.unspecified`), so system
  dialogs and the keyboard follow the phone as before.
- Android (`MainActivity.kt`, `MoveraBootLook.kt`): after `super.onCreate`,
  the window background behind Flutter's first frame is 111518
  (`movera_launch_dark`) after a dark app and white (`movera_launch_light`,
  fixed, never taken from `values-night`) after a light one. Android 13+:
  when the app goes to the background, `SplashScreen.setSplashScreenTheme`
  picks `LaunchThemeDark` or `LaunchThemeLight` for the NEXT launch's
  splash; the system remembers it. Nothing saved: 0, the phone's setting.
- Web: unchanged (`movera.bootGround`, above); the phone code is behind the
  same conditional import, so the web builds did not grow (measured with a
  Sentry DSN of the real shape, as CI does: demo 1,773,731, live 1,829,084
  gzip, the same as before).

**The limit (still follows the phone):** the system's own start picture,
drawn before any app code runs.
- iOS: the launch screen is a storyboard the system renders itself
  (Info.plist `UILaunchStoryboardName`); Apple offers no run-time API to
  change it, and the system keeps its own snapshot of it per light / dark
  appearance. The only supported choice is fixed in the build (follow the
  phone, or one fixed colour).
- Android below 13: the starting window is drawn from the theme in the
  manifest before the app's code (`values` / `values-night`); Android 12
  (API 31, 32): the system splash reads the same theme. Android 13+: the app
  picks the next splash itself (above), so only the first start after the
  look changed still shows the old one.
- For the owner, one sentence: "When the phone's own setting and the app's
  look differ (a light phone at night, or a dark phone by day), the very
  first picture can still show the phone's colour for a short moment, then
  the app's colour until the app appears; how long that moment lasts only a
  phone can measure."
- **The look of that moment, not the last one shown.** With Auto, the app
  also saves the next two moments it will turn (the next sunset and
  sunrise at the known position, epoch ms; the very moments its own rule
  turns, to the second; keys `movera.bootLookSwitch1` / `2`). A Light or
  Dark pick saves none and takes old ones away; they are saved again with
  every look and on resume, and removed with the flag off. At the start,
  iOS (`AppDelegate.bootLookNow`) and Android (`MoveraBootLook.lookAt`,
  JVM-tested with a table) pick by the phone's clock only (no position, no
  network): before the first moment the saved look, from the first until
  the second the other one, from the second on the saved look again.
- Honest fallback: when the moments are missing, unreadable, not in order,
  or the first is more than 36 h old (the app closed for over a day and a
  half), the start uses the last look shown, then turns at the first frame.
  A position change while the app was closed is not seen.
- Android 13+: the next launch's splash is fixed in advance when the app
  goes to the background, so it stays the LAST look shown; the window
  behind the first frame follows the moment. iOS: the clock decision is
  proven only on a phone.

**The question pictures** (kept as the record, Rule 21): `pictures/start/
start-A.png` (follows the phone), `start-B.png` (always dark),
`start-C.png` (one neutral middle colour). The owner answered otherwise
("Start With the color of the mode in that moment"); none of A/B/C was
built.

**Flag off:** nothing is written, and main() takes a saved look away
(`DriverAppearance.bootOff`), so the start screen follows the phone as in
every build before dark mode. Known limit (accepted, TestFlight testers
only): a phone that moves from a dark-flag build to a flag-off build shows
the old saved look in the native splash on its FIRST cold start, before
Dart has taken it away; from the second start on, the phone's setting. To
remember for the day dark mode leaves the flag.

**Boot trace:** one trace line before runApp, `app` / `start` with `kind`
`boot` and `ms` = the milliseconds main() spent before runApp (no position,
nothing personal; the trace's own allow-list, unchanged).

**Tests:** `test/dark_mode/boot_look_test.dart` (saved at boot and on every
change, flag off, main()'s wiring, the trace line, both phones read the
same key); `android/app/src/test/.../MoveraBootLookTest.kt` (JVM, run by
CI's testDebugUnitTest). **Only a phone can prove:** that the splash view
draws dark on a light iPhone and that the look is given back after the
first frame; the Android window and the 13+ splash; how long each part
lasts (the boot trace gives main()'s share). iOS's RunnerTests are empty
and not run by CI.
