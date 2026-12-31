import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';

/// Sound & voice: the two switches and the two buttons that did nothing
/// were hidden (not built = not shown); SOUND-VOICE built them, so every
/// row is shown now. What was stored before stays.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> saved(Map<String, dynamic> values) =>
      SettingsRepository().save('sound', values);

  testWidgets('shows the rows that work now', (t) async {
    await pumpDesignPage(t, const SoundAndVoice());
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(tr.generalVolume), findsOneWidget);
    expect(find.text(tr.readRiderMessages), findsOneWidget);
    for (final shown in [
      tr.voiceNavigation,
      tr.spokenTurnsWhileYouDrive,
      tr.alwaysPlayTripRequests,
      tr.testAlerts,
      tr.testVoice,
    ]) {
      await t.scrollUntilVisible(find.text(shown), 200);
      expect(find.text(shown), findsOneWidget, reason: shown);
    }
  });

  testWidgets('the stored values of the hidden rows stay', (t) async {
    await saved({
      'generalVolume': .8,
      'alwaysPlayRequests': false,
      'voiceNavigation': false,
      'readRiderMessages': false,
    });
    await pumpDesignPage(t, const SoundAndVoice());
    await t.pump(const Duration(milliseconds: 400));
    final rider = find.ancestor(
      of: find.text(tr.readRiderMessages),
      matching: find.byType(MoveraSwitchRow),
    );
    await t.tap(
      find.descendant(of: rider, matching: find.byType(MoveraSwitch)),
    );
    await t.pump(const Duration(milliseconds: 400));
    final stored = await SettingsRepository().read('sound');
    expect(stored, containsPair('generalVolume', .8));
    expect(stored, containsPair('alwaysPlayRequests', false));
    expect(stored, containsPair('voiceNavigation', false));
    expect(stored, containsPair('readRiderMessages', true));
    // His own choice: this switch. The old saved volume stays stored but
    // is not his choice (CRITICAL C: the start value until he moves it).
    expect(stored['own'], ['readRiderMessages']);
  });
}
