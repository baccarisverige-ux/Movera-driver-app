import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/constants/appcolors.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page_style.dart';

import 'contrast_harness.dart';

/// Dark mode S1: the tokens by meaning. Light = today exactly; dark reads
/// (4.5:1); the safety reds are fixed.
void main() {
  const l = MoveraTokens.light;
  const d = MoveraTokens.dark;

  test('LIGHT is today exactly (MoveraPageColors, white bands)', () {
    expect(l.surface, MoveraPageColors.body);
    expect(l.surfaceRaised, const Color(0xFFFFFFFF));
    expect(l.text, MoveraPageColors.ink);
    expect(l.textSecond, MoveraPageColors.second);
    expect(l.textMuted, MoveraPageColors.off);
    expect(l.label, MoveraPageColors.label);
    expect(l.notice, MoveraPageColors.notice);
    expect(l.line, MoveraPageColors.separator);
    expect(l.headerLine, MoveraPageColors.headerLine);
    expect(l.bandLine, MoveraPageColors.bandLine);
    expect(l.thinLine, MoveraPageColors.thinLine);
    expect(l.icon, MoveraPageColors.icon);
    expect(l.thinIcon, MoveraPageColors.thinIcon);
    expect(l.chevron, MoveraPageColors.chevron);
    expect(l.brand, MoveraPageColors.blue);
    expect(l.brandText, MoveraPageColors.blueText);
    expect(l.danger, MoveraPageColors.red);
    expect(l.dangerButton, MoveraPageColors.redButton);
    expect(l.moneyPlus, MoveraPageColors.green);
    expect(l.moneyMinus, MoveraPageColors.red);
    expect(l.warning, MoveraPageColors.amber);
    expect(l.whiteButtonLine, MoveraPageColors.whiteButtonLine);
    expect(l.greyButton, MoveraPageColors.greyButton);
    expect(l.greyButtonIcon, MoveraPageColors.greyButtonIcon);
    expect(l.switchOff, MoveraPageColors.switchOff);
    expect(l.track, MoveraPageColors.track);
  });

  test('the light theme is the old theme plus the light tokens', () {
    final theme = moveraLightTheme();
    expect(theme.brightness, Brightness.light);
    expect(theme.useMaterial3, true);
    expect(theme.scaffoldBackgroundColor, AppColor.bg);
    expect(theme.extension<MoveraTokens>(), same(l));
    final dark = moveraDarkTheme();
    expect(dark.brightness, Brightness.dark);
    expect(dark.extension<MoveraTokens>(), same(d));
    expect(dark.scaffoldBackgroundColor, d.surface);
  });

  test('every dark text token reads on both dark grounds (4.5:1)', () {
    final texts = {
      'text': d.text,
      'textSecond': d.textSecond,
      'textMuted': d.textMuted,
      'label': d.label,
      'notice': d.notice,
      'brandText': d.brandText,
      'danger': d.danger,
      'moneyPlus': d.moneyPlus,
      'moneyMinus': d.moneyMinus,
      'warning': d.warning,
    };
    for (final ground in {
      'surface': d.surface,
      'raised': d.surfaceRaised,
    }.entries) {
      for (final t in texts.entries) {
        expect(
          contrastRatio(t.value, ground.value),
          greaterThanOrEqualTo(minimumContrast),
          reason: '${t.key} on ${ground.key}',
        );
      }
    }
    expect(contrastRatio(d.text, d.greyButton), greaterThanOrEqualTo(4.5));
    expect(
      contrastRatio(d.greyButtonIcon, d.greyButton),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastRatio(d.onDangerButton, d.dangerButton),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('SAFETY: the red buttons and the safety reds are fixed', () {
    // The same in both modes.
    expect(d.dangerButton, l.dangerButton);
    expect(d.onDangerButton, l.onDangerButton);
    expect(MoveraSafetyColors.call112, l.dangerButton);
    expect(MoveraSafetyColors.call112, const Color(0xFFD93A30));
    expect(MoveraSafetyColors.onCall112, const Color(0xFFFFFFFF));
    // Still today's values in the code that draws them.
    String read(String path) => File(path).readAsStringSync();
    expect(
      read('lib/widgets/movera_page_controls.dart'),
      contains('MoveraButtonKind.red => MoveraPageColors.redButton'),
    );
    expect(
      read('lib/presentation/driver/safety toolkits/safety_toolkits.dart'),
      contains('_red = Color(0xFFCB424B)'),
    );
    expect(MoveraSafetyColors.sos, const Color(0xFFCB424B));
    expect(
      read('lib/presentation/driver/accept ride/ride_check_card.dart'),
      contains('red = Color(0xFFE5372A)'),
    );
    expect(MoveraSafetyColors.rideCheck, const Color(0xFFE5372A));
  });

  testWidgets('a card drawn with the tokens reads in dark (pumped)', (t) async {
    Widget card(BuildContext context) {
      final k = MoveraTokens.of(context);
      Text line(String s, Color c) => Text(s, style: TextStyle(color: c));
      return ColoredBox(
        color: k.surface,
        child: Center(
          child: Container(
            color: k.surfaceRaised,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                line('Online', k.text),
                line('3 min away', k.textSecond),
                line('Off', k.textMuted),
                line('Section', k.label),
                line('Notice', k.notice),
                line('Change', k.brandText),
                line('Cancel', k.danger),
                line('+120 kr', k.moneyPlus),
                line('-30 kr', k.moneyMinus),
                line('Low battery', k.warning),
              ],
            ),
          ),
        ),
      );
    }

    final issues = await contrastIssuesIn(
      t,
      card,
      mode: ThemeMode.dark,
      light: moveraLightTheme(),
      dark: moveraDarkTheme(),
    );
    expect(issues, isEmpty, reason: issues.join('\n'));
    // In light the same card shows today's colours (the light theme's
    // tokens), whatever their contrast today.
    await contrastIssuesIn(
      t,
      card,
      mode: ThemeMode.light,
      light: moveraLightTheme(),
      dark: moveraDarkTheme(),
    );
    expect(
      MoveraTokens.of(t.element(find.text('Online'))).text,
      MoveraPageColors.ink,
    );
  });

  test('lerp and copyWith keep every token', () {
    expect(l.lerp(d, 0).text, l.text);
    expect(l.lerp(d, 1).text, d.text);
    expect(l.copyWith(text: d.text).text, d.text);
    expect(l.copyWith().surface, l.surface);
  });
}
