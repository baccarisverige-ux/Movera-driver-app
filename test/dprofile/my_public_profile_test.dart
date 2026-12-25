import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';
import 'package:movera/widgets/movera_page.dart';

/// v0.18.155 driver profile (owner 2026-11-20 "Now build all";
/// contract.json#driverProfile.apps.driver): Min profil lets the driver
/// pick languages, hide the city and years, see compliments and reviews,
/// and open "View as rider". The emoji are the phone's own (Text).
class _Fake implements PublicProfileApi {
  _Fake(this.state);
  OwnPublicProfile state;

  /// Held: an answer that takes its time. [refuse]: it is not saved.
  Completer<void>? held;
  bool refuse = false;
  final saves = <Map<String, Object?>>[];

  @override
  Future<OwnPublicProfile> read() async => state;

  @override
  Future<OwnPublicProfile> save({
    List<String>? languages,
    bool? showCity,
    bool? showYears,
  }) async {
    saves.add({
      'languages': languages,
      'showCity': showCity,
      'showYears': showYears,
    });
    final answer = held;
    if (answer != null) await answer.future;
    if (refuse) throw StateError('not saved');
    state = OwnPublicProfile(
      languages: languages ?? state.languages,
      showCity: showCity ?? state.showCity,
      showYears: showYears ?? state.showYears,
      profileOn: true,
      reviewsOn: true,
      preview: PublicProfilePreview(
        firstName: 'Ali',
        languages: languages ?? state.languages,
        city: (showCity ?? state.showCity) ? 'Stockholm' : null,
        tripCount: 1284,
        rating: 4.9,
      ),
      compliments: state.compliments,
      reviews: state.reviews,
    );
    return state;
  }
}

OwnPublicProfile _start() => const OwnPublicProfile(
  languages: ['sv'],
  showCity: true,
  showYears: true,
  profileOn: true,
  reviewsOn: true,
  preview: PublicProfilePreview(
    firstName: 'Ali',
    verified: true,
    languages: ['sv'],
    city: 'Stockholm',
    sinceMonth: '2023-03',
    years: 3,
    tripCount: 1284,
    rating: 4.9,
  ),
  compliments: [
    ProfileCompliment('great_service', 42),
    ProfileCompliment('clean_car', 31),
  ],
  reviews: [
    ProfileReview(
      text: 'Punktlig.',
      name: 'Sara',
      month: '2026-11',
      status: 'approved',
    ),
    ProfileReview(text: 'Trevlig.', month: '2026-11', status: 'pending'),
  ],
);

void main() {
  // The new design (wmyp1): bold Solar icons over the counts.
  testWidgets('compliments as Solar icon tiles, reviews with their status', (
    tester,
  ) async {
    final api = _Fake(_start());
    await tester.pumpWidget(MaterialApp(home: MyPublicProfileScreen(api: api)));
    await tester.pumpAndSettle();
    Finder icon(MoveraIcon icon) =>
        find.byWidgetPredicate((w) => w is MoveraPageIcon && w.icon == icon);
    expect(icon(MoveraIcon.star), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(icon(MoveraIcon.stars), findsOneWidget);
    expect(
      find.byType(Image),
      findsNothing,
      reason: 'no image files for the icons',
    );
    await tester.scrollUntilVisible(find.text('“Trevlig.”'), 200);
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('Anonymous · November 2026'), findsOneWidget);
  });

  testWidgets(
    'languages and Show my city are saved; View as rider shows the result',
    (tester) async {
      final api = _Fake(_start());
      await tester.pumpWidget(
        MaterialApp(home: MyPublicProfileScreen(api: api)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      expect(api.saves.last['languages'], ['sv', 'ar']);
      await tester.tap(find.byKey(const ValueKey('mpp-show-city')));
      await tester.pumpAndSettle();
      expect(api.saves.last['showCity'], false);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('mpp-view-as-rider')),
        200,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('mpp-view-as-rider')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mpp-view-as-rider')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mpp-preview')), findsOneWidget);
      expect(find.textContaining('Stockholm'), findsNothing);
      expect(find.textContaining('Svenska, العربية'), findsOneWidget);
    },
  );

  // Double check of build 101, no 4: a touch made while the one before it
  // was being saved did nothing.
  group('touches while it saves', () {
    bool city(WidgetTester t) => t
        .widget<MoveraSwitchRow>(
          find.ancestor(
            of: find.byKey(const ValueKey('mpp-show-city')),
            matching: find.byType(MoveraSwitchRow),
          ),
        )
        .value;
    bool picked(WidgetTester t, String code) => t
        .widget<MoveraChoiceChip>(find.byKey(ValueKey('mpp-lang-$code')))
        .selected;

    testWidgets('are shown at once and all saved, in one go', (tester) async {
      final api = _Fake(_start())..held = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(home: MyPublicProfileScreen(api: api)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mpp-lang-en')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('mpp-lang-ar')));
      await tester.tap(find.byKey(const ValueKey('mpp-show-city')));
      await tester.pump();
      expect(picked(tester, 'en'), isTrue);
      expect(picked(tester, 'ar'), isTrue);
      expect(city(tester), isFalse);
      expect(api.saves, hasLength(1), reason: 'one at a time');

      api.held!.complete();
      api.held = null;
      await tester.pumpAndSettle();
      expect(api.saves, hasLength(2));
      expect(api.saves.last['languages'], ['sv', 'en', 'ar']);
      expect(api.saves.last['showCity'], isFalse);
      expect(api.saves.last['showYears'], isNull, reason: 'not touched');
      expect(picked(tester, 'ar'), isTrue);
      expect(city(tester), isFalse);
    });

    testWidgets('not saved: it says so and shows what the server has', (
      tester,
    ) async {
      final api = _Fake(_start())
        ..held = Completer<void>()
        ..refuse = true;
      await tester.pumpWidget(
        MaterialApp(home: MyPublicProfileScreen(api: api)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mpp-lang-en')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('mpp-show-city')));
      await tester.pump();
      api.held!.complete();
      api.held = null;
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(picked(tester, 'en'), isFalse);
      expect(city(tester), isTrue);
    });
  });

  // Review round 1 (NO-GO e4d78ed8): View as rider shows the milestones and
  // the since month, no "0 Years" tile; at 6 languages the other chips are off.
  testWidgets('preview: milestones, since month, years 0 hidden', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MoveraSheet(
            title: 'My profile',
            child: DriverProfilePreviewSheet(
              preview: PublicProfilePreview(
                firstName: 'Ali',
                sinceMonth: '2026-03',
                years: 0,
                tripCount: 1000,
                milestones: ['trips_1000', 'top_rating'],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Movera driver since March 2026'), findsOneWidget);
    expect(find.text('Years'), findsNothing);
    expect(
      find.byKey(const ValueKey('mpp-milestone-trips_1000')),
      findsOneWidget,
    );
    expect(find.text('Top rating'), findsOneWidget);
  });

  testWidgets('six languages: the chips not picked are off', (tester) async {
    final six = ['sv', 'en', 'ar', 'fr', 'fi', 'es'];
    final s = _start();
    final api = _Fake(
      OwnPublicProfile(
        languages: six,
        showCity: true,
        showYears: true,
        profileOn: true,
        reviewsOn: true,
        preview: s.preview,
        compliments: s.compliments,
        reviews: s.reviews,
      ),
    );
    await tester.pumpWidget(MaterialApp(home: MyPublicProfileScreen(api: api)));
    await tester.pumpAndSettle();
    final de = tester.widget<MoveraChoiceChip>(
      find.byKey(const ValueKey('mpp-lang-de')),
    );
    expect(de.onTap, isNull);
    final sv = tester.widget<MoveraChoiceChip>(
      find.byKey(const ValueKey('mpp-lang-sv')),
    );
    expect(sv.onTap, isNotNull);
    expect(
      find.text('You picked 6. Remove one to pick another.'),
      findsOneWidget,
    );
  });
}
