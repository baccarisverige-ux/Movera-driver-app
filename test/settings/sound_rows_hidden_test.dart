import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';

/// Sound & voice: the two switches and the two buttons that do nothing yet
/// are not on the page; what was stored for them stays.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> saved(Map<String, dynamic> values) =>
      SettingsRepository().save('sound', values);

  testWidgets('does not show the rows that did nothing', (t) async {
    await pumpDesignPage(t, const SoundAndVoice());
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(tr.generalVolume), findsOneWidget);
    expect(find.text(tr.readRiderMessages), findsOneWidget);
    for (final gone in [
      tr.voiceNavigation,
      tr.spokenTurnsWhileYouDrive,
      tr.alwaysPlayTripRequests,
      tr.playsEvenWhenPhoneIsSilent,
      tr.testAlerts,
      tr.testVoice,
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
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
    await t.tap(find.byType(MoveraSwitch).last);
    await t.pump(const Duration(milliseconds: 400));
    expect(await SettingsRepository().read('sound'), {
      'generalVolume': .8,
      'alwaysPlayRequests': false,
      'voiceNavigation': false,
      'readRiderMessages': true,
    });
  });
}
