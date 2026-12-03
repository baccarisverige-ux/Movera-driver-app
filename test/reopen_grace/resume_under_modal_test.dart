// v0.18.198 Fable round 2 (2026-12-03): the app-update sheet opens over Home
// on the first frame (home_map_sheet.dart), so Home is not the current route
// when a quick reopen's resume runs. Returning without a step left the server
// online while the app showed offline. Under a sheet with no trip held the
// resume must still go online; only a held trip skips it.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/reopen_resume.dart';

void main() {
  ReopenResumeStep step({
    bool mounted = true,
    bool tripCheckDone = true,
    bool onlineOrGoing = false,
    bool tripHeld = false,
    bool homeCovered = false,
  }) => reopenResumeStep(
    mounted: mounted,
    tripCheckDone: tripCheckDone,
    onlineOrGoing: onlineOrGoing,
    tripHeld: tripHeld,
    homeCovered: homeCovered,
  );

  test('Home under the app-update sheet, no trip: the resume goes online', () {
    final s = step(homeCovered: true);
    // ignore: avoid_print
    print('resume under a modal sheet, no trip: $s');
    expect(s, ReopenResumeStep.goOnline);
  });

  test('a held trip (restored trip screen) skips the resume', () {
    expect(step(tripHeld: true, homeCovered: true), ReopenResumeStep.skip);
    expect(step(tripHeld: true), ReopenResumeStep.skip);
  });

  test('Home free: goes online; already online or going: skip', () {
    expect(step(), ReopenResumeStep.goOnline);
    expect(step(onlineOrGoing: true), ReopenResumeStep.skip);
  });

  test('trip check not done in time, or Home gone: offline + card', () {
    expect(step(tripCheckDone: false), ReopenResumeStep.offline);
    expect(step(mounted: false), ReopenResumeStep.offline);
  });
}
