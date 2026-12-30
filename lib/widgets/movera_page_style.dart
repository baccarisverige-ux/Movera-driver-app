import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    required this.textSoft,
    required this.textStatus,
    required this.textValue,
    required this.line,
    required this.headerLine,
    required this.bandLine,
    required this.thinLine,
    required this.icon,
    required this.thinIcon,
    required this.chevron,
    required this.chevronStrong,
    required this.brand,
    required this.brandText,
    required this.onBrand,
    required this.avatar,
    required this.badge,
    required this.indicator,
    required this.strip,
    required this.onStrip,
    required this.onlineDot,
    required this.dotIdle,
    required this.danger,
    required this.dangerButton,
    required this.onDangerButton,
    required this.moneyPlus,
    required this.moneyMinus,
    required this.warning,
    required this.success,
    required this.whiteButtonLine,
    required this.greyButton,
    required this.greyButtonIcon,
    required this.switchOff,
    required this.track,
    required this.sheetHandle,
    required this.handleStrong,
    required this.barIcon,
    required this.iconStrong,
    required this.alertIcon,
    required this.pill,
    required this.alertPill,
    required this.tile,
    required this.textBlack,
    required this.textCard,
    required this.textInk,
    required this.textSub,
    required this.closeIcon,
    required this.reasonProblem,
    required this.reasonWarning,
    required this.reasonInfo,
    required this.sheetEdge,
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

  /// Strong grey text (the label of a value row).
  final Color textSoft;

  /// The menu profile row status line (4.63:1 on white).
  final Color textStatus;

  /// Values at the end of a Home sheet row.
  final Color textValue;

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

  /// The darker chevron of the Home sheet rows.
  final Color chevronStrong;

  /// Buttons, switches and the tick (058CFF in both).
  final Color brand;

  /// Blue text (0A73E0 does not reach 4.5:1 on dark).
  final Color brandText;

  /// White text and thumbs on [brand] (the same in both modes).
  final Color onBrand;

  /// The initials circle (white initials on it); the same in both modes.
  final Color avatar;

  /// The unread count badge (white words); the same in both modes.
  final Color badge;

  /// The chosen page dot.
  final Color indicator;

  /// The black online strip and the black top of a ride: the same in both modes (owner 2026-11-27).
  final Color strip;

  /// White words on [strip]: the same in both modes.
  final Color onStrip;

  /// The green online dot on [strip]: the same in both modes.
  final Color onlineDot;

  /// A grey status dot (paused, idle).
  final Color dotIdle;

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

  /// Good status words ("Approved"); not money.
  final Color success;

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

  /// The handle at the top of a bottom sheet.
  final Color sheetHandle;

  /// The Home sheet handle.
  final Color handleStrong;

  /// The Home bar's two thin icons. Dark: PROPOSAL (text).
  final Color barIcon;

  /// The sheet's quick-action icons. Dark: PROPOSAL (textSoft).
  final Color iconStrong;

  /// A quick-action icon with news. Dark: PROPOSAL (success).
  final Color alertIcon;

  /// The quick-action pill. Dark: PROPOSAL (greyButton).
  final Color pill;

  /// The quick-action pill with news. Dark: PROPOSAL (greyButton).
  final Color alertPill;

  /// The quick pages' tiles. Dark: PROPOSAL (greyButton).
  final Color tile;

  /// The quick pages' black icons and names. Dark: PROPOSAL (text).
  final Color textBlack;

  /// The reason card's sentence. Dark: PROPOSAL (text).
  final Color textCard;

  /// The Home sheet's detail titles. Dark: PROPOSAL (text).
  final Color textInk;

  /// The Home sheet's detail lines. Dark: PROPOSAL (textMuted).
  final Color textSub;

  /// A card's close cross. Dark: PROPOSAL (textMuted).
  final Color closeIcon;

  /// Reason card, problem. Dark: PROPOSAL (danger).
  final Color reasonProblem;

  /// Reason card, warning. Dark: same, 5.8:1.
  final Color reasonWarning;

  /// Reason card, info. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color reasonInfo;

  /// The Home sheet's thin edge over the map. Dark: PROPOSAL (line).
  final Color sheetEdge;

  static const light = MoveraTokens(
    surface: MoveraPageColors.body,
    surfaceRaised: Color(0xFFFFFFFF),
    text: MoveraPageColors.ink,
    textSecond: MoveraPageColors.second,
    textMuted: MoveraPageColors.off,
    label: MoveraPageColors.label,
    notice: MoveraPageColors.notice,
    textSoft: Color(0xFF3A3D44),
    textStatus: Color(0xFF70757F),
    textValue: Color(0xFF7A818C),
    line: MoveraPageColors.separator,
    headerLine: MoveraPageColors.headerLine,
    bandLine: MoveraPageColors.bandLine,
    thinLine: MoveraPageColors.thinLine,
    icon: MoveraPageColors.icon,
    thinIcon: MoveraPageColors.thinIcon,
    chevron: MoveraPageColors.chevron,
    chevronStrong: Color(0xFF8A919C),
    brand: MoveraPageColors.blue,
    brandText: MoveraPageColors.blueText,
    onBrand: Color(0xFFFFFFFF),
    avatar: Color(0xFF3E5A7E),
    badge: Color(0xFFE5453A),
    indicator: Color(0xFF3E5A7E),
    strip: Color(0xFF000000),
    onStrip: Color(0xFFFFFFFF),
    onlineDot: Color(0xFF2FBF5B),
    dotIdle: Color(0xFFA9AFB9),
    danger: MoveraPageColors.red,
    dangerButton: MoveraPageColors.redButton,
    onDangerButton: Color(0xFFFFFFFF),
    moneyPlus: MoveraPageColors.green,
    moneyMinus: MoveraPageColors.red,
    warning: MoveraPageColors.amber,
    success: MoveraPageColors.green,
    whiteButtonLine: MoveraPageColors.whiteButtonLine,
    greyButton: MoveraPageColors.greyButton,
    greyButtonIcon: MoveraPageColors.greyButtonIcon,
    switchOff: MoveraPageColors.switchOff,
    track: MoveraPageColors.track,
    sheetHandle: Color(0xFFD9DCE3),
    handleStrong: Color(0xFFC9CDD5),
    barIcon: Color(0xFF16171A),
    iconStrong: Color(0xFF354047),
    alertIcon: Color(0xFF16895B),
    pill: Color(0xFFF1F3F4),
    alertPill: Color(0xFFE9F7F1),
    tile: Color(0xFFF1F2F6),
    textBlack: Color(0xFF000000),
    textCard: Color(0xFF1D2427),
    textInk: Color(0xFF121619),
    textSub: Color(0xFF80888E),
    closeIcon: Color(0xFF7D898F),
    reasonProblem: Color(0xFFD03A2B),
    reasonWarning: Color(0xFFE08A00),
    reasonInfo: Color(0xFF237F9B),
    sheetEdge: Color(0xFFC8CED7),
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
    textSoft: Color(0xFFC9CCD3),
    textStatus: Color(0xFFB4B8C0),
    textValue: Color(0xFF8E939C),
    line: Color(0xFF303A3F),
    headerLine: Color(0xFF303A3F),
    bandLine: Color(0xFF303A3F),
    thinLine: Color(0xFF303A3F),
    icon: Color(0xFF8E939C),
    thinIcon: Color(0xFFB4B8C0),
    chevron: Color(0xFF5B5F68),
    chevronStrong: Color(0xFF8E939C),
    brand: MoveraPageColors.blue,
    brandText: Color(0xFF058CFF),
    onBrand: Color(0xFFFFFFFF),
    avatar: Color(0xFF3E5A7E),
    badge: Color(0xFFE5453A),
    indicator: Color(0xFFC9CCD3),
    strip: Color(0xFF000000),
    onStrip: Color(0xFFFFFFFF),
    onlineDot: Color(0xFF2FBF5B),
    dotIdle: Color(0xFF5B5F68),
    danger: Color(0xFFDC665D),
    dangerButton: MoveraPageColors.redButton,
    onDangerButton: Color(0xFFFFFFFF),
    moneyPlus: Color(0xFF339C5D),
    moneyMinus: Color(0xFFDC665D),
    warning: Color(0xFFC17B0C),
    success: Color(0xFF339C5D),
    whiteButtonLine: Color(0xFF303A3F),
    greyButton: Color(0xFF303A3F),
    greyButtonIcon: Color(0xFFB4B8C0),
    switchOff: Color(0xFF54575E),
    track: Color(0xFF303A3F),
    sheetHandle: Color(0xFF54575E),
    handleStrong: Color(0xFF54575E),
    barIcon: Color(0xFFF1F2F7),
    iconStrong: Color(0xFFC9CCD3),
    alertIcon: Color(0xFF339C5D),
    pill: Color(0xFF303A3F),
    alertPill: Color(0xFF303A3F),
    tile: Color(0xFF303A3F),
    textBlack: Color(0xFFF1F2F7),
    textCard: Color(0xFFF1F2F7),
    textInk: Color(0xFFF1F2F7),
    textSub: Color(0xFF8E939C),
    closeIcon: Color(0xFF8E939C),
    reasonProblem: Color(0xFFDC665D),
    reasonWarning: Color(0xFFE08A00),
    reasonInfo: Color(0xFF2995B6),
    sheetEdge: Color(0xFF303A3F),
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
    Color? textSoft,
    Color? textStatus,
    Color? textValue,
    Color? line,
    Color? headerLine,
    Color? bandLine,
    Color? thinLine,
    Color? icon,
    Color? thinIcon,
    Color? chevron,
    Color? chevronStrong,
    Color? brand,
    Color? brandText,
    Color? onBrand,
    Color? avatar,
    Color? badge,
    Color? indicator,
    Color? strip,
    Color? onStrip,
    Color? onlineDot,
    Color? dotIdle,
    Color? danger,
    Color? dangerButton,
    Color? onDangerButton,
    Color? moneyPlus,
    Color? moneyMinus,
    Color? warning,
    Color? success,
    Color? whiteButtonLine,
    Color? greyButton,
    Color? greyButtonIcon,
    Color? switchOff,
    Color? track,
    Color? sheetHandle,
    Color? handleStrong,
    Color? barIcon,
    Color? iconStrong,
    Color? alertIcon,
    Color? pill,
    Color? alertPill,
    Color? tile,
    Color? textBlack,
    Color? textCard,
    Color? textInk,
    Color? textSub,
    Color? closeIcon,
    Color? reasonProblem,
    Color? reasonWarning,
    Color? reasonInfo,
    Color? sheetEdge,
  }) {
    return MoveraTokens(
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      text: text ?? this.text,
      textSecond: textSecond ?? this.textSecond,
      textMuted: textMuted ?? this.textMuted,
      label: label ?? this.label,
      notice: notice ?? this.notice,
      textSoft: textSoft ?? this.textSoft,
      textStatus: textStatus ?? this.textStatus,
      textValue: textValue ?? this.textValue,
      line: line ?? this.line,
      headerLine: headerLine ?? this.headerLine,
      bandLine: bandLine ?? this.bandLine,
      thinLine: thinLine ?? this.thinLine,
      icon: icon ?? this.icon,
      thinIcon: thinIcon ?? this.thinIcon,
      chevron: chevron ?? this.chevron,
      chevronStrong: chevronStrong ?? this.chevronStrong,
      brand: brand ?? this.brand,
      brandText: brandText ?? this.brandText,
      onBrand: onBrand ?? this.onBrand,
      avatar: avatar ?? this.avatar,
      badge: badge ?? this.badge,
      indicator: indicator ?? this.indicator,
      strip: strip ?? this.strip,
      onStrip: onStrip ?? this.onStrip,
      onlineDot: onlineDot ?? this.onlineDot,
      dotIdle: dotIdle ?? this.dotIdle,
      danger: danger ?? this.danger,
      dangerButton: dangerButton ?? this.dangerButton,
      onDangerButton: onDangerButton ?? this.onDangerButton,
      moneyPlus: moneyPlus ?? this.moneyPlus,
      moneyMinus: moneyMinus ?? this.moneyMinus,
      warning: warning ?? this.warning,
      success: success ?? this.success,
      whiteButtonLine: whiteButtonLine ?? this.whiteButtonLine,
      greyButton: greyButton ?? this.greyButton,
      greyButtonIcon: greyButtonIcon ?? this.greyButtonIcon,
      switchOff: switchOff ?? this.switchOff,
      track: track ?? this.track,
      sheetHandle: sheetHandle ?? this.sheetHandle,
      handleStrong: handleStrong ?? this.handleStrong,
      barIcon: barIcon ?? this.barIcon,
      iconStrong: iconStrong ?? this.iconStrong,
      alertIcon: alertIcon ?? this.alertIcon,
      pill: pill ?? this.pill,
      alertPill: alertPill ?? this.alertPill,
      tile: tile ?? this.tile,
      textBlack: textBlack ?? this.textBlack,
      textCard: textCard ?? this.textCard,
      textInk: textInk ?? this.textInk,
      textSub: textSub ?? this.textSub,
      closeIcon: closeIcon ?? this.closeIcon,
      reasonProblem: reasonProblem ?? this.reasonProblem,
      reasonWarning: reasonWarning ?? this.reasonWarning,
      reasonInfo: reasonInfo ?? this.reasonInfo,
      sheetEdge: sheetEdge ?? this.sheetEdge,
    );
  }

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
      textSoft: Color.lerp(textSoft, other.textSoft, t)!,
      textStatus: Color.lerp(textStatus, other.textStatus, t)!,
      textValue: Color.lerp(textValue, other.textValue, t)!,
      line: Color.lerp(line, other.line, t)!,
      headerLine: Color.lerp(headerLine, other.headerLine, t)!,
      bandLine: Color.lerp(bandLine, other.bandLine, t)!,
      thinLine: Color.lerp(thinLine, other.thinLine, t)!,
      icon: Color.lerp(icon, other.icon, t)!,
      thinIcon: Color.lerp(thinIcon, other.thinIcon, t)!,
      chevron: Color.lerp(chevron, other.chevron, t)!,
      chevronStrong: Color.lerp(chevronStrong, other.chevronStrong, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandText: Color.lerp(brandText, other.brandText, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      avatar: Color.lerp(avatar, other.avatar, t)!,
      badge: Color.lerp(badge, other.badge, t)!,
      indicator: Color.lerp(indicator, other.indicator, t)!,
      strip: Color.lerp(strip, other.strip, t)!,
      onStrip: Color.lerp(onStrip, other.onStrip, t)!,
      onlineDot: Color.lerp(onlineDot, other.onlineDot, t)!,
      dotIdle: Color.lerp(dotIdle, other.dotIdle, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerButton: Color.lerp(dangerButton, other.dangerButton, t)!,
      onDangerButton: Color.lerp(onDangerButton, other.onDangerButton, t)!,
      moneyPlus: Color.lerp(moneyPlus, other.moneyPlus, t)!,
      moneyMinus: Color.lerp(moneyMinus, other.moneyMinus, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      success: Color.lerp(success, other.success, t)!,
      whiteButtonLine: Color.lerp(whiteButtonLine, other.whiteButtonLine, t)!,
      greyButton: Color.lerp(greyButton, other.greyButton, t)!,
      greyButtonIcon: Color.lerp(greyButtonIcon, other.greyButtonIcon, t)!,
      switchOff: Color.lerp(switchOff, other.switchOff, t)!,
      track: Color.lerp(track, other.track, t)!,
      sheetHandle: Color.lerp(sheetHandle, other.sheetHandle, t)!,
      handleStrong: Color.lerp(handleStrong, other.handleStrong, t)!,
      barIcon: Color.lerp(barIcon, other.barIcon, t)!,
      iconStrong: Color.lerp(iconStrong, other.iconStrong, t)!,
      alertIcon: Color.lerp(alertIcon, other.alertIcon, t)!,
      pill: Color.lerp(pill, other.pill, t)!,
      alertPill: Color.lerp(alertPill, other.alertPill, t)!,
      tile: Color.lerp(tile, other.tile, t)!,
      textBlack: Color.lerp(textBlack, other.textBlack, t)!,
      textCard: Color.lerp(textCard, other.textCard, t)!,
      textInk: Color.lerp(textInk, other.textInk, t)!,
      textSub: Color.lerp(textSub, other.textSub, t)!,
      closeIcon: Color.lerp(closeIcon, other.closeIcon, t)!,
      reasonProblem: Color.lerp(reasonProblem, other.reasonProblem, t)!,
      reasonWarning: Color.lerp(reasonWarning, other.reasonWarning, t)!,
      reasonInfo: Color.lerp(reasonInfo, other.reasonInfo, t)!,
      sheetEdge: Color.lerp(sheetEdge, other.sheetEdge, t)!,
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

/// Dark mode G1: the status bar follows the mode. Dark icons over a light
/// page (as before), light icons over a dark page.
SystemUiOverlayStyle moveraStatusBar(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? SystemUiOverlayStyle.light
    : SystemUiOverlayStyle.dark;
