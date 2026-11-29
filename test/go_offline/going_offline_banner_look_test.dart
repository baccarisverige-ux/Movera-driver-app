// Owner design 2026-11-29 (Rules plan/screens-2026-11-28/radar-on-trip/
// banner-simple-sv-fr-en.png): the trip sheet's "Going offline after this
// trip" banner is a thin white box (1 px #E8E8E8, radius 14) with a red power
// icon (#B84F3D), black 14 px w500 text and a black, semibold, underlined
// Undo. No amber, no blue. Same texts (goingOfflineAfterTrip,
// goingOfflineUndo).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/presentation/driver/accept%20ride/going_offline_banner.dart';

void main() {
  tearDown(() => OfflineAfterTrips.pending.value = false);

  testWidgets('banner: white box, red icon, black text, black underlined '
      'Undo; no amber or blue', (tester) async {
    OfflineAfterTrips.pending.value = true;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: GoingOfflineBanner())),
    );
    final box = tester.widget<Container>(
      find.byKey(const ValueKey('trip-bar-going-offline')),
    );
    final deco = box.decoration! as BoxDecoration;
    expect(deco.color, Colors.white);
    expect(deco.borderRadius, BorderRadius.circular(14));
    expect(deco.border, Border.all(color: const Color(0xFFE8E8E8)));

    final icon = tester.widget<Icon>(
      find.byIcon(Icons.power_settings_new_rounded),
    );
    expect(icon.color, const Color(0xFFB84F3D), reason: 'red, as Log out');

    final label = tester.widget<Text>(find.text(tr.goingOfflineAfterTrip));
    expect(label.style!.color, const Color(0xFF000000));
    expect(label.style!.fontSize, 14);
    expect(label.style!.fontWeight, FontWeight.w500);

    final undo = tester.widget<Text>(find.text(tr.goingOfflineUndo));
    expect(undo.style!.color, const Color(0xFF000000));
    expect(undo.style!.fontWeight, FontWeight.w600);
    expect(undo.style!.decoration, TextDecoration.underline);

    // No amber or blue anywhere in the banner.
    const banned = [Color(0xFF8A5A00), Color(0xFFFFF4DC)];
    bool bluish(Color c) => c.b > c.r + 0.15 && c.b > c.g + 0.05;
    for (final e
        in find
            .descendant(
              of: find.byType(GoingOfflineBanner),
              matching: find.byWidgetPredicate((_) => true),
            )
            .evaluate()) {
      final w = e.widget;
      final colors = <Color?>[
        if (w is Text) w.style?.color,
        if (w is Icon) w.color,
        if (w is Container && w.decoration is BoxDecoration)
          (w.decoration! as BoxDecoration).color,
      ];
      for (final c in colors.whereType<Color>()) {
        expect(banned.contains(c), isFalse, reason: 'no amber: $c');
        expect(bluish(c), isFalse, reason: 'no blue: $c');
      }
    }
    final button = tester.widget<TextButton>(find.byType(TextButton));
    final fg = button.style!.foregroundColor!.resolve({});
    expect(fg, const Color(0xFF000000), reason: 'Undo not in accent blue');
  });
}
