# Driver translations, one file per area

Rule 25 (owner 2026-11-05 "Split first"): **new texts go in their area file**,
`lib/l10n/parts/<area>.<lang>.arb`, in all three languages (en, fr, sv), with
the English `@key` description next to the English text. Never edit
`lib/l10n/app_<lang>.arb`: Flutter gen-l10n needs one ARB per language, so
`tool/l10n_parts.py` writes it from the area files.

After a change run `python3 tool/l10n_parts.py` and `flutter gen-l10n`, and
commit the result. CI (`python3 tool/l10n_parts.py --check`) and
`test/l10n/l10n_parts_test.dart` fail when an ARB differs from its parts.

Areas: account, airport_queue (fix job 9), app (`@@locale` only), auth, cancel, fleet, general_a_k,
blocked_pairs (fix job 10), stop_wait (C9b, v0.18.108 middle-stop waiting), general_l_z (texts shared by many screens, by first letter), navigation,
reservations, safety, support, trip, vehicle, chat (G9 part 2, §78), pay_movera (v0.18.139 Pay Movera screen), live_location (v0.18.144), biometric (v0.18.189 Face ID sign-in), guest (v0.18.205 guest booking), movera_credit (v0.18.209 Movera credit, Lane B job 1), taximeter (v0.18.209 taximeter line, receipt number, payout Movera parts), stale_fix (2026-12-11 stale standing fix warning), card_payments (v0.18.223 card + Apple Pay rides, bank for payouts), wallet_payouts (2026-12-14 wallet payout week details), cleaning_fee (2026-12-23 the driver's cleaning fee page, decisions 185 to 188), home_sheet (2026-12-23 rows of the Home sheet), ride_sheet (2026-12-23 the ride sheet of a trip), cancel_popup and waybill (decision 319, 2026-12-23), driving_logs (2026-12-24 the Driving logs page in the new design, wlog3), ride_completed (2026-12-24 the four rows of Ride completed, wdone7), appearance (2026-12-30 dark mode S1: Auto / Light / Dark; fr and sv words are a PROPOSAL)., sound (2026-12-30 Sound & voice, the 10 voices, flash; fr and sv words are a PROPOSAL). A file over ~800 lines gets a
new area. A new area is a new `<area>.en.arb`, `<area>.fr.arb` and
`<area>.sv.arb` with the same keys.
