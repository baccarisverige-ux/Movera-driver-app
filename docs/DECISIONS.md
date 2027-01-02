# Movera platform decisions (P1, P2, P4, D11)

Written 21 September 2026. These are the Week 0/1 product records from
*Movera Platform Audit & Work Plan*. They are not a backend and they do not
change Driver or Rider screens.

## P1 — Canonical vocabulary

| Concept | Canonical name | Notes |
|---|---|---|
| Trip identifier | `tripId` | Neutral to Rider `rideId` and Driver `offerId`/`tripId`. Rider rename is R4 (later). |
| Trip lifecycle | `TripStatus` | See enum below. Payment and rating are **not** trip states. |
| Currency code | `SEK` | ISO 4217. Minor units are öre integers. |
| Vehicle categories | `economy`, `comfort`, `premium`, `priority`, `xl`, `electric`, `pet` | Contract seed ids (`contracts/contract.json#categories`); ids come from the admin Pricing catalog, which may add more. `movera` is a read-only alias of `economy` for one release. The driver app still shows its display names ("Movera", "Movera XL") and maps them with `CategoryCatalog` (`lib/core/contracts/category_catalog.dart`); "Booster Seat" is an extra, not a category. |

### TripStatus

Happy path:

`draft → quoted → requested → searching → offered → accepted → driver_to_pickup → arrived → rider_onboard → in_trip → approaching_dropoff → completed`

Terminal:

`completed` · `cancelled_by_rider` · `cancelled_by_driver` · `cancelled_by_admin` · `cancelled_by_system` · `no_show` · `expired` · `failed`

The source of truth is now `contracts/contract.json` (v0.18.361, movera-contracts a0c31187, copy only: 0.18.347 to 0.18.361 change nothing the driver app reads). Before:

The source of truth is now `contracts/contract.json` (v0.18.346, draft, movera-contracts #301 c8f6931e, contract.json sha256 f7ee819b… (final, after e0fe3b0d 7648bc4d…), with the Fable check F1 (the push plays the zone start sound for an app that sent offerSoundId; first draft 60a61e7d, 617278da…), the Fable's order of 30 Dec ~20:30 UTC for SOUND-VOICE: `driverSound` start values, `driverSound.offerSoundStart`, `DriverPreferences.offerSoundId` and the per-sound offer push names; this app sends `offerSoundId` only when `GET /driver/config` serves `offerSoundStart`. Before: v0.18.345 (movera-contracts 4b608833, train C Orbit, next line); v0.18.339, a working number, movera-contracts 0d989e9c, branch claude/a2-bank-join, T25 driver 115: contracts main 0.18.336 (dc18c570) joined with the whole driver bank (fc2ee2d5), the owner's order of 27 Dec; the release session gives the real number; the app claims 0.18.252. Before: v0.18.332, movera-contracts fd08b5f4, branch claude/driver-bank-checked. Built in the app, shown only in a zone whose server says so: `driverBankDetails` (the driver types his bank in the app in a zone whose `bankDetails.mode` is `typed`), with `state` and `waitingPayouts` of its review, and the notices `bank_approved` and `bank_refused` with the link `movera-driver://bank`. The rest that is new since 0.18.263 is not read by this app yet.) Before:
The source of truth is now `contracts/contract.json` (v0.18.345, movera-contracts 4b608833, branch claude/orbit-repair-2026-12-29, train C: contracts main 0.18.343 (1e90e4f5) + the Support page (0.18.344) + the AI that answers first, called Orbit (0.18.345); the driver reads the name Orbit (`supportAiName`, en, fr, sv), nothing else new. Before: v0.18.343, movera-contracts 03cf8771, the money check of 2026-12-29 (the repairs and round 2), copy only, the driver reads nothing new from it. Before: v0.18.342, movera-contracts 20803774, job 13: a failed card refund given back by hand, copy only, the driver reads nothing new from it. Before: v0.18.341, movera-contracts 34584209, train A: booked rides 0.18.340 and the bonus inside the four admin trip actions 0.18.341, copy only. Before: v0.18.339, movera-contracts 0d989e9c, branch claude/a2-bank-join, T25 driver 115: contracts main 0.18.336 (dc18c570) joined with the whole driver bank (fc2ee2d5), the owner's order of 27 Dec; the release session gives the real number; the app claims 0.18.252. Before: v0.18.332, movera-contracts fd08b5f4, branch claude/driver-bank-checked. Built in the app, shown only in a zone whose server says so: `driverBankDetails` (the driver types his bank in the app in a zone whose `bankDetails.mode` is `typed`), with `state` and `waitingPayouts` of its review, and the notices `bank_approved` and `bank_refused` with the link `movera-driver://bank`. The rest that is new since 0.18.263 is not read by this app yet.) Before:
The source of truth is now `contracts/contract.json` (v0.18.336, movera-contracts dc18c570; the app claims 0.18.252. 0.18.264 to 0.18.336: the copy only, the app on main reads nothing new from it. New in 0.18.263: the cleaning fee on its own line of a payout week and of the year statement (`PayoutBreakdown.cleaningFee`, `DriverIncomeTotals.cleaningFees`; no longer inside rides). New in 0.18.262: the driver's cleaning claim (`cleaningClaims`, GET and one multipart POST `/driver/trips/{tripId}/cleaning-claim`), read by the cleaning fee page and its link on Trip details, shown only when the server says the zone has it. Before, in 0.18.254: `DriverReservation.paymentMethod` and `payInCarAmount` (v0.18.254) on the booked ride; the notice `rider_pays_in_car` of owner decision 122, with the server's words and amount. `callsOn` (v0.18.252) hides the call button of the ride. In the contract but not read by the app yet: `longRide` (v0.18.236) and the company payouts `Payout.payee` (v0.18.254), the reason the claim waits. Before: copy v0.18.245 with claim 0.18.233; before that v0.18.233, movera-contracts 06a85cf5: Ride Check times, switches per reason, two positions off route, words without numbers; the driver app reads them; 0.18.231 support chat and 0.18.232 search limit: nothing read here; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.229, movera-contracts ad63f8bd: P2 step K, Klarna, Revolut Pay and Link behind country switches, all not ready; the driver reads paymentMethod "card" for them plus appPaymentMethod and only the words change to "Paid in the app – collect nothing"; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.225, movera-contracts 4c75547d: driver payout details: each Wallet week with its lines and "Other" items (GET /driver/payouts/week), together with airportPickup: v0.18.224 airport terminal pickup (pickup.airportLabel on the cards), on top of v0.18.223 card + Apple Pay per zone, Stripe TEST, ships OFF: "Paid by card – collect nothing" only for an explicit paymentMethod card / apple_pay; My bank "Add bank to get paid"; after v0.18.209 Movera promotion on pay-in-car trips (moveraCredit: wallet first, weekly cap per driver, tax labels; ships OFF), v0.18.213 promotions, v0.18.218 stale standing fix (GeoFix.resentAt, CountryRules.staleFixMaxMinutes), v0.18.219 offers to a driver with an old position, v0.18.220 silent while online (server and dispatch), v0.18.221 Sentry net held and v0.18.222 pickup lock; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.228, movera-contracts 323e3fca (PR #259): P3 card debt wallet; the driver app reads none of the new fields, no change; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.226, payment builder P1 branch: card-testing limits, driver bank change payout pause; payment builder P1b branch: company (seller) details for invoices; payment builder P1c branch: driver trip details (GET /driver/trips/{tripId}/details); before that v0.18.225, movera-contracts 4c75547d: driver payout details: each Wallet week with its lines and "Other" items (GET /driver/payouts/week), together with airportPickup: v0.18.224 airport terminal pickup (pickup.airportLabel on the cards), on top of v0.18.223 card + Apple Pay per zone, Stripe TEST, ships OFF: "Paid by card – collect nothing" only for an explicit paymentMethod card / apple_pay; My bank "Add bank to get paid"; after v0.18.209 Movera promotion on pay-in-car trips (moveraCredit: wallet first, weekly cap per driver, tax labels; ships OFF), v0.18.213 promotions, v0.18.218 stale standing fix (GeoFix.resentAt, CountryRules.staleFixMaxMinutes), v0.18.219 offers to a driver with an old position, v0.18.220 silent while online (server and dispatch), v0.18.221 Sentry net held and v0.18.222 pickup lock; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.205, guest booking guestName on trips and accepted reservations; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.199, Face ID kept after "Logga ut" (keepAfterSignOut); v0.18.195 job 0.18.189 biometric sign-in before it; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.198, reopen grace: a driver who reopens the app within the zone's reopenGraceSeconds stays online; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.196, Sentry crash reporting; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.195, job 0.18.189 biometric sign-in, renumbered 2026-12-02 + the 2 revoke fixes + the short Face ID question; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.193, job 0.18.187 diagnostic trace (bug log); copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.194, route + ETA everywhere; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.188, account deletion follow-up + reactivation within 30 days; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.186, cancel screens + upgrade while searching; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.183, job 0.18.178 car catalogue; copied byte-for-byte from the `movera-contracts` repository).
The source of truth is now `contracts/contract.json` (v0.18.183 (job 0.18.178 car catalogue), copied byte-for-byte from the `movera-contracts` repository; see "Contract v0.3" and "Contract v0.4" below).
The source of truth is now `contracts/contract.json` (v0.18.182, job 0.18.175 PIN; copied byte-for-byte from the `movera-contracts` repository; see "Contract v0.3" and "Contract v0.4" below).

Driver `ActiveRideStage` maps onto the live slice only:

| ActiveRideStage | TripStatus |
|---|---|
| `headingToPickup` | `driver_to_pickup` |
| `waitingForRider` | `arrived` |
| `onTrip` | `in_trip` |

### Separate machines (not TripStatus)

- **PaymentStatus:** `pending → authorized → captured`, plus `failed`, `refunded`
- **RatingStatus:** `pending → submitted → skipped`
- **DriverOnlineStatus:** `offline`, `going_online`, `online`, `on_trip`, `suspended`

## P2 — Market / currency

**SEK / Stockholm.** Rider and Driver already run this market. Admin's USD / New York sample data is placeholder and is replaced in A10. Named owner: Movera product (this record).

## P4 — State ownership

| State | Owner | Clients |
|---|---|---|
| Trip status | Backend | Rider, Driver, Admin receive projections |
| Driver availability | Backend | Driver sends intent; Admin may suspend |
| Fare | Backend | Clients display a quote; they do not invent totals |
| Payment status | Backend / PSP | Rider sees result; Driver sees payout implication |
| GPS | Driver device sends, backend stores | Rider/Admin receive a projection |
| Queued next trip | Backend (`GET /api/v1/drivers/:id/queue`) | Driver `WaybillRepository.next` is the local slot |

Until a backend exists, each app keeps its current mock, but **new code uses these names**.

## D11 — Online status after restart

A driver does **not** return online after a crash or cold start. Going online is an explicit action. `DriverSessionController.restore()` therefore stays offline even if the last in-memory write was online.

## Out of this record

P3 (`movera-contracts` OpenAPI) consumes this document. R3–R5 and D5 (full ActiveRideStage replacement) wait on this record and do not redesign screens.

D3 — `GeoPoint` is the domain type. `LatLng` conversion lives in `lib/core/geo/geo_point_maps.dart`. `RoadRoute.points` is `List<GeoPoint>`.

D4 — Driver, Vehicle, DriverDocument, and Earnings repositories exist under `lib/core/` as in-memory seams. Screens are not yet wired (no UX change).

D6 — `Money` stores öre integers and formats `104,80 kr`. Existing screen literals are unchanged until a later wiring pass.

D7 — History detail takes a `TripHistoryRecord`. Tapping a history card opens that trip, not dummy Pakistan/USD copy.

D8 / D9 — `DriverRealtime` is a sequence-numbered envelope. `riderCancelled` is a kind on that envelope. Screens do not subscribe yet.

P5 — ~~Same envelope shape as Rider's `RideRealtimeEvent`~~. This was not true: the Driver and Rider envelopes differed (fields, status type, kinds). Both apps now target the one envelope in `contracts/contract.json#realtime` (`eventId, tripId, sequence, version, kind, occurredAt, serverTime` + optional `projection, location, etaSeconds, cancelFee, message`).

## Active ride crash recovery (Safari / PWA)

Safari was killing the tab during an active trip (`A problem repeatedly occurred`) because `AcceptRide` rebuilt `CustomGoogleMap` (an `HtmlElementView`) on every `LiveVehicleAnimator` pose tick (~60fps) and every 2m GPS `setState`. After the reload, the ride lived only in the Navigator stack and in-memory repositories, so Home came back empty.

Fix (no UX change):

- The map keeps a stable `ValueKey('active-ride-map')` and is not rebuilt for the moving car (D-07/D-08). A 33 ms ticker (about 30 Hz) checks the car's pose and, only when it moved, hands the one car marker to `CustomGoogleMap`, which sends it once per frame with `GoogleMapsFlutterPlatform.updateMarkers`; lines and pins are not sent again.
- GPS `setState` is gone. There is no web GPS distance filter: the trip watches with `distanceFilterMeters: 0` on every platform, and a fix that changes nothing on screen outside the map rebuilds nothing (D-07), so each browser fix is cheap.
- `PrefsActiveRideRepository` stores `movera_driver_active_ride` (6h freshness). Home restores `AcceptRide.fromPersisted` after a crash, reload, or PWA resume.
- Lifecycle pause persists the snapshot and stops GPS; resume continues the same trip.
- D11 still holds: restoring a trip does **not** restore `online = true`.

## Active ride stage transitions (no remount)

Pickup → Waiting → On trip stays on the same `AcceptRide` route. The sheet used a stage-suffixed `ValueKey`, which remounted the panel (and felt like a reload) on every slide. Camera `fitRoute` / `focusPickup` on those transitions fought live follow.

Fix (no UX change, no lifecycle change):

- Stable `ValueKey('active-ride-panel')` and `ValueKey('active-ride-slide-action')`. Stage keys remain as zero-size markers for tests.
- Stage changes update copy, slide label and markers in place. GPS, map, overlays and sheet position stay mounted.
- Waiting and on-trip transitions do not re-fit the camera or flash `Routing…`. First map create and crash-restore may still fit.


## Contract v0.4 (October 2026)

`contracts/` now holds the shared Movera contract v0.18.361 (`tool/sync_contract.sh` a0c31187, copy only; before: v0.18.360, 22aa937d; v0.18.359, 31ce1d8c; v0.18.358, d13edf26; v0.18.357, d3b71c65; v0.18.356, 5ef34d2b; v0.18.354, ee97677a; v0.18.353, 2ee2164b; v0.18.352, 14f9f98f, contracts #323; v0.18.351, dbdbfeb4, contracts #320; v0.18.350, 4d9eda8e, contracts #305; v0.18.346, c8f6931e, contracts #301 final (F1, driverChoiceWins), first draft 60a61e7d; before: v0.18.345, 4b608833, train C Orbit; v0.18.343, 03cf8771; v0.18.339, 0d989e9c; the app claims 0.18.252; what it does not read yet is named above); `test/contract/contract_copy_test.dart` pins that version and `TripTransitions.contractVersion`. The 0.4 line is additive to v0.3 below; `contracts/CONTRACT.md` has the full notes:

- v0.4.0: per-zone config fields (languages, tips, payment methods, waiting by category, auto-offline, driver bonus limits), `TripProjection.acceptedAt`, whole-star ratings and admin dispatch (direct assign, radar group, lock after accept).
- v0.4.1: `DriverAppConfig.reservations` carries the reservation timings and the running-late ETA watch.
- v0.4.2: the `reservations.leaveNow` switch is gone (Leave now always opens the trip); reservations on/off for the zone and per driver.
- v0.4.3: route-change pricing counts a booked stop once and keeps offer raises.
- v0.4.4: the rider's after-cancel reason command (no driver change).
- v0.5.0 (23 Oct 2026, additive): pickup pay per category (`pickupPay.byCategory`: tiered km ranges, a maximum per ride, the rider's fixed fee; `Offer.pickupPay` is the server's number, the driver sees the total only), the stopped / driving signal (`GeoFix.moving`, `speedMps`) with the Radar limits per state in `offers.radarApp` / `exclusiveWhileDriving`, the surge schedule, sign-in / tokens / push devices (`/auth/*`, `/push/devices`, test numbers with a fixed code outside production) and the config document version. The app keeps its demo pickup-pay maths until the server sends `Offer.pickupPay`; the v0.4 `pickupPay` keys stay in the document until v0.6.
- v0.5.1–v0.5.3 (25 Oct 2026, additive): a live trip is accepted only from an offer (`accept` from `requested` is scheduled-only); §14 driver sign-up, fleets and documents (`driverOnboarding`: the details screen after the first sign-in, `driver` and `fleet` accounts, the fleet code with the owner's name and e-mail, cars owned by fleets and picked by drivers, documents per country uploaded to the server). The driver app's live mode (`MOVERA_AUTH_REQUIRED=true`) uses these; the demo keeps its local sample data.
- v0.5.4–v0.7.1 (26–27 Oct 2026, additive): the rider's raise and "I'm on the way"; 10 missed Exclusive offers in a row before offline (`ZoneDefaults.missedExclusiveBeforeOffline`); `child_seat` in the category seed (the driver app's "Booster Seat"); SOS (§15); middle-stop arrive/leave (`POST /driver/trips/{tripId}/stops/{i}/arrive|leave`, the "Framme vid stoppet" button, §3.8).
- v0.7.2 (28 Oct 2026, owner Pricing answers): no surge notice to drivers (`contract.json#surgeNoticeRemoved`; the v0.7.1 Home banner is removed); Home's map colours the surge zones from `GET /driver/surge-map` (`lib/core/surge/`: low `#FFC79E`, medium `#FF8A3D`, high `#E5482B`, ~40 % fill, 2 px edge, no text or number; asked on going online, every 60 s while online on Home and on coming back to the front, the last answer kept on a failure, nothing offline; the demo draws three zones around the driver). The waiting tip is only "Hög bonus i närheten", inside a zone or within 3 km of one.
- v0.8.0–v0.8.1 (27–28 Oct 2026): the settings flow (`contracts/fixtures/settings_flow.json`, live driver config, Exclusive deny/offline rules in §6.7); v0.8.1 carries v0.7.2 pricing on top.
- v0.9.0 (28 Oct 2026): real data part 3 (§18): payouts (`fixtures/payouts.json`; `PayoutLine` breakdown is admin only, the driver app shows only the payout total), support ticket messages, fixed rating tags, risk signals and KPIs. Additive; X-Api-Version stays `0.5`.
- v0.10.0 (28 Oct 2026): Content (§19): admin-published driver-home / driver-event / help / legal / app-versions items, `GET /driver/content?zoneId`, `POST /account/terms/accept`. Additive; X-Api-Version stays `0.5`.
- v0.10.4 (28 Oct 2026): one status word list (§20, `contract.json#statusWords`): the app shows the contract's sv/fr/en status words via `tool/gen_status_words.py` (ARB entries plus `lib/core/contracts/status_words.g.dart`); `test/contract/status_words_contract_test.dart` fails when a word differs. Swedish says "Resenär", never "Passagerare".
- v0.11.0 (28 Oct 2026): Zones from the server (§20): `GET /driver/zones` (open zones with names and outline), read on start and on `config_published` doc `zones`; onboarding cities whose zone is not open are hidden. Additive; X-Api-Version stays `0.5`.
- v0.12.0 (28 Oct 2026): Ride check answers (§22): `POST /driver/trips/{tripId}/ride-check` (shown, then ok | need_help). Additive; X-Api-Version stays `0.5`.
- v0.13.0 (28 Oct 2026): Trip chat (§23): the chat closes at drop-off; calls only through `POST /trips/{tripId}/call` (masked number, 503 `call_unavailable` without a provider); no real phone number of the rider in any driver payload. Additive except the chat window; X-Api-Version stays `0.5`.
- v0.14.0 (28 Oct 2026): Activation needs approved documents (`409 documents_not_approved`, `details` "<scope>:<type>"); a car whose required documents are not all approved can't be picked or driven (reason `vehicle_documents_not_approved`). The app names the missing documents and shows such a car as "Can't be driven – upload documents" without a pick button.
- v0.15.0 (29 Oct 2026): Sign-in group 1: the sign-in calls wait up to 60 s with "Starting the server…"; 429 waits shown in minutes; "Too many wrong tries" highlights Resend code; a restricted number can join the waiting list (`POST /auth/waitlist`); test builds list the test numbers (`GET /auth/test-accounts`, not in production).
- v0.17.0 (29 Oct 2026): Past ride route: `GET /trips/{tripId}/path` (driven path from the trip trace, else the planned route); the past-ride screen keeps the map fixed on the top 40 %, fits the route with the pickup and drop-off pins, shows the category icon, date and time and status, and no person photo.
- v0.18.0 (29 Oct 2026): Driver group 2 "Onboarding" (§25): the app follows the admin's onboarding settings of the driver's country (`GET /driver/onboarding/settings`: document lists with the admin's own types and texts, which expire, warning days, car rules per category, four car photos). Home sheet "Important reminders (N)" from `GET /driver/reminders` (red blocks going online, orange due soon, tap-to-fix); an upload guide per document and country (drawn example, checklist, tips, one Upload button; camera blocked → Open Settings / Choose file; uploads wait up to 60 s and keep the photo with Try again); the info session's "How to book" (content slot `driver-info-session`) and "Waiting for Movera"; "Start my own company" in My fleet (`POST /driver/fleet/start-company`); a fleet with no approved car, or no car picked, cannot go online. The old demo expiry store (`lib/core/documents`, `document_renewal.dart`, `document_preview.dart`) is gone.
- v0.18.1 (29 Oct 2026): Cash shows the final price (live bug A, owner: "Server's final price (Recommended)"): before Collect cash the live app asks `GET /driver/trips/{tripId}/complete-preview` and shows its `cashDue` (with "Ending before the destination – price recalculated" when `earlyEnd`, owner decision 28: more than 300 m from the drop-off), then sends it as `cashCollected` on `complete`. The preview is frozen for 2 minutes: the app sends its `previewId` with the cash; a `409 price_changed` shows the sheet again with the server's fresh price (the old amount is never resent). No preview answer: no sheet, the booked price is never shown as the amount; a server without the preview (`404`) keeps the old finish. (the owner allotted 0.17.3; renumbered after group 2, v0.18.0.)
- v0.18.2 (30 Oct 2026): Sign-in group 1 re-check (§24, owner): the phone field starts with Sweden +46 or France +33 only, from the last good fix, the last zone, then the device region ("France or sweden"); until a language is picked (or the account has one) the app speaks the phone's language when it is sv/fr/en, else the start country's, else English ("Phone language (Recommended)"); with no stored session no signed-in call is made (config, its stream, zones and content start right after sign-in; a 401 is never retried in a loop nor reported as an error, "Yes, stop it (Recommended)"); the 4th code digit sends the code at once and Verify stays ("Check by itself (Recommended)"); a wrong code empties the boxes, keeps the error line and the focus ("Clear boxes (Recommended)"); the details step has no second terms tick and still sends `termsAccepted: true` ("Ask once (Recommended)").
- v0.18.3 (30 Oct 2026): Driver group 2 re-check (§28, owner R1–R10, driver-app parts): every car meets the country's base year and Booster Seat (child_seat) goes only with a ride type, its name translated, and a refused car says each problem (`category_not_allowed` details) ("Year rule for every car (Recommended)"); a red "Join a fleet to drive" line with Join a fleet and Start my own company buttons (`no_fleet`, `actions`) ("Red 'Join a fleet' line (Recommended)"); document names follow the country (`nameByCountry`, the server's names first) ("Name per country (Recommended)"); Home and Documents read the documents and reminders again every 60 s, when the app returns and when a screen comes back, and the bell opens a decided document or My fleet (`reviewNotices`, "Update + notice (Recommended)"; push is later, R7); the upload guide shows the admin's checklist and tips of the country, else the app's ("Admin edits all text (Recommended)"); wording ("Bank details were rejected", no "in My fleet" on My fleet, the hold line names the real first reason, no "go online" to a non-active account), the details step keeps the phone row after a reload and writes the birth date as YYYY-MM-DD ("Fix all (Recommended)").
- v0.18.4 (30 Oct 2026): Driver group 3 Home & going online (§29, owner decisions 1–3, G3-R1, R2, R5, driver-app parts): going online sends a fresh position and a 409 `location_required` shows "Turn on location to go online" with Open Settings on the reason card, phone location off blocks Go online before the server is called, battery saver warns once ("Check both (Recommended)"); position keeps being sent while online, also locked, with a "Movera is online" notification on Android and background location on iOS ("Keep sending in background (Recommended)"); a restart while online or the server's set_offline notice shows "You were set offline – tap to go online again" ("Offline + tell him (Recommended)", "Offline after 5 min (Recommended)"); outsideArea shows "You are not eligible to drive in this area" once per entry (G3-R2); going online waits up to 60 s with "Starting the server…" after 5 s (`auth.slowStart`); real destination address; the map starts on the driver ("Fix all (Recommended)"). The web build cannot keep sending with the tab hidden or the screen locked (browsers stop geolocation there); the server then sets the driver offline after `autoOffline.noFixMinutes` and he reads the set-offline line when he comes back.

## Contract v0.3 (19 October 2026)

`contracts/` held the shared Movera contract v0.3 for Rider, Driver and Admin. It is copied byte-for-byte; `test/contract/contract_copy_test.dart` checks it against `contracts/CHECKSUMS`. Change it upstream and re-sync, never here. `docs/contracts/openapi.yaml` is now only a pointer to `contracts/openapi.yaml`.

- `TripStatus` has 19 values incl. `cancelled_by_system`; one terminal set. Local storage (journal, history, terminal markers) writes the wire name and still reads older camelCase saves (`TripStatusWire.parse`).
- `TripTransitions` (`lib/core/contracts/trip_transitions.dart`) mirrors `contract.json#transitions`; contract tests replay `fixtures/scenarios.json`. `ActiveRideController` checks every local stage change against it.
- Driver no-show is `no_show` (it was saved as `cancelled_by_driver` + `rider_no_show`).
- A driver cancel before the rider is on board does not end the trip: it goes back to dispatch (`searching`; a reservation goes back to `requested`). On this phone the trip is over all the same, so local records keep that status with the driver's cancel reason. After the rider is on board a driver cancel is `cancelled_by_driver`.
- `CancelReasonCode` (`lib/core/contracts/cancel_reason_code.dart`) is the contract's code registry; `DriverTripGateway` is typed with it, `expectedVersion` and an idempotency key (interface only; no network).
- `Money` JSON is `{amountMinor, currency}` with ISO exponents (SEK/EUR 2, TND 3); `Money.fromJson` is strict wire input, `Money.fromStoredJson` also reads the legacy `minorUnits` key from local storage only.
- `DriverRealtimeEvent` carries the v0.3 envelope (`eventId`, server `sequence`, `version`, `kind` incl. `driver_cancelled`, `payment_updated`, `rating_updated`, `message`, UTC `occurredAt`/`serverTime`, `location`, `cancelFee`). The gate drops a seen `eventId` or an old sequence, accepts gaps (resync) and, after a terminal status, lets only payment, rating and message events through. `MemoryDriverRealtime` still numbers events: it is the in-process stand-in for the server, not a client rule.
- `RideOffer.fare`, `fareBoost` and `cashToCollect` are `Money`; the app formats them locally (`fareLabel`, …). Other trip models still carry SEK labels (follow-up).

- v0.18.229 P2 step K4 (contract appPaymentMethods.viewers.driver / driverTexts; Fable K4 GO with 4 corrections): a ride paid with Klarna, Revolut Pay or Link reaches the driver as paymentMethod "card" (every card rule: nothing to collect, no cash screen) plus appPaymentMethod. Only the words change: "Paid in the app – collect nothing" and its sub-line on the collect sheet, the trip island, ride history rows and ride completed (lib/core/payments/paid_in_app.dart; a 50-trip registry cleared on sign-out; TripHistoryRecord.appPaymentMethod so stored history keeps it after a restart). The method name stays "Card". The cash rule wins: a cash amount above 0 never says collect nothing. The history detail page is changed later on top of P1c's rewrite.
