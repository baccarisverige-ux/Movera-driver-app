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

  test('G1: LIGHT is today exactly for Home, the menu and the strip', () {
    final today = {
      // Home sheet (HomeSheetLook before G1).
      'success': (l.success, MoveraPageColors.green),
      'textValue': (l.textValue, const Color(0xFF7A818C)),
      'chevronStrong': (l.chevronStrong, const Color(0xFF8A919C)),
      'handleStrong': (l.handleStrong, const Color(0xFFC9CDD5)),
      'dotIdle': (l.dotIdle, const Color(0xFFA9AFB9)),
      'textSoft': (l.textSoft, const Color(0xFF3A3D44)),
      'sheetHandle': (l.sheetHandle, const Color(0xFFD9DCE3)),
      // Side menu.
      'textStatus': (l.textStatus, const Color(0xFF70757F)),
      'avatar': (l.avatar, const Color(0xFF3E5A7E)),
      'indicator': (l.indicator, const Color(0xFF3E5A7E)),
      'badge': (l.badge, const Color(0xFFE5453A)),
      'onBrand': (l.onBrand, const Color(0xFFFFFFFF)),
      // Online strip: black with white words in BOTH modes.
      'strip': (l.strip, const Color(0xFF000000)),
      'onStrip': (l.onStrip, const Color(0xFFFFFFFF)),
      'onlineDot': (l.onlineDot, const Color(0xFF2FBF5B)),
      // Home bar, quick pages, reason card, details sheet.
      'barIcon': (l.barIcon, const Color(0xFF16171A)),
      'iconStrong': (l.iconStrong, const Color(0xFF354047)),
      'alertIcon': (l.alertIcon, const Color(0xFF16895B)),
      'pill': (l.pill, const Color(0xFFF1F3F4)),
      'alertPill': (l.alertPill, const Color(0xFFE9F7F1)),
      'tile': (l.tile, const Color(0xFFF1F2F6)),
      'textBlack': (l.textBlack, const Color(0xFF000000)),
      'textCard': (l.textCard, const Color(0xFF1D2427)),
      'textInk': (l.textInk, const Color(0xFF121619)),
      'textSub': (l.textSub, const Color(0xFF80888E)),
      'closeIcon': (l.closeIcon, const Color(0xFF7D898F)),
      'reasonProblem': (l.reasonProblem, const Color(0xFFD03A2B)),
      'reasonWarning': (l.reasonWarning, const Color(0xFFE08A00)),
      'reasonInfo': (l.reasonInfo, const Color(0xFF237F9B)),
      'sheetEdge': (l.sheetEdge, const Color(0xFFC8CED7)),
    };
    for (final e in today.entries) {
      expect(e.value.$1, e.value.$2, reason: e.key);
    }
    expect(d.strip, l.strip);
    expect(d.onStrip, l.onStrip);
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
      // G1.
      'success': d.success,
      'textSoft': d.textSoft,
      'textStatus': d.textStatus,
      'textValue': d.textValue,
      'textBlack': d.textBlack,
      'textCard': d.textCard,
      'textInk': d.textInk,
      'textSub': d.textSub,
      'reasonProblem': d.reasonProblem,
      'reasonWarning': d.reasonWarning,
      'reasonInfo': d.reasonInfo,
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
      contains('MoveraButtonKind.red => MoveraSafetyColors.call112'),
    );
    // The page buttons draw the red with its fixed white words (G1).
    expect(
      read('lib/widgets/movera_page_controls.dart'),
      contains('MoveraSafetyColors.onCall112'),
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

  test('lerp snaps at the middle; copyWith keeps every token', () {
    expect(l.lerp(d, 0), same(l));
    expect(l.lerp(d, .49), same(l));
    expect(l.lerp(d, .5), same(d));
    expect(l.lerp(d, 1), same(d));
    expect(l.lerp(null, 1), same(l));
    expect(l.copyWith(text: d.text).text, d.text);
    expect(l.copyWith().surface, l.surface);
  });
}
