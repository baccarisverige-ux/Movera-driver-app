import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';

/// "Min profil" design A (owner 2026-11-29 chose "A"; mockups in Rules
/// plan/screens-2026-11-29/driver-min-profil/mockup/): black chips with a
/// check, the "{n} of 6" counter, black switches and button, Solar
/// compliment tiles; the preview shows the driver's real photo, no
/// gradient, no gold ring and a black verified badge.
class _Fake implements PublicProfileApi {
  _Fake(this.state);
  OwnPublicProfile state;

  @override
  Future<OwnPublicProfile> read() async => state;

  @override
  Future<OwnPublicProfile> save({
    List<String>? languages,
    bool? showCity,
    bool? showYears,
  }) async => state;
}

const _preview = PublicProfilePreview(
  firstName: 'Hassan',
  verified: true,
  languages: ['sv', 'en', 'ar'],
  city: 'Stockholm län',
  sinceMonth: '2026-11',
  tripCount: 25,
  compliments: [ProfileCompliment('good_music', 1)],
);

const _own = OwnPublicProfile(
  languages: ['sv', 'en', 'ar'],
  showCity: true,
  showYears: true,
  profileOn: true,
  reviewsOn: true,
  preview: _preview,
  compliments: [ProfileCompliment('good_music', 1)],
  reviews: [],
);

/// A 1x1 PNG (the placeholder photo).
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

Widget _sheet({Uint8List? photo}) => MaterialApp(
  home: Scaffold(
    body: DriverProfilePreviewSheet(preview: _preview, photo: photo),
  ),
);

void main() {
  testWidgets('preview shows the driver photo when there is one', (
    tester,
  ) async {
    await tester.pumpWidget(_sheet(photo: _png));
    await tester.pump();
    final photo = find.byKey(const ValueKey('mpp-photo'));
    expect(photo, findsOneWidget);
    expect(
      find.descendant(of: photo, matching: find.byType(Image)),
      findsOneWidget,
    );
    expect(find.text('H'), findsNothing, reason: 'no initials when a photo');
  });

  testWidgets('preview: no gradient, no gold ring, black verified badge', (
    tester,
  ) async {
    await tester.pumpWidget(_sheet());
    await tester.pump();
    final boxes = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>();
    expect(boxes.where((d) => d.gradient != null), isEmpty);
    expect(
      boxes.where((d) => d.color == const Color(0xFFC9A227)),
      isEmpty,
      reason: 'no gold ring',
    );
    expect(find.byKey(const ValueKey('solar-verified')), findsOneWidget);
    expect(find.byIcon(Icons.verified_rounded), findsNothing);
    expect(find.byKey(const ValueKey('mpp-stats-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('solar-globe')), findsOneWidget);
    expect(find.byKey(const ValueKey('solar-pin')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('mpp-compliment-good_music')),
      findsOneWidget,
    );
    // The rider's format: the month by name in every language.
    expect(find.text('Movera driver since November 2026'), findsOneWidget);
  });

  testWidgets('chips: selected black with check, the counter "3 of 6"', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: MyPublicProfileScreen(api: _Fake(_own))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mpp-lang-count')), findsOneWidget);
    expect(find.text('3 of 6'), findsOneWidget);
    final on = tester.widget<FilterChip>(
      find.byKey(const ValueKey('mpp-lang-sv')),
    );
    expect(on.selectedColor, const Color(0xFF111111));
    expect(on.showCheckmark, isFalse);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mpp-lang-sv')),
        matching: find.byKey(const ValueKey('solar-check')),
      ),
      findsOneWidget,
    );
    final off = tester.widget<FilterChip>(
      find.byKey(const ValueKey('mpp-lang-de')),
    );
    expect(off.backgroundColor, Colors.white);
    expect(
      (off.side!).color,
      const Color(0xFFDADADA),
      reason: 'thin grey border',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mpp-lang-de')),
        matching: find.byKey(const ValueKey('solar-check')),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('mpp-compliment-tile-good_music')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('solar-music')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('mpp-view-as-rider')),
      200,
    );
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('mpp-view-as-rider')),
    );
    expect(button.style!.backgroundColor!.resolve({}), const Color(0xFF111111));
  });
}
