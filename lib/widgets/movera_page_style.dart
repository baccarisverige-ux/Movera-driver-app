import 'package:flutter/material.dart';

/// The colours of the driver pages (see movera_page.dart).
abstract final class MoveraPageColors {
  static const body = Color(0xFFF1F2F7);
  static const headerLine = Color(0xFFE3E5EA);
  static const bandLine = Color(0xFFE1E3E8);
  static const separator = Color(0xFFE4E6EB);

  /// The lines of a white page without bands (My bank).
  static const thinLine = Color(0xFFE6E8ED);

  static const ink = Color(0xFF1B1C20);
  static const second = Color(0xFF777C86);
  static const label = Color(0xFF5B5F68);
  static const notice = Color(0xFF54575E);
  static const off = Color(0xFF8A8F99);

  static const icon = Color(0xFF8E939C);
  static const thinIcon = Color(0xFF35383F);
  static const chevron = Color(0xFFB4B8C0);

  /// Buttons, switches and the tick.
  static const blue = Color(0xFF058CFF);
  static const blueText = Color(0xFF0A73E0);
  static const green = Color(0xFF2F8F55);
  static const amber = Color(0xFFB0700B);
  static const red = Color(0xFFC2352A);
  static const redButton = Color(0xFFD93A30);
  static const whiteButtonLine = Color(0xFFDDE0E7);
  static const greyButton = Color(0xFFEFF0F5);
  static const greyButtonIcon = Color(0xFF46586F);
  static const switchOff = Color(0xFFC9CCD3);
  static const track = Color(0xFFDFE2E8);
}

/// The text styles of the driver pages: Inter, sizes from the approved
/// pictures (px / 3.069).
abstract final class MoveraPageText {
  static const family = 'Inter';

  static TextStyle style(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = MoveraPageColors.ink,
    double? line,
    double spacing = 0,
  }) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: line == null ? null : line / size,
    letterSpacing: spacing,
  );

  /// The title of a page and of a bottom sheet.
  static final title = style(
    18.9,
    weight: FontWeight.w500,
    line: 26,
    spacing: -.33,
  );
  static final row = style(
    15.64,
    weight: FontWeight.w500,
    line: 20.2,
    spacing: -.2,
  );
  static final second = style(
    13.03,
    color: MoveraPageColors.second,
    line: 16.94,
  );
  static final value = style(14, color: MoveraPageColors.second);

  /// A few plain sentences inside a band, beside an icon (wpl1).
  static final sentence = style(14.34, line: 20.85);
  static final section = style(
    14,
    weight: FontWeight.w500,
    color: MoveraPageColors.label,
    line: 17,
  );
  static final notice = style(14, color: MoveraPageColors.notice, line: 19.7);
  static final button = style(16.3, weight: FontWeight.w600);

  /// A bigger heading inside a band ("Add bank to get paid").
  static final heading = style(
    17.6,
    weight: FontWeight.w600,
    line: 22.8,
    spacing: -.23,
  );
}

/// Dark mode S1 (owner 2026-12-30): the driver app's colours by MEANING,
/// light and dark, as a ThemeExtension. LIGHT = today's colours exactly
/// (MoveraPageColors above), so nothing looks different in light.
///
/// Every DARK value is a PROPOSAL (Fable 2026-12-30, built from colours the
/// app already uses on its dark parts; the four coloured texts are today's
/// hue made lighter only as far as 4.5:1 on [surfaceRaised] needs). The
/// owner sees the pictures and says "keep it or change it?".
///
/// The names are plain so the rider app can reuse them. Read them with
/// `MoveraTokens.of(context)`. The safety colours are NOT here: they are
/// [MoveraSafetyColors], the same in both modes.
@immutable
class MoveraTokens extends ThemeExtension<MoveraTokens> {
  const MoveraTokens({
    required this.surface,
    required this.surfaceRaised,
    required this.text,
    required this.textSecond,
    required this.textMuted,
    required this.label,
    required this.notice,
    required this.line,
    required this.headerLine,
    required this.bandLine,
    required this.thinLine,
    required this.icon,
    required this.thinIcon,
    required this.chevron,
    required this.brand,
    required this.brandText,
    required this.danger,
    required this.dangerButton,
    required this.onDangerButton,
    required this.moneyPlus,
    required this.moneyMinus,
    required this.warning,
    required this.whiteButtonLine,
    required this.greyButton,
    required this.greyButtonIcon,
    required this.switchOff,
    required this.track,
  });

  /// The page ground (behind bands and cards).
  final Color surface;

  /// Bands, cards, sheets, and cards over the map.
  final Color surfaceRaised;

  /// Main text.
  final Color text;

  /// Second line, values.
  final Color textSecond;

  /// Off and hint text.
  final Color textMuted;

  /// Section labels.
  final Color label;

  /// Notice sentences.
  final Color notice;

  /// Separators.
  final Color line;

  /// The line under a page header.
  final Color headerLine;

  /// The lines of a band.
  final Color bandLine;

  /// The lines of a page without bands.
  final Color thinLine;

  /// Row icons.
  final Color icon;

  /// Strong thin icons.
  final Color thinIcon;

  /// Row chevrons (decoration).
  final Color chevron;

  /// Buttons, switches and the tick (058CFF in both).
  final Color brand;

  /// Blue text (0A73E0 does not reach 4.5:1 on dark).
  final Color brandText;

  /// Danger and error text.
  final Color danger;

  /// A red button: the same in both modes (D93A30).
  final Color dangerButton;

  /// The white text on [dangerButton]: the same in both modes.
  final Color onDangerButton;

  /// Money in (earnings, plus amounts).
  final Color moneyPlus;

  /// Money out (fees, minus amounts); its own token.
  final Color moneyMinus;

  /// Warning text.
  final Color warning;

  /// The line of a white button.
  final Color whiteButtonLine;

  /// The ground of a grey button.
  final Color greyButton;

  /// The icon on a grey button.
  final Color greyButtonIcon;

  /// A switch that is off.
  final Color switchOff;

  /// Progress and slider tracks.
  final Color track;

  static const light = MoveraTokens(
    surface: MoveraPageColors.body,
    surfaceRaised: Color(0xFFFFFFFF),
    text: MoveraPageColors.ink,
    textSecond: MoveraPageColors.second,
    textMuted: MoveraPageColors.off,
    label: MoveraPageColors.label,
    notice: MoveraPageColors.notice,
    line: MoveraPageColors.separator,
    headerLine: MoveraPageColors.headerLine,
    bandLine: MoveraPageColors.bandLine,
    thinLine: MoveraPageColors.thinLine,
    icon: MoveraPageColors.icon,
    thinIcon: MoveraPageColors.thinIcon,
    chevron: MoveraPageColors.chevron,
    brand: MoveraPageColors.blue,
    brandText: MoveraPageColors.blueText,
    danger: MoveraPageColors.red,
    dangerButton: MoveraPageColors.redButton,
    onDangerButton: Color(0xFFFFFFFF),
    moneyPlus: MoveraPageColors.green,
    moneyMinus: MoveraPageColors.red,
    warning: MoveraPageColors.amber,
    whiteButtonLine: MoveraPageColors.whiteButtonLine,
    greyButton: MoveraPageColors.greyButton,
    greyButtonIcon: MoveraPageColors.greyButtonIcon,
    switchOff: MoveraPageColors.switchOff,
    track: MoveraPageColors.track,
  );

  /// PROPOSAL: see the class comment.
  static const dark = MoveraTokens(
    surface: Color(0xFF111518),
    surfaceRaised: Color(0xFF1C242C),
    text: Color(0xFFF1F2F7),
    textSecond: Color(0xFFB4B8C0),
    textMuted: Color(0xFF8E939C),
    label: Color(0xFFB4B8C0),
    notice: Color(0xFFB4B8C0),
    line: Color(0xFF303A3F),
    headerLine: Color(0xFF303A3F),
    bandLine: Color(0xFF303A3F),
    thinLine: Color(0xFF303A3F),
    icon: Color(0xFF8E939C),
    thinIcon: Color(0xFFB4B8C0),
    chevron: Color(0xFF5B5F68),
    brand: MoveraPageColors.blue,
    brandText: Color(0xFF058CFF),
    danger: Color(0xFFDC665D),
    dangerButton: MoveraPageColors.redButton,
    onDangerButton: Color(0xFFFFFFFF),
    moneyPlus: Color(0xFF339C5D),
    moneyMinus: Color(0xFFDC665D),
    warning: Color(0xFFC17B0C),
    whiteButtonLine: Color(0xFF303A3F),
    greyButton: Color(0xFF303A3F),
    greyButtonIcon: Color(0xFFB4B8C0),
    switchOff: Color(0xFF54575E),
    track: Color(0xFF303A3F),
  );

  /// The tokens of the theme around [context] (light when none is set).
  static MoveraTokens of(BuildContext context) =>
      Theme.of(context).extension<MoveraTokens>() ?? light;

  @override
  MoveraTokens copyWith({
    Color? surface,
    Color? surfaceRaised,
    Color? text,
    Color? textSecond,
    Color? textMuted,
    Color? label,
    Color? notice,
    Color? line,
    Color? headerLine,
    Color? bandLine,
    Color? thinLine,
    Color? icon,
    Color? thinIcon,
    Color? chevron,
    Color? brand,
    Color? brandText,
    Color? danger,
    Color? dangerButton,
    Color? onDangerButton,
    Color? moneyPlus,
    Color? moneyMinus,
    Color? warning,
    Color? whiteButtonLine,
    Color? greyButton,
    Color? greyButtonIcon,
    Color? switchOff,
    Color? track,
  }) => MoveraTokens(
    surface: surface ?? this.surface,
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    text: text ?? this.text,
    textSecond: textSecond ?? this.textSecond,
    textMuted: textMuted ?? this.textMuted,
    label: label ?? this.label,
    notice: notice ?? this.notice,
    line: line ?? this.line,
    headerLine: headerLine ?? this.headerLine,
    bandLine: bandLine ?? this.bandLine,
    thinLine: thinLine ?? this.thinLine,
    icon: icon ?? this.icon,
    thinIcon: thinIcon ?? this.thinIcon,
    chevron: chevron ?? this.chevron,
    brand: brand ?? this.brand,
    brandText: brandText ?? this.brandText,
    danger: danger ?? this.danger,
    dangerButton: dangerButton ?? this.dangerButton,
    onDangerButton: onDangerButton ?? this.onDangerButton,
    moneyPlus: moneyPlus ?? this.moneyPlus,
    moneyMinus: moneyMinus ?? this.moneyMinus,
    warning: warning ?? this.warning,
    whiteButtonLine: whiteButtonLine ?? this.whiteButtonLine,
    greyButton: greyButton ?? this.greyButton,
    greyButtonIcon: greyButtonIcon ?? this.greyButtonIcon,
    switchOff: switchOff ?? this.switchOff,
    track: track ?? this.track,
  );

  @override
  MoveraTokens lerp(ThemeExtension<MoveraTokens>? other, double t) {
    if (other is! MoveraTokens) return this;
    return MoveraTokens(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      text: Color.lerp(text, other.text, t)!,
      textSecond: Color.lerp(textSecond, other.textSecond, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      label: Color.lerp(label, other.label, t)!,
      notice: Color.lerp(notice, other.notice, t)!,
      line: Color.lerp(line, other.line, t)!,
      headerLine: Color.lerp(headerLine, other.headerLine, t)!,
      bandLine: Color.lerp(bandLine, other.bandLine, t)!,
      thinLine: Color.lerp(thinLine, other.thinLine, t)!,
      icon: Color.lerp(icon, other.icon, t)!,
      thinIcon: Color.lerp(thinIcon, other.thinIcon, t)!,
      chevron: Color.lerp(chevron, other.chevron, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandText: Color.lerp(brandText, other.brandText, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerButton: Color.lerp(dangerButton, other.dangerButton, t)!,
      onDangerButton: Color.lerp(onDangerButton, other.onDangerButton, t)!,
      moneyPlus: Color.lerp(moneyPlus, other.moneyPlus, t)!,
      moneyMinus: Color.lerp(moneyMinus, other.moneyMinus, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      whiteButtonLine: Color.lerp(whiteButtonLine, other.whiteButtonLine, t)!,
      greyButton: Color.lerp(greyButton, other.greyButton, t)!,
      greyButtonIcon: Color.lerp(greyButtonIcon, other.greyButtonIcon, t)!,
      switchOff: Color.lerp(switchOff, other.switchOff, t)!,
      track: Color.lerp(track, other.track, t)!,
    );
  }
}

/// Dark mode S1: the safety colours, FIXED. The dark theme never changes
/// them (plan: SOS, Call 112, Ride Check keep the same red and size in both
/// modes). Each is today's exact value from the code; test/dark_mode/
/// movera_tokens_test.dart checks they still match it.
abstract final class MoveraSafetyColors {
  /// The red "Call 112" button (MoveraButton.red, movera_page_controls.dart)
  /// and every red page button: MoveraPageColors.redButton.
  static const call112 = MoveraPageColors.redButton;

  /// The white text on [call112].
  static const onCall112 = Color(0xFFFFFFFF);

  /// The "Send SOS" button of the safety sheet (safety_toolkits.dart _red).
  static const sos = Color(0xFFCB424B);

  /// Ride Check's red (ride_check_card.dart RideCheckStyle.red).
  static const rideCheck = Color(0xFFE5372A);
}
