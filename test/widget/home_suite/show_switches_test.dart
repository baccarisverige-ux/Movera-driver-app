import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/analytics/analytics.dart';
import 'package:movera/presentation/driver/profile/profile_look.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';

import '../../design/design_pages_harness.dart';
import '_helpers.dart';

/// Admin › Settings › Features: Show rating, Show acceptance and Show
/// cancellation (`DriverAppConfig.features.showRating`, `showAcceptance`,
/// `showCancellation`). Each one alone hides its own number, in every place
/// that shows it; one that is not sent follows `features.performance`.
///
/// Pictures are written when DESIGN_SHOTS is set to a folder.
typedef _Case = ({
  String name,
  Map<String, Object?>? features,
  bool rating,
  bool acceptance,
  bool cancellation,
});

const List<_Case> _cases = [
  (
    name: 'all on',
    features: {
      'performance': true,
      'showRating': true,
      'showAcceptance': true,
      'showCancellation': true,
    },
    rating: true,
    acceptance: true,
    cancellation: true,
  ),
  (
    name: 'rating off',
    features: {
      'performance': true,
      'showRating': false,
      'showAcceptance': true,
      'showCancellation': true,
    },
    rating: false,
    acceptance: true,
    cancellation: true,
  ),
  (
    name: 'acceptance off',
    features: {
      'performance': true,
      'showRating': true,
      'showAcceptance': false,
      'showCancellation': true,
    },
    rating: true,
    acceptance: false,
    cancellation: true,
  ),
  (
    name: 'cancellation off',
    features: {
      'performance': true,
      'showRating': true,
      'showAcceptance': true,
      'showCancellation': false,
    },
    rating: true,
    acceptance: true,
    cancellation: false,
  ),
  (
    name: 'only rating on',
    features: {
      'performance': true,
      'showRating': true,
      'showAcceptance': false,
      'showCancellation': false,
    },
    rating: true,
    acceptance: false,
    cancellation: false,
  ),
  (
    name: 'all off',
    features: {
      'performance': false,
      'showRating': false,
      'showAcceptance': false,
      'showCancellation': false,
    },
    rating: false,
    acceptance: false,
    cancellation: false,
  ),
  (
    name: 'one sent, the others follow performance',
    features: {'performance': true, 'showAcceptance': false},
    rating: true,
    acceptance: false,
    cancellation: true,
  ),
  (
    name: 'none sent, performance on',
    features: {'performance': true},
    rating: true,
    acceptance: true,
    cancellation: true,
  ),
  (
    name: 'none sent, performance off',
    features: {'performance': false},
    rating: false,
    acceptance: false,
    cancellation: false,
  ),
  (
    name: 'no features at all',
    features: null,
    rating: true,
    acceptance: true,
    cancellation: true,
  ),
  (
    name: 'odd values count as not sent',
    features: {
      'performance': true,
      'showRating': 'no',
      'showAcceptance': 0,
      'showCancellation': null,
    },
    rating: true,
    acceptance: true,
    cancellation: true,
  ),
];

void _apply(Map<String, Object?>? features) =>
    DriverAppConfig.fromJson({'features': ?features}).apply();

/// A live driver with his three numbers.
void _driver() {
  DriverPerformanceConfig.liveBuild = true;
  DriverPerformanceConfig.live.value = DriverPerformanceConfig.fromServer({
    'rating': 4.62,
    'acceptancePct': 81,
    'cancellationPct': 3,
  });
}

/// Also the words drawn as rich text ([KeepWordsText]).
Finder _words(String text) => find.text(text, findRichText: true);

Matcher _shown(bool on) => on ? findsWidgets : findsNothing;

Widget _menu(Widget menu, DriverSessionController session) =>
    DriverRuntimeScope(
      session: session,
      homeBuilder: () => const SizedBox(),
      child: Scaffold(body: menu),
    );

/// Analytics on a page long enough for the demo's areas and his numbers.
Future<GlobalKey> _analytics(WidgetTester t, [Key? page]) async {
  final key = await pumpDesignPage(t, Analytics(key: page));
  t.view.physicalSize = const Size(393, 1500);
  await t.pump();
  return key;
}

void main() {
  registerCommonSetUp();
  setUpAll(loadDesignFonts);
  tearDown(() {
    _apply(null);
    DriverPerformanceConfig.live.value = null;
    DriverPerformanceConfig.liveBuild = false;
  });

  for (final c in _cases) {
    final shot = c.name.replaceAll(RegExp('[^a-z]+'), '-');

    group(c.name, () {
      testWidgets('Analytics: the numbers and the two rows', (t) async {
        _driver();
        _apply(c.features);
        final key = await _analytics(t);
        expect(_words('Rating'), _shown(c.rating));
        expect(_words('4.62'), _shown(c.rating));
        expect(_words('81%'), _shown(c.acceptance));
        expect(_words('Acceptance rate'), _shown(c.acceptance));
        expect(_words('3%'), _shown(c.cancellation));
        expect(_words('Cancellation rate'), _shown(c.cancellation));
        // No heading over nothing.
        expect(
          find.textContaining('Your performance'),
          _shown(c.rating || c.acceptance || c.cancellation),
        );
        await designShot(t, key, 'show-$shot-analytics');
      });

      testWidgets('Home: the Performance row and its sheet', (t) async {
        addTearDown(() => t.binding.setSurfaceSize(null));
        _apply(c.features);
        await pumpHome(t, const Size(390, 844));
        await openPanel(t);
        final row = find.byKey(const ValueKey('home-sheet-performance'));
        final any = c.rating || c.acceptance || c.cancellation;
        expect(row, any ? findsOneWidget : findsNothing);
        if (!any) return;
        await t.tap(row);
        await advanceAnimation(t, const Duration(milliseconds: 420));
        expect(_words('Rating'), _shown(c.rating));
        expect(_words('Acceptance'), _shown(c.acceptance));
        expect(_words('Cancellation'), _shown(c.cancellation));
      });

      // Its star has one test of its own, at the end.
      if (c.name == 'none sent, performance off') return;

      for (final (name, menu) in const [
        ('side menu', DriverSideMenu()),
        ('kept old menu', DriverSideMenuV1()),
      ]) {
        testWidgets('$name: the star', (t) async {
          _driver();
          _apply(c.features);
          final session = DriverSessionController();
          addTearDown(session.dispose);
          final key = await pumpDesignPage(t, _menu(menu, session));
          expect(_words('4.62'), _shown(c.rating));
          expect(_words('New driver'), findsNothing);
          expect(
            find.byKey(const ValueKey('menu-account-state')),
            findsOneWidget,
          );
          if (menu is DriverSideMenu) {
            // Active · Online: one dot less without the rating.
            expect(_words(' · '), findsNWidgets(c.rating ? 2 : 1));
            expect(_words('★ '), _shown(c.rating));
          } else {
            expect(find.byIcon(Icons.star_rounded), _shown(c.rating));
          }
          await designShot(t, key, 'show-$shot-${name.replaceAll(' ', '-')}');
        });
      }

      testWidgets('Profile: the star', (t) async {
        _driver();
        _apply(c.features);
        final key = await pumpDesignPage(
          t,
          const Scaffold(
            body: SafeArea(
              child: ProfileCard(
                photo: null,
                initialsName: 'Movera Driver',
                name: 'Movera Driver',
                status: 'Active',
                active: true,
              ),
            ),
          ),
        );
        expect(
          find.byKey(const ValueKey('profile-header-rating')),
          _shown(c.rating),
        );
        expect(
          find.byKey(const ValueKey('profile-header-status')),
          findsOneWidget,
        );
        await designShot(t, key, 'show-$shot-profile');
      });
    });
  }

  testWidgets('switched on again: the number is back', (t) async {
    _driver();
    _apply({'showAcceptance': false});
    await _analytics(t);
    expect(_words('Acceptance rate'), findsNothing);
    _apply({'showAcceptance': true});
    await _analytics(t, const ValueKey('again'));
    expect(_words('Acceptance rate'), findsOneWidget);
  });

  // Fable 1, 26 December 2026: as the admin page reads such a zone. One
  // test, so that it is easy to turn if the owner decides otherwise.
  testWidgets('no switch sent and performance off: the star goes too', (
    t,
  ) async {
    _driver();
    _apply({'performance': false});
    final session = DriverSessionController();
    addTearDown(session.dispose);
    for (final page in [
      _menu(const DriverSideMenu(), session),
      _menu(const DriverSideMenuV1(), session),
      const Scaffold(
        body: ProfileCard(
          photo: null,
          initialsName: 'Movera Driver',
          name: 'Movera Driver',
          status: 'Active',
          active: true,
        ),
      ),
    ]) {
      await pumpDesignPage(t, page);
      expect(find.textContaining('4.62', findRichText: true), findsNothing);
      expect(_words('New driver'), findsNothing);
      expect(_words('Active'), findsOneWidget);
    }
  });
}
