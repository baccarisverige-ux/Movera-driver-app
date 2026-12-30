import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Base split (owner 2026-11-05, rule 25): the driver texts live in one file
// per area, lib/l10n/parts/<area>.<lang>.arb, and tool/l10n_parts.py
// combines them into the one ARB per language that gen-l10n reads.

const _langs = ['en', 'fr', 'sv'];

List<String> _areas() =>
    Directory('lib/l10n/parts')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.arb'))
        .map((name) => name.split('.').first)
        .toSet()
        .toList()
      ..sort();

/// What tool/l10n_parts.py writes: the inner lines of every area file,
/// areas in name order.
String _merged(String lang) {
  final bodies = <String>[];
  for (final area in _areas()) {
    final lines = File(
      'lib/l10n/parts/$area.$lang.arb',
    ).readAsStringSync().trimRight().split('\n');
    if (lines.length > 2) {
      bodies.add(lines.sublist(1, lines.length - 1).join('\n'));
    }
  }
  return '{\n${bodies.join(',\n')}\n}\n';
}

void main() {
  test('each ARB is exactly its area files combined', () {
    for (final lang in _langs) {
      expect(
        File('lib/l10n/app_$lang.arb').readAsStringSync(),
        _merged(lang),
        reason: 'Run python3 tool/l10n_parts.py and commit the result.',
      );
    }
  });

  test('each area holds the same messages in every language, once', () {
    final seen = <String, String>{};
    for (final area in _areas()) {
      Set<String> keys(String lang) =>
          (jsonDecode(File('lib/l10n/parts/$area.$lang.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .keys
              .where((k) => !k.startsWith('@'))
              .toSet();
      for (final lang in _langs) {
        expect(keys(lang), keys('en'), reason: '$area.$lang.arb');
      }
      for (final key in keys('en')) {
        expect(seen[key], isNull, reason: '$key is in ${seen[key]} and $area');
        seen[key] = area;
      }
    }
  });

  test(
    'the split kept every message (3807 en entries, 2620 fr / sv; +4 en / +2 fr sv the offer sound picker: Offer sound, Play {name} (owner GO 30 Dec); +2 en / +1 fr sv the roundabout line as spoken (owner 30 Dec); -26 en / -13 fr sv the 10 voice names and the voice list texts went (one man voice, owner 30 Dec; never on main); +6 en / +3 fr sv Sound & voice spoken words: metres and kilometres in full, the rider message intro (owner V2 30 Dec; fr approved, sv PROPOSAL); +2 en / +1 fr sv Sound & voice one man voice: the hint when the phone has none (owner V1 30 Dec; fr sv PROPOSAL); +26 en / +13 fr sv Sound & voice logic: what the trip voice says, 8 trip events, 4 device issues, the sample (owner Q4/Q5 30 Dec; fr sv PROPOSAL); +48 en / +24 fr sv Sound & voice step 0 mockup: the 10 voices, new rows, flash, low battery banner (owner 30 Dec; fr sv PROPOSAL); +6 en / +3 fr sv dark mode S1: Auto, Light, Dark (owner 30 Dec; fr sv PROPOSAL); +3 en fr sv the Home button: Go, ON, OFF (T18, owner 27 Dec); +1 en fr sv the short History tile of the bar window (T18); +10 en / +5 fr sv the AI in the support chat: Yes, No, its name, what it is, is writing; +2 en / +1 fr sv a company\'s driver is connected to his fleet\'s bank (owner 26 Dec); +30 en / +15 fr sv the bank page where the driver types his bank (owner 26 Dec); -4 en / -2 fr sv the word Version (owner 26 Dec: only the number, in the menu); +4 en / +2 fr sv Write to Movera as a conversation: the welcome, tell us; +8 en / +4 fr sv the start sheet of a booked ride and of the next trip (owner 25 Dec), two sentences of the old box went; +6 en / +3 fr sv the PIN row says what the zone decided, Get help on the Safety row (ND-2, ND-3); +4 en / +2 fr sv radarApp list notices; +2 en / +1 fr sv the update reminder: This version is too old; +4 en / +2 fr sv the virtual session: its name, Waiting for approval; +4 en / +2 fr sv the event page: Start at, Drive there; +2 en / +1 fr sv the words over the new earnings of a route change; +2 en / +1 fr sv A 8 the company sentence of a fleet member; +2 en / +1 fr sv a late booked ride (W1-10); +4 en / +2 fr sv the support conversation in Notifications (wnot2); +4 en / +2 fr sv write without a trip, a trip that is not his any more; +6 -6 en / +3 -4 fr sv driver Support like the rider\'s: two filters and the empty list came, four unused sentences went; +8 en / +4 fr sv the four rows of Ride completed (wdone7); +16 en / +8 fr sv the support trip picker of the new design; +4 en / +2 fr sv the support card of the new design; +6 en / +3 fr sv Match animation and the Radar list count; +4 en / +2 fr sv P4 See more payouts and the Payout title; +1 en fr sv Ride types; +2 en fr sv To airport, From airport on a booked ride; +12 en / +6 fr sv the Campaigns page in the new design; +16 en / +8 fr sv the Driving logs page in the new design; +54 en / +27 fr sv the ride sheet and +8 en / +4 fr sv the cancel pop-up and the waybill (decision 319); +26 en / +13 fr sv Home sheet rows; +34 en / +17 fr sv the driver cleaning fee page; +2 en / +1 fr sv pay in car on the booked ride; +12 en / +6 fr sv only the missing car photos; +3 en / +2 fr sv 0.18.252 the rider pays in the car; +6 en / +4 fr sv fleet daily invitation limit; +8 en / +4 fr sv payouts paused or paid to the fleet; +2 en / +1 fr sv payouts go to the fleet; +2 en / +1 fr sv job 29 owner invitation ran out; +2 en / +1 fr sv job 14 solved ticket names Write to Movera; +8 en / +4 fr sv 0.18.233 Ride Check lines without numbers; +2 en / +1 fr sv job 19 ticket Solved; +4 en / +2 fr sv job 19 support stars; +12 en / +6 fr sv booked ride refusals; +2 en / +1 fr sv trip details passenger paid without the method; +2 en / +1 fr sv Wallet bank added; +18 en / +9 fr sv live refusal words; +4 en / +2 fr sv waiting for answer, until at; +2 en / +1 fr sv job 19 trip help sent; +2 en / +1 fr sv job 19 closed support topic; +4 en / +2 fr sv 0.18.229 paid in the app (Klarna, Revolut Pay, Link); +38 en / +19 fr sv 0.18.226 driver trip details; +2 en / +1 fr sv 0.18.226 bank change payout pause; +18 en / +9 fr sv 0.18.226 company (seller) details, read-only (step 2G); +4 en / +2 fr sv held, sent later; +48 en / +24 fr sv wallet payout week details; +2 en / +1 fr sv 0.18.223 payment switched to cash mid-ride; +6 en / +3 fr sv Fable 2 payment error texts; +2 en / +1 fr sv 0.18.223 Google Pay name; +24 en / +12 fr sv 0.18.223 card payments (collect nothing, bank for payouts); +6 en / +3 fr sv stale standing fix warning; +22 en / +11 fr sv 0.18.209 taximeter line, receipt number, payout Movera parts; +22 en / +11 fr sv 0.18.209 Movera promotion (credit) texts; +4 en / +2 fr sv 0.18.205 guest booking; +4 job 4 mockup title, sections, Igår; +6 job 4 notice chips; +1 Fable round 4; +4 Fable round 3 Face ID texts; +6 Face ID ask again, Klart!, Loggar in…, Avbryt, error line; +0.18.195 Face ID sign-in + the Face ID block + the choice screen; +0.18.186 cancel screens; +0.18.178 car picker; +0.18.175 PIN type-code-first hint + PIN krävs chip; +0.18.172 preferred areas; +online status strip; +cash sheet price recalculated; +radar tap wording; +ride types autosave error; -20 Profile-only texts moved to ProfileLocalizations (fleet #679 web budget); +0.18.159 fleet needs a car; +P16c minimum app version; +P29 year statement; +0.18.149 signed out by Movera; +0.18.144 live location; +Stripe Pay Movera by card; +new price notice; +M3 collect rows; +0.18.139 Pay Movera screen; +0.18.134 delete my account + account_closed; +0.18.133 6-digit SMS code label; +0.18.133 SMS not sent + SMS daily limit; +D18b history month picker; +J11 owes-limit line; +BQ-V44 campaigns; +BQ-V15 menu new driver; +0.18.109 fleet other country; +0.18.108 C9b stop paused + back + not at stop; +0.18.101 SOS contacts SMS; +V42 arrive hint distance; +A5 next payout; +0.18.93 C9 waiting paused + no-show away; +A7 refund-taken notice; +SV break, +G30 e-mail verified, +G32 waybill commission, +0.18.66 call hint + version line, +0.18.65 next trips switch, +0.18.56 chat, +0.18.57 emergency numbers, +0.18.58 arrived distance; +job 9 airport_queue, +go_offline, +job 8 calls, +job 10 blocked_pairs, +L8 driver early end, +0.18.51 beforePickup, +M22 payout summary)',
    () {
      const counts = {'en': 3807, 'fr': 2620, 'sv': 2620};
      for (final lang in _langs) {
        final arb =
            jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
                as Map<String, dynamic>;
        expect(arb.length, counts[lang], reason: lang);
      }
    },
  );
}
