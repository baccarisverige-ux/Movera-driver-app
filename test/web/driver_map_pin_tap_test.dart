// L-WEB-ADJUST-TAP (driver web page, a live fault): web/driver_map_camera.js
// held every touch back, so a finger tap on a map pin did nothing. In a real
// browser with touch (Chromium through Playwright, see
// driver_map_pin_tap_browser.js): a tap on a pin is the pin's click; a drag
// or a pinch, also one that starts on a pin, still moves the map; Google
// never sees the touch. Same repair as the rider's (movera-rider-app
// 4216aaed).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Null when node and Playwright are there, else why the test is skipped.
String? _noBrowser() {
  try {
    final run = Process.runSync('node', ['-e', "require('playwright')"]);
    return run.exitCode == 0 ? null : 'Playwright is not installed';
  } on ProcessException {
    return 'node is not installed';
  }
}

void main() {
  test(
    'L-WEB-ADJUST-TAP: in a touch browser a tap on a map pin is its click; '
    'a drag or a pinch still moves the map; Google never sees the touch',
    () async {
      final run = await Process.run('node', [
        'test/web/driver_map_pin_tap_browser.js',
        'web/driver_map_camera.js',
      ]);
      expect(run.exitCode, 0, reason: '${run.stderr}');
      final out = jsonDecode(run.stdout as String) as Map<String, dynamic>;
      Map<String, dynamic> of(String key) => out[key] as Map<String, dynamic>;
      num zoomed(String key) =>
          (of(key)['zoom'] as num) - (of(key)['zoomBefore'] as num);

      expect(of('pinTap')['pinClicks'], 1, reason: 'the pin gets its click');
      expect(of('pinTap')['moves'], 0, reason: 'a tap on a pin moves nothing');
      expect(of('pinTwoTaps')['pinClicks'], 2);
      expect(zoomed('pinTwoTaps'), 0, reason: 'two taps on a pin: no zoom');

      expect(of('pinDrag')['pinClicks'], 0, reason: 'no click after a drag');
      expect(of('pinDrag')['moves'] as num, greaterThan(0));
      expect(of('mapDrag')['pinClicks'], 0);
      expect(
        of('mapDrag')['moves'] as num,
        greaterThan(0),
        reason: 'as before',
      );
      expect(of('pinPinch')['pinClicks'], 0, reason: 'no click after a pinch');
      expect(zoomed('pinPinch'), greaterThan(0.5), reason: 'the pinch zooms');

      for (final key in [
        'pinTap',
        'pinTwoTaps',
        'pinDrag',
        'mapDrag',
        'pinPinch',
      ]) {
        expect(of(key)['google'], 0, reason: '$key: Google saw the touch');
      }
    },
    skip: _noBrowser() ?? false,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  // The same without a browser, so it also runs in CI (node only).
  test('L-WEB-ADJUST-TAP (node): no event of a tap on a pin is held back, so '
      'the browser makes its click; a drag or a second finger on it stays the '
      'map\'s; Google never sees the touch', () async {
    final run = await Process.run('node', [
      'test/web/driver_map_pin_tap_harness.js',
      'web/driver_map_camera.js',
    ]);
    expect(run.exitCode, 0, reason: '${run.stderr}');
    final out = jsonDecode(run.stdout as String) as Map<String, dynamic>;
    Map<String, dynamic> of(String key) => out[key] as Map<String, dynamic>;
    List<Object?> prevented(String key) =>
        of(key)['prevented'] as List<Object?>;
    expect(prevented('pinTap'), isEmpty, reason: 'the pin gets its click');
    expect(prevented('pinTwoTaps'), isEmpty);
    expect(
      of('pinTwoTaps')['zoom'],
      of('pinTwoTaps')['zoomBefore'],
      reason: 'two taps on a pin: no zoom',
    );
    expect(prevented('mapTap'), [
      'touchstart',
      'touchmove',
      'touchend',
    ], reason: 'a tap on the map: as before');
    expect(prevented('pinDrag'), contains('touchmove'));
    expect(prevented('pinDrag').last, 'touchend', reason: 'no click');
    expect(of('pinDrag')['moved'] as num, greaterThan(0));
    expect(prevented('pinTwoFingers'), contains('touchend'));
    for (final key in [
      'pinTap',
      'pinTwoTaps',
      'mapTap',
      'pinDrag',
      'pinTwoFingers',
    ]) {
      expect(of(key)['stopped'], of(key)['events'], reason: '$key: Google');
    }
  }, skip: _hasNode() ? false : 'node is not installed');
}

bool _hasNode() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
