import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';
import 'package:movera/widgets/movera_page.dart';

/// "My profile" in the new design (approved pictures wmyp1 and wall2 no. 8,
/// 2026-12-24; before: design A of 2026-11-29): blue chips, the "{n} of 6"
/// counter, blue switches and button; the preview shows the driver's real
/// photo, no gradient, no gold ring and a black verified badge.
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
    body: MoveraSheet(
      title: 'My profile',
      child: DriverProfilePreviewSheet(preview: _preview, photo: photo),
    ),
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
    expect(find.text('Svenska, English, العربية'), findsOneWidget);
    expect(find.text('Stockholm län'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('mpp-compliment-good_music')),
      findsOneWidget,
    );
    // The rider's format: the month by name in every language.
    expect(find.text('Movera driver since November 2026'), findsOneWidget);
  });

  testWidgets('chips: selected blue, the counter "3 of 6"', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MyPublicProfileScreen(api: _Fake(_own))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mpp-lang-count')), findsOneWidget);
    expect(find.text('3 of 6'), findsOneWidget);
    bool chosen(String code) => tester
        .widget<MoveraChoiceChip>(find.byKey(ValueKey('mpp-lang-$code')))
        .selected;
    expect(chosen('sv'), isTrue);
    expect(chosen('de'), isFalse);
    Color? ground(String code) => tester
        .widget<FilledButton>(
          find.descendant(
            of: find.byKey(ValueKey('mpp-lang-$code')),
            matching: find.byType(FilledButton),
          ),
        )
        .style!
        .backgroundColor!
        .resolve({});
    expect(ground('sv'), MoveraPageColors.blue);
    expect(ground('de'), MoveraPageColors.body);
    // 44 pt to touch.
    expect(
      tester.getSize(find.byKey(const ValueKey('mpp-lang-de'))).height,
      44,
    );
    expect(
      find.byKey(const ValueKey('mpp-compliment-tile-good_music')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is MoveraPageIcon && w.icon == MoveraIcon.musicNote,
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('mpp-view-as-rider')),
      200,
    );
    final button = tester.widget<MoveraButton>(
      find.byKey(const ValueKey('mpp-view-as-rider')),
    );
    expect(button.kind, MoveraButtonKind.blue);
    expect(button.onTap, isNotNull);
  });
}
