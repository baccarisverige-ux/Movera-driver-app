import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Sound & voice in the new design (approved picture wsnd1; SOUND-VOICE
/// mockup 1 approved 30 Dec): every row works and is shown, saved as the
/// driver's own choice (test/sound_voice/sound_screens_test.dart).
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(t, const SoundAndVoice());
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Sound & voice'), findsOneWidget);
    expect(find.text('Volume'), findsOneWidget);
    expect(find.text('Voice'), findsOneWidget);
    await designShot(t, key, 'wsnd1-built');
  });

  testWidgets('a switch flips and is saved; the volume is saved', (t) async {
    final repo = SettingsRepository();
    await pumpDesignPage(t, SoundAndVoice(repository: repo));
    await t.pump(const Duration(milliseconds: 400));
    final switches = find.byType(MoveraSwitch);
    // Trip voice is a switch too (owner ~19:05 UTC 30 Dec: on / off only).
    expect(switches, findsNWidgets(7));
    final rider = find.ancestor(
      of: find.text('Read rider messages'),
      matching: find.byType(MoveraSwitchRow),
    );
    await t.tap(find.descendant(of: rider, matching: switches));
    await t.pump(const Duration(milliseconds: 400));
    expect((await repo.read('sound'))['readRiderMessages'], isTrue);
    await t.drag(find.byType(Slider), const Offset(-200, 0));
    await t.pump(const Duration(milliseconds: 400));
    // The start is 70 % now (owner Q9); the drag takes it lower.
    expect((await repo.read('sound'))['generalVolume'], lessThan(.35));
  });

  testWidgets('Test alerts and Test voice are offered (they work now)', (
    t,
  ) async {
    await pumpDesignPage(t, const SoundAndVoice());
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Test alerts'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Test voice'), 200);
    expect(find.text('Test voice'), findsOneWidget);
  });
}
