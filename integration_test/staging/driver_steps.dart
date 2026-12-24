import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/driver_details_screen.dart';
import 'package:movera/presentation/driver/auth/phone_verify.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_controls.dart';
import 'package:movera/presentation/driver/home/components/island_waiting.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/signup/signup_entry.dart';

import 'check_log.dart';
import 'type_text.dart';

/// UI steps of the staging device run, on the real app, through its keys.
///
/// The binding waits in real time: `pump(d)` lets `d` pass on the phone,
/// with real network calls going on meanwhile.

Finder byKey(String key) => find.byKey(ValueKey<String>(key));

bool shows(Finder finder) => finder.evaluate().isNotEmpty;

/// Called after every pump of [pumpUntil] (the trip test samples the
/// screen there: blank frames, full-screen loaders). Null = nothing.
void Function()? pumpProbe;

/// Hard stop for the test's steps (the trip test sets it, then clears it
/// for its clean-up): past it every [pumpUntil] / [wait] returns at once,
/// so the running step ends in seconds and the clean-up and Go offline
/// still run inside the test's and Test Lab's time limits. Null = none.
DateTime? stepsHardStop;

bool get pastStepsHardStop {
  final stop = stepsHardStop;
  return stop != null && DateTime.now().isAfter(stop);
}

/// Pumps until [done] or [timeout] (or [stepsHardStop]); taps known
/// one-off prompts meanwhile.
Future<bool> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 30),
  Duration step = const Duration(milliseconds: 250),
  bool dismiss = true,
}) async {
  var end = DateTime.now().add(timeout);
  final stop = stepsHardStop;
  if (stop != null && stop.isBefore(end)) end = stop;
  while (DateTime.now().isBefore(end)) {
    await tester.pump(step);
    pumpProbe?.call();
    if (done()) return true;
    if (dismiss) await dismissPrompts(tester);
  }
  return done();
}

/// Waits for Home's menu button to take a tap; true when it does.
///
/// Online and waiting for a trip (after Rate → Done), the island shows
/// "Finding trips" or a waiting message and tucks its menu button
/// (R13-1, home_map_top_island.dart: `tucked` includes `waiting`); the
/// button only comes back when the island is touched
/// (island_waiting.dart `touch()`), for 8 s. So: when that waiting face
/// is up, touch the island once (the tap only closes the face), then
/// wait for the button. Any other face that tucks the menu (a passing
/// message, a reservation) is not tapped: its tap does something else.
/// The plain [timeout] wait stays as the fallback.
Future<bool> homeMenuTappable(
  WidgetTester tester,
  Finder menu, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final waitingFace = find.byType(DigitalWaitingFace);
  final island = byKey('last-trip-launcher');
  if (shows(menu)) return true;
  await pumpUntil(
    tester,
    () => shows(menu) || (shows(waitingFace) && shows(island)),
    timeout: timeout,
  );
  if (shows(menu)) return true;
  if (!(shows(waitingFace) && shows(island))) return false;
  CheckLog.say('STEP touched the island to bring the menu back');
  await tester.tap(island.first, warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 400));
  return pumpUntil(tester, () => shows(menu), timeout: timeout);
}

/// Lets [duration] pass on the phone, dismissing one-off prompts.
Future<void> wait(WidgetTester tester, Duration duration) =>
    pumpUntil(tester, () => false, timeout: duration);

/// Prompts a fresh install may show over Home. The test answers them the
/// way a driver would to get on with the work (later / close / accept the
/// staging terms), and says so in the log.
const List<String> _prompts = <String>[
  'push-later',
  'content-update-close',
  'content-terms-accept',
  'legal-accept-button',
];

Future<void> dismissPrompts(WidgetTester tester) async {
  for (final key in _prompts) {
    final finder = byKey(key);
    if (!shows(finder)) continue;
    CheckLog.say('STEP prompt "$key" answered');
    await tester.tap(finder.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// The error line the sign-in screens show, if any (the app's words; they
/// never repeat the number).
String? authError() {
  final errors = find.byType(AuthErrorText);
  if (!shows(errors)) return null;
  return (errors.evaluate().first.widget as AuthErrorText).message;
}

/// The sign-up page (v0.18.166; the details screen before it): what the app
/// opens after the code for a driver who is not an active one.
bool onSignUpPage() =>
    shows(find.byType(SignupEntry)) || shows(find.byType(DriverDetailsScreen));

const _notActive =
    'the app opened the sign-up page: the test driver is not an active driver '
    'on the test server (approve it in the test admin)';

/// Signs in with [phone] and [code] through the real screens.
///
/// Returns null on Home, else why not. Already signed in: straight to Home.
Future<String?> signIn(
  WidgetTester tester, {
  required String phone,
  required String code,
}) async {
  final first = await pumpUntil(
    tester,
    () =>
        shows(find.byType(DriverSignIn)) ||
        shows(find.byType(DriverHome)) ||
        onSignUpPage(),
    timeout: const Duration(seconds: 60),
    dismiss: false,
  );
  if (!first) return 'neither the sign-in screen nor Home showed in 60 s';
  if (shows(find.byType(DriverHome))) return null;
  if (onSignUpPage()) {
    return _notActive;
  }

  final field = byKey('auth-phone-field');
  if (!shows(field)) return 'sign-in screen has no phone field';
  await typeText(tester, field, phone);
  await tester.pump(const Duration(milliseconds: 400));
  final box = byKey('auth-consent-box');
  await tester.ensureVisible(box);
  await tester.tap(box, warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 400));
  final next = byKey('auth-continue');
  await tester.ensureVisible(next);
  await tester.tap(next, warnIfMissed: false);
  // A sleeping staging server answers in up to ~60 s.
  final codeScreen = await pumpUntil(
    tester,
    () => shows(find.byType(DriverPhoneVerification)) || authError() != null,
    timeout: const Duration(seconds: 90),
    dismiss: false,
  );
  if (!codeScreen || !shows(find.byType(DriverPhoneVerification))) {
    return 'no code screen after Continue: ${authError() ?? 'timeout 90 s'}';
  }

  final pin = find.descendant(
    of: byKey('auth-code'),
    matching: find.byType(EditableText),
  );
  if (!shows(pin)) return 'code screen has no code field';
  await typeText(tester, pin.first, code);
  await tester.pump(const Duration(milliseconds: 600));
  // The last digit sends the code by itself; Verify is the fallback.
  final verify = byKey('auth-verify');
  if (shows(verify) && !shows(find.byType(DriverHome))) {
    await tester.pump(const Duration(seconds: 2));
    if (shows(verify) && !shows(find.byType(DriverHome))) {
      await tester.tap(verify, warnIfMissed: false);
    }
  }
  final home = await pumpUntil(
    tester,
    () =>
        shows(find.byType(DriverHome)) ||
        onSignUpPage() ||
        (shows(find.byType(DriverPhoneVerification)) && authError() != null),
    timeout: const Duration(seconds: 90),
    dismiss: false,
  );
  if (onSignUpPage()) {
    return 'signed in, but $_notActive';
  }
  if (!home || !shows(find.byType(DriverHome))) {
    return 'code not taken: ${authError() ?? 'Home did not open in 90 s'}';
  }
  return null;
}

/// Keys inside the reason layer that are not a reason themselves.
const Set<String> _reasonParts = <String>{
  'home-reason-layer',
  'home-reason-close',
  'home-reason-action',
};

/// Reason cards Home shows instead of going online (`home-reason-<id>`).
List<String> homeReasons() => <String>[
  for (final element
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('home-reason-') &&
                !_reasonParts.contains((w.key! as ValueKey<String>).value),
          )
          .evaluate())
    (element.widget.key! as ValueKey<String>).value,
];

/// Taps the radar ring above the closed sheet (the go-online control).
Future<bool> tapGoOnline(WidgetTester tester) async {
  final orb = byKey('trip-radar-touch-target');
  final ready = await pumpUntil(
    tester,
    () => shows(orb),
    timeout: const Duration(seconds: 45),
  );
  if (!ready) return false;
  final rect = tester.getRect(orb.first);
  await tester.tapAt(Offset(rect.center.dx, rect.top + 12));
  await tester.pump(const Duration(milliseconds: 300));
  return true;
}

/// Taps [finder] only where a tap really lands on it (hit-testable, not
/// offstage or covered). A tap that would miss is logged as a miss
/// (named [what]) instead of being sent blind. Returns whether it tapped.
Future<bool> tapHit(WidgetTester tester, Finder finder, String what) async {
  final hit = finder.hitTestable();
  if (!tester.any(hit)) {
    CheckLog.miss(
      shows(finder)
          ? '$what is in the tree but not tappable (offstage or covered)'
          : '$what not in the tree',
    );
    return false;
  }
  await tester.tap(hit.first, warnIfMissed: false);
  return true;
}

/// Waits until [finder] can be tapped and lies still (a sheet that is still
/// rising carries its button along). False: not in [timeout].
Future<bool> atRest(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 5),
}) {
  Rect? last;
  return pumpUntil(tester, () {
    final hit = finder.hitTestable();
    final now = tester.any(hit) ? tester.getRect(hit.first) : null;
    final still = now != null && now == last;
    last = now;
    return still;
  }, timeout: timeout);
}

/// The row [title] of the open side menu. The menu has two pages side by
/// side, and a list builds only the rows near the screen: page and list are
/// pulled until the row is there. The profile's row carries the driver's
/// name, so [title] tr.profile is found by its key. Finds nothing when the
/// menu has no such row.
Future<Finder> menuEntry(WidgetTester tester, String title) async {
  final drawer = byKey('driver-side-menu');
  final entry = find.descendant(
    of: drawer,
    matching: title == tr.profile
        ? byKey('menu-profile-header')
        : find.text(title),
  );
  final pages = byKey('menu-pages');
  // The page that is open, then the second, then the first.
  for (final pull in const [0.0, -300.0, 300.0]) {
    if (pull != 0 && shows(pages)) {
      await tester.fling(pages, Offset(pull, 0), 1200, warnIfMissed: false);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    final list = find.descendant(of: drawer, matching: find.byType(ListView));
    for (var i = 0; i < 6 && !shows(entry) && shows(list); i++) {
      await tester.drag(list.first, const Offset(0, -240), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
    }
    if (shows(entry)) break;
  }
  return entry;
}

/// The online radar's keys that go offline on a 1 s hold: Home's sheet up,
/// sheet down, and sheet down with a trip found (home_map_panels.dart).
const List<String> _holdOffKeys = <String>[
  'home-radar-hold-off',
  'home-radar-sheet-down-hold',
  'home-radar-trip-found-hold',
];

/// Goes offline the app's way: a 1 s hold on the online radar, or, while it
/// shows a trip to take, a long press on it. No question follows (owner
/// 2026-11-26): true once the radar stands on its offline face.
Future<bool> goOffline(WidgetTester tester) async {
  final long = byKey('home-radar-long-press');
  Finder? hold() {
    for (final key in _holdOffKeys) {
      final hit = byKey(key).hitTestable();
      if (tester.any(hit)) return hit;
    }
    return null;
  }

  final ready = await pumpUntil(
    tester,
    () => hold() != null || tester.any(long.hitTestable()),
    timeout: const Duration(seconds: 20),
  );
  if (!ready) {
    CheckLog.miss(
      'no online radar tappable in 20 s (in tree: '
      '${[
        for (final k in [..._holdOffKeys, 'home-radar-long-press'])
          if (shows(byKey(k))) k,
      ]})',
    );
    return false;
  }
  if (hold() case final radar?) {
    CheckLog.say('STEP go offline: 1 s hold on the radar');
    final gesture = await tester.startGesture(tester.getCenter(radar.first));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await gesture.up();
  } else {
    CheckLog.say('STEP go offline: long press on home-radar-long-press');
    await tester.longPress(long.hitTestable().first, warnIfMissed: false);
  }
  final off = await pumpUntil(
    tester,
    () => shows(byKey('radar-offline')),
    timeout: const Duration(seconds: 30),
    dismiss: false,
  );
  if (!off) CheckLog.miss('the radar did not come to its offline face');
  return off;
}

/// Android Back, as the system button sends it.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump(const Duration(milliseconds: 600));
}

/// True when Home is the only page on the root navigator, no drawer open.
bool onHomeOnly(WidgetTester tester) {
  if (!shows(find.byType(DriverHome))) return false;
  if (shows(byKey('driver-side-menu'))) return false;
  final navigators = find.byType(Navigator).evaluate();
  if (navigators.isEmpty) return false;
  final root = (navigators.first as StatefulElement).state as NavigatorState;
  return !root.canPop();
}

/// Back until Home is alone again (at most [tries] presses).
Future<int> backToHome(WidgetTester tester, {int tries = 3}) async {
  var presses = 0;
  while (presses < tries && !onHomeOnly(tester)) {
    await systemBack(tester);
    presses++;
  }
  return presses;
}
