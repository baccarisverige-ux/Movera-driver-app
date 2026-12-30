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

## For S9: hard-coded colours still counted in builder 2's folders

These are the colours the guard (`test/dark_mode/hard_coded_colours_test.dart`) still counts in the G4, G5, G6 and G6b folders. Each has its reason. Kinds: **fixed** (the same in both modes on purpose), **picture** (a drawing or a picture ground), **dead** (no screen shows it), **static** (the light-only static copy kept for screens not yet moved, or read by a test), **sweep** (to move in the last sweep).

**G4: `my wallet` (6)**
- `wallet_old_next_payout_card.dart` (6): **dead**. No screen uses it; only `test/wallet/wallet_old_next_payout_card_test.dart` reads it. Sweep: remove with its test, or move it.

**G5: `support` (13), `common/chat/components` (1)**
- `support_ai.dart` (11): **picture**, the drawn support robot.
- `support_chat_card.dart` (2): **fixed**, the light support card at the top of Support (as G1 left it).
- `chat_look.dart` (1): **fixed**, a soft shadow (rgba 40,44,56 at 22%).

**G6: `auth` (2), `auth/biometric` (3), `auth/widgets` (58)**
- `reactivated_welcome.dart` (2): **fixed**, a black screen with white words in both modes.
- `biometric_screens_io.dart` (3): `_ink` and the #252E3A words of the Settings Face ID row are **sweep** (that row is G7). The grey #8E8E93 of `_CrossedPainter` is **dead** (no screen draws it).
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
