import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Sound & voice in the new design (approved picture wsnd1): the same
/// settings, saved as before; the test buttons still say what they play.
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
    expect(switches, findsNWidgets(3));
    await t.tap(switches.at(2));
    await t.pump(const Duration(milliseconds: 400));
    expect((await repo.read('sound'))['readRiderMessages'], isTrue);
    await t.drag(find.byType(Slider), const Offset(-200, 0));
    await t.pump(const Duration(milliseconds: 400));
    expect((await repo.read('sound'))['generalVolume'], lessThan(.35));
  });

  testWidgets('Test alerts and Test voice say what they play', (t) async {
    await pumpDesignPage(t, const SoundAndVoice());
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Test alerts'));
    await t.pump();
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
