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
