import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../design/design_pages_harness.dart';
import '../design/campaigns_design_test.dart' as campaigns;
import '../design/ride_history_design_test.dart' as history;
import '../design/scheduled_rides_design_test.dart' as scheduled;
import '../design/trip_details_design_test.dart' as trip;
import 'contrast_harness.dart';

/// Dark mode G7, "the rest": the approved design tests of the screens no
/// other group owns, run again in dark and in light. At every moment the
/// design test takes its picture, every text must reach 4.5:1 in dark
/// (named exceptions below) and the dark screen may keep only small light
/// parts. Light is today's look: a light text below 4.5:1 today is listed
/// with its ratio and reason, never changed here.
///
/// DARK_SHOTS=(a folder) writes the pictures; DARK_DUMP=1 prints all issues.
void main() {
  final shots = Platform.environment['DARK_SHOTS'];

  Future<void> shot(WidgetTester t, GlobalKey key, String name) async {
    if (shots == null) return;
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  void runBoth(String area, void Function() designTests) {
    for (final mode in const [ThemeMode.dark, ThemeMode.light]) {
      group('$area (${mode.name})', () {
        setUp(() {
          designThemeMode = mode;
          designShotCheck = (t, key, name) async {
            final id = 'g7-$name';
            await shot(t, key, '$id-${mode.name}');
            final issues = await contrastIssuesOnScreen(
              t,
              key,
              mode: mode,
              onTopOnly: true,
            );
            if (Platform.environment['DARK_DUMP'] != null) {
              for (final i in issues) {
                // ignore: avoid_print
                print('DUMP $id $i');
              }
            }
            final unexpected = [
              for (final i in issues)
                if (!_allowed(id, i)) i,
            ];
            expect(
              unexpected,
              isEmpty,
              reason: '$id\n${unexpected.join('\n')}',
            );
            if (mode == ThemeMode.dark) {
              final share = await lightShareOnScreen(t, key);
              expect(
                share,
                lessThanOrEqualTo(_lightAllowed[id] ?? .02),
                reason:
                    '$id: ${(share * 100).toStringAsFixed(1)} % of the dark '
                    'screen is light',
              );
            }
          };
        });
        tearDown(() {
          designThemeMode = null;
          designShotCheck = null;
        });
        designTests();
      });
    }
  }

  runBoth('Scheduled rides', scheduled.main);
  runBoth('Ride history', history.main);
  runBoth('Trip details', trip.main);
  runBoth('Promotions', campaigns.main);
}

/// DARK: how much of a screen may stay light (default 2 %), with why.
const Map<String, double> _lightAllowed = {
  // The drawn route previews: the white rings of the pins and the white
  // edge of the route line are map marks, the same in both modes.
  'g7-wsch3-built': .03,
};

/// LIGHT texts already below 4.5:1 today (not changed by dark mode):
/// 'screen: text' -> (ratio today, reason).
const Map<String, (double, String)> _lightToday = {
  'g7-wsch3-built: 30/12': (4.19, _kit),
  'g7-wsch3-built: 31/12': (4.19, _kit),
  'g7-wsch3-built: NEW': (
    1.12,
    'white on the blue badge; the check reads the chip ground, not the badge',
  ),
  'g7-wsd1-built: Pickup': (4.19, _kit),
  'g7-wsd1-built: Drop-off': (4.19, _kit),
  'g7-wsd1-built: Accept  •  412,00 kr': (
    3.39,
    'white on the brand-blue kit button',
  ),
  'g7-wall3-16-built: Continue': (3.39, 'white on the brand-blue kit button'),
  'g7-whis1-built-history: View all 1 rides': (3.39, _kitBlue),
  'g7-whis1-built-*: * · Comfort · — · —': (4.19, _kit),
  'g7-whis1-built-all-rides: Completed': (4.19, _kit),
  'g7-whis1-built-history: All rides': (
    4.14,
    'kit link blue #0A73E0 on the grey page',
  ),
  'g7-whis1-built-history: Online —  •  1 rides': (
    3.75,
    'kit textSecond #777C86 on the grey page',
  ),
  'g7-whis1-built-history: icon U+F0254': (
    1.0,
    'white arrow on its grey square: the check reads the white card '
        'around the square',
  ),
  'g7-wall3-14-built-other-earnings: Cash trips: your fare minus the cash you collected.':
      (4.19, _kit),
  'g7-wall3-14-built-other-earnings: Earnings *': (4.19, _kit),
  'g7-wall3-13-built-trip: Comfort · *': (4.19, _kit),
  'g7-wall3-13-built-trip: Finished far from drop-off · Answer: I\'m OK': (
    4.19,
    _kit,
  ),
  'g7-wall3-13-built-trip: The exact address is hidden for privacy': (
    4.19,
    _kit,
  ),
  'g7-wall3-13-built-trip: Your earnings': (4.19, _kit),
  'g7-wcam7-built: Active': (3.53, 'Campaigns grey #7A8090 on the grey page'),
  'g7-wcam7-built: Upcoming': (3.53, 'Campaigns grey #7A8090 on the grey page'),
  'g7-wcam7-built: Ends *': (3.95, _promoGrey),
  'g7-wcam7-built: Starts *': (3.95, _promoGrey),
  'g7-wcam7-built: Evening hours': (3.95, _promoGrey),
  'g7-wcam7-built: Evenings': (3.95, _promoGrey),
  'g7-wcam7-built: Weekday peak': (3.95, _promoGrey),
  'g7-wcam7-built: Weekend rides': (3.95, _promoGrey),
  'g7-wcam7-built: Earned – added to your next payout': (
    4.05,
    'kit green #2F8F55 on white',
  ),
  'g7-wall3-14-built-other-earnings: Settled in your next payout.': (
    4.19,
    _kit,
  ),
  'g7-wall3-16-built: You never pay to cancel. Under 1 h to pickup a cancel is late and counts toward a pause.':
      (4.19, _kit),
};

/// DARK named exceptions (the plan's list only).
const Map<String, String> _darkExceptions = {
  'g7-wsd1-built: Accept  •  412,00 kr': _kitBlue,
  'g7-wall3-16-built: Continue': _kitBlue,
  'g7-whis1-built-history: View all 1 rides': _kitBlue,
};

const _kitBlue = 'white on the brand-blue kit button (named exception)';

bool _allowed(String name, ContrastIssue i) {
  final key = '$name: ${i.text}';
  // A * in a key stands for any words (a clock time, a sum).
  V? find<V>(Map<String, V> list) =>
      list[key] ??
      [
        for (final e in list.entries)
          if (e.key.contains('*') &&
              RegExp(
                '^${e.key.split('*').map(RegExp.escape).join('.*')}\$',
              ).hasMatch(key))
            e.value,
      ].firstOrNull;
  if (i.mode == ThemeMode.dark) return find(_darkExceptions) != null;
  final today = find(_lightToday);
  return today != null && i.ratio >= today.$1 - .01;
}

const _promoGrey = 'Campaigns grey #7A8090 on white';

const _kit = 'kit textSecond #777C86 on white, as everywhere in the kit';
