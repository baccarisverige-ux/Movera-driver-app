import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../../integration_test/hold_ride_button.dart';
import '../harness/iphone_interceptor.dart';

/// The tapping machine: the real demo app, driven by a seeded random hand.
///
/// Each step taps, drags, goes back, changes the text size or the language,
/// or lets time pass (the demo offers, rides and timers arrive in their own
/// order). After every step it checks five things: no exception, nothing is
/// smaller on the iPhone than on Android (its wrapper is on in every test),
/// the top page has a size and something visible, the top page has a way
/// out, and no page is open twice. The seed is printed on every failure.
class _ScriptedLocation implements DriverLocationRepository {
  const _ScriptedLocation();

  DriverLocation get _fix => DriverLocation(
    point: const GeoPoint(59.3293, 18.0686),
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );

  @override
  Future<DriverLocation> getCurrentPosition() async => _fix;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      Stream<DriverLocation>.value(_fix);
}

class MachineFault implements Exception {
  MachineFault(this.seed, this.step, this.kind, this.detail, this.log);
  final int seed;
  final int step;
  final String kind;
  final String detail;
  final List<String> log;
  @override
  String toString() =>
      'TAPPING MACHINE seed=$seed step=$step $kind: $detail\n'
      'last steps:\n  ${log.skip(log.length > 25 ? log.length - 25 : 0).join('\n  ')}';
}

/// Reads the routes of the root Navigator in stack order, from the
/// overlay (no hook in lib needed).
class _Routes {
  List<Route<dynamic>> get stack {
    final out = <Route<dynamic>>[];
    NavigatorState? root;
    for (final e in collectAllElementsFrom(
      WidgetsBinding.instance.rootElement!,
      skipOffstage: false,
    )) {
      // _ModalScopeStatus is the route's own inherited scope: a child of it
      // reads the route.
      if (e.widget.runtimeType.toString() != '_ModalScopeStatus') continue;
      ModalRoute<dynamic>? r;
      e.visitChildElements((c) => r ??= ModalRoute.of(c));
      if (r == null) continue;
      root ??= r!.navigator;
      if (r!.navigator != root) continue;
      if (!out.contains(r)) out.add(r!);
    }
    return out;
  }
}

void setUpMachine() {
  DriverRuntimeConfig.current = const DriverRuntimeConfig(
    simulatedArrival: true,
    externalRouting: false,
    skipAccountActivation: true,
    liveMapTicker: false,
    reservationPopup: false,
    islandHint: false,
    radarSound: false,
  );
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  CompletionJournal.resetForTesting();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  WaybillStore.reset();
}

/// The pages of the root Navigator, bottom first (for the machine's own test).
List<Route<dynamic>> machinePages() => _Routes().stack;

Route<dynamic>? _spinPage;
var _spinSteps = 0;

const _textSizes = <double>[1.0, 1.3, 2.0, 0.85];

Future<void> runMachine(WidgetTester tester, int seed, {int steps = 60}) async {
  final rnd = Random(seed);
  _spinPage = null;
  _spinSteps = 0;
  final log = <String>[];
  final routes = _Routes();
  addTearDown(() async {
    DriverLanguage.current.value = 'en';
    WaybillStore.reset();
    await tester.binding.setSurfaceSize(null);
  });
  DriverLanguage.current.value = 'en';
  await tester.binding.setSurfaceSize(const Size(390, 844));

  Widget app() => const MoveraApp(locationRepository: _ScriptedLocation());

  final exceptions = <String>[];
  final oldOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    exceptions.add(details.exceptionAsString().split('\n').first);
    if (const bool.fromEnvironment('MACHINE_LOG')) {
      debugPrint(
        'MACHINE DETAIL ${details.toString().split('\n').where((l) => l.contains('file:///') || l.contains('creator:') || l.contains('overflowed')).take(8).join('\n')}',
      );
    }
  };
  addTearDown(() => FlutterError.onError = oldOnError);

  void fault(int step, String kind, String detail) {
    FlutterError.onError = oldOnError;
    throw MachineFault(seed, step, kind, detail, log);
  }

  await tester.pumpWidget(app());
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pump(const Duration(milliseconds: 300));

  for (var step = 0; step < steps; step++) {
    final roll = rnd.nextInt(100);
    String did;
    if (roll < 25) {
      did = await _guided(tester, rnd);
    } else if (roll < 50) {
      did = await _tapSomething(tester, rnd);
    } else if (roll < 55) {
      did = await _dragSomething(tester, rnd);
    } else if (roll < 63) {
      await tester.binding.handlePopRoute();
      did = 'back';
    } else if (roll < 68) {
      final scale = _textSizes[rnd.nextInt(_textSizes.length)];
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      did = 'text size $scale';
    } else if (roll < 72) {
      final lang = DriverLanguage.supported[rnd.nextInt(3)];
      DriverLanguage.current.value = lang;
      did = 'language $lang';
    } else {
      final ms = 200 + rnd.nextInt(4000);
      did = 'wait ${ms}ms';
      for (var t = 0; t < ms; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 400));
    log.add('$step: $did');
    if (const bool.fromEnvironment('MACHINE_LOG')) {
      debugPrint('M $seed $step: $did');
    }

    final ex = tester.takeException();
    if (ex != null) fault(step, 'exception', '$ex');
    if (exceptions.isNotEmpty) fault(step, 'exception', exceptions.first);
    _checkPage(tester, routes, step, fault);
  }
}

/// The page checks alone, for the machine's own break-on-purpose tests:
/// throws a [MachineFault] whose kind names the broken rule.
void checkPagesForTest(WidgetTester tester) {
  _spinPage = null;
  _spinSteps = 0;
  for (var step = 0; step < 12; step++) {
    _checkPage(tester, _Routes(), step, (st, kind, detail) {
      throw MachineFault(0, st, kind, detail, const <String>[]);
    });
  }
}

void _checkPage(
  WidgetTester tester,
  _Routes routes,
  int step,
  void Function(int, String, String) fault,
) {
  if (IPhoneSizes.smaller.isNotEmpty) {
    final first = IPhoneSizes.smaller.first;
    IPhoneSizes.clear();
    fault(step, 'smaller on iPhone', first);
  }
  // A removed page still fades out for a moment: only live pages count.
  final pages = routes.stack
      .whereType<PageRoute<dynamic>>()
      .where((r) => r.isActive)
      .toList();
  if (pages.isEmpty) return;
  final top = pages.last;
  final ctx = top.subtreeContext;
  if (ctx != null) {
    final box = ctx.findRenderObject();
    if (box is RenderBox && box.hasSize && box.size.isEmpty) {
      fault(step, 'page 0x0', '${top.settings.name ?? top.runtimeType}');
    }
    var visible = 0;
    void visit(Element e) {
      final w = e.widget;
      // The bar alone is not content: a page with a bar and nothing under
      // it is empty too.
      if (w is AppBar || w is SliverAppBar) return;
      if (w is Text ||
          w is RichText ||
          w is Icon ||
          w is Image ||
          w is ProgressIndicator) {
        visible++;
      }
      if (visible < 1) e.visitChildElements(visit);
    }

    (ctx as Element).visitChildElements(visit);
    if (visible == 0 &&
        find.byKey(const ValueKey('headless-map')).evaluate().isEmpty) {
      fault(step, 'empty page', '${top.settings.name ?? top.runtimeType}');
    }
  }
  // A loading page that never loads: the same page shows only a spinner
  // for more than 10 steps.
  var spinner = false;
  var words = false;
  void scan(Element e) {
    final w = e.widget;
    if (w is ProgressIndicator) spinner = true;
    if (w is Text || w is RichText) words = true;
    if (!words) e.visitChildElements(scan);
  }

  if (ctx != null) (ctx as Element).visitChildElements(scan);
  final spinning = spinner && !words;
  if (spinning && identical(top, _spinPage)) {
    _spinSteps++;
    if (_spinSteps > 10) {
      fault(step, 'loading forever', '${top.settings.name ?? top.runtimeType}');
    }
  } else {
    _spinPage = spinning ? top : null;
    _spinSteps = 0;
  }
  // No way out: a page above Home that back does not close and that has
  // nothing to tap.
  if (pages.length > 1 && top.popDisposition == RoutePopDisposition.doNotPop) {
    final tappable = find
        .byWidgetPredicate(
          (w) =>
              w is InkWell ||
              w is ButtonStyleButton ||
              w is IconButton ||
              (w is GestureDetector && w.onTap != null),
        )
        .hitTestable()
        .evaluate()
        .length;
    if (tappable == 0) {
      fault(step, 'no way out', '${top.settings.name ?? top.runtimeType}');
    }
  }
  // Double page: the same page widget type open twice on the stack.
  final names = <String>[];
  for (final r in pages) {
    final c = r.subtreeContext;
    if (c == null) continue;
    // The page's own widget: what a MaterialPageRoute builds.
    // A PageRouteBuilder (RightToLeftTransition and the like) holds many
    // different pages: what it builds names the page, not its own type.
    final Widget? built = r is MaterialPageRoute
        ? r.builder(c)
        : r is PageRouteBuilder && r.animation != null
        ? r.pageBuilder(c, r.animation!, r.secondaryAnimation!)
        : null;
    // Since dm4-design d0f10799 a slide-in page is DriverPageTop(child: page):
    // its child names the page, or every two slide-in pages read as one.
    final page = built is DriverPageTop ? built.child : built;
    final String name = (page ?? r).runtimeType.toString();
    names.add(name);
  }
  for (var i = 1; i < names.length; i++) {
    if (names[i] == names[i - 1]) {
      fault(step, 'double page', '${names[i]} twice: $names');
    }
  }
}

/// A step of the real work (online, accept, arrived, slide, finish, Done),
/// so the hand reaches offers, rides in a row, cash and finish.
Future<String> _guided(WidgetTester tester, Random rnd) async {
  const keys = <String>[
    'trip-radar-touch-target',
    'home-radar-exclusive',
    'active-ride-arrived-button',
    'active-ride-primary-action',
    'finish-soon-finish',
  ];
  for (final k in keys) {
    final f = find.byKey(ValueKey<String>(k)).hitTestable();
    if (f.evaluate().isEmpty) continue;
    if (k == 'active-ride-primary-action') {
      await holdRideButton(tester, f.first);
    } else if (k == 'trip-radar-touch-target') {
      final r = tester.getRect(f.first);
      await tester.tapAt(Offset(r.center.dx, r.top + 12));
    } else {
      await tester.tap(f.first, warnIfMissed: false);
    }
    return 'guided $k';
  }
  for (final t in <String>['Done', 'Accept', 'OK', 'Got it', 'Close']) {
    final f = find.text(t).hitTestable();
    if (f.evaluate().isNotEmpty) {
      await tester.tap(f.first, warnIfMissed: false);
      return 'guided "$t"';
    }
  }
  return _tapSomething(tester, rnd);
}

Future<String> _tapSomething(WidgetTester tester, Random rnd) async {
  final targets = find
      .byWidgetPredicate(
        (w) =>
            w is InkWell ||
            w is ButtonStyleButton ||
            w is IconButton ||
            (w is GestureDetector && w.onTap != null) ||
            w is ListTile ||
            w is Switch,
      )
      .hitTestable();
  final list = targets.evaluate().toList();
  if (list.isEmpty) return 'tap: nothing to tap';
  final e = list[rnd.nextInt(list.length)];
  final f = find.byElementPredicate((x) => identical(x, e));
  final label = _labelOf(e);
  try {
    await tester.tap(f, warnIfMissed: false);
  } catch (_) {
    return 'tap $label (gone)';
  }
  return 'tap $label';
}

Future<String> _dragSomething(WidgetTester tester, Random rnd) async {
  const size = Size(390, 844);
  final from = Offset(
    20 + rnd.nextDouble() * (size.width - 40),
    80 + rnd.nextDouble() * (size.height - 160),
  );
  final by = Offset(
    (rnd.nextDouble() - 0.5) * 360,
    (rnd.nextDouble() - 0.5) * 600,
  );
  await tester.dragFrom(from, by);
  return 'drag ${from.dx.round()},${from.dy.round()} by ${by.dx.round()},${by.dy.round()}';
}

String _labelOf(Element e) {
  String? text;
  void visit(Element x) {
    if (text != null) return;
    final w = x.widget;
    if (w is Text) text = w.data ?? w.textSpan?.toPlainText();
    if (w is Icon) text = 'icon ${w.icon?.codePoint.toRadixString(16)}';
    x.visitChildElements(visit);
  }

  visit(e);
  final key = e.widget.key;
  return '${e.widget.runtimeType}${key != null ? ' $key' : ''}'
      '${text != null ? ' "$text"' : ''}';
}
