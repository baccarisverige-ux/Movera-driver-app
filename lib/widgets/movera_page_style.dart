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
    required this.offerText,
    required this.offerQuiet,
    required this.offerDark,
    required this.offerPale,
    required this.offerGone,
    required this.offerRingTrack,
    required this.offerHandle,
    required this.offerClose,
    required this.offerCloseOff,
    required this.offerInk,
    required this.offerSub,
    required this.offerLabel,
    required this.offerHairline,
    required this.offerSoft,
    required this.offerOff,
    required this.rideInk,
    required this.rideText,
    required this.rideQuiet,
    required this.ridePale,
    required this.rideBlueText,
    required this.rideGrip,
    required this.rideIcon,
    required this.rideEdge,
    required this.rideDot,
    required this.rideDivider,
    required this.rideRoute,
    required this.rideMessageIcon,
    required this.waitGround,
    required this.waitInk,
    required this.waitMuted,
    required this.waitLine,
    required this.waitBlueText,
    required this.waitRed,
    required this.waitGreen,
    required this.waitGreenSoft,
    required this.waitGreenLine,
    required this.cancelGrip,
    required this.cancelGripSmall,
    required this.cancelText,
    required this.cancelInk,
    required this.cancelLabel,
    required this.cancelLine,
    required this.cancelDivider,
    required this.cancelMark,
    required this.cancelGreen,
    required this.cancelGreenSoft,
    required this.cancelMine,
    required this.askQuiet,
    required this.askGrip,
    required this.askLine,
    required this.goneGround,
    required this.goneHandle,
    required this.goneLine,
    required this.goneInk,
    required this.goneMuted,
    required this.goneDanger,
    required this.goneDangerSoft,
    required this.goneGreen,
    required this.goneIcon,
    required this.startGrip,
    required this.noteInk,
    required this.finishGrip,
    required this.routeMore,
    required this.routeMoreSoft,
    required this.routeBar,
    required this.offlineRed,
    required this.offlineBorder,
    required this.optionsGround,
    required this.cashLine,
    required this.cashGrey,
    required this.cashOwe,
    required this.cashDue,
    required this.tripFill,
    required this.tripInk,
    required this.tripMuted,
    required this.tripRound,
    required this.rideCanvas,
    required this.rideSlate,
    required this.rideCardLine,
    required this.cleanHandle,
    required this.cleanLine,
    required this.cleanInk,
    required this.cleanDanger,
    required this.cleanSub,
    required this.cleanChevron,
    required this.meterInk,
    required this.meterMuted,
    required this.meterLine,
    required this.meterWarn,
    required this.meterGround,
    required this.nextGround,
    required this.nextLine,
    required this.nextInk,
    required this.rollDotOff,
    required this.guestGrey,
    required this.islandBlue,
    required this.islandGreen,
    required this.islandFee,
    required this.routeFar,
    required this.profileMeta,
    required this.dialogBox,
    required this.dialogInk,
    required this.dialogOnInk,
    required this.dialogGreen,
    required this.dialogMuted,
    required this.bioRowInk,
    required this.mapWords,
    required this.nextBlue,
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

  /// Offer card words. Dark: PROPOSAL (textSoft).
  final Color offerText;

  /// Offer card quiet words, the close cross. Dark: PROPOSAL (textSecond).
  final Color offerQuiet;

  /// Offer tags and labels. Dark: PROPOSAL (textSoft).
  final Color offerDark;

  /// Offer tag and timer ground. Dark: PROPOSAL (greyButton).
  final Color offerPale;

  /// The answer bar when the offer is gone. Dark: PROPOSAL (greyButton).
  final Color offerGone;

  /// The offer timer ring's track. Dark: PROPOSAL (track).
  final Color offerRingTrack;

  /// The offer sheet's handle. Dark: PROPOSAL (sheetHandle).
  final Color offerHandle;

  /// The close button's disc. Dark: PROPOSAL (greyButton).
  final Color offerClose;

  /// The close cross when it cannot be tapped. Dark: PROPOSAL (chevron).
  final Color offerCloseOff;

  /// The Home offer sheet's ink. Dark: PROPOSAL (text).
  final Color offerInk;

  /// The Home offer sheet's words. Dark: PROPOSAL (textSecond).
  final Color offerSub;

  /// The Home offer sheet's labels. Dark: PROPOSAL (textMuted).
  final Color offerLabel;

  /// The Home offer sheet's hairlines. Dark: PROPOSAL (line).
  final Color offerHairline;

  /// The Home offer sheet's soft fill. Dark: PROPOSAL (greyButton).
  final Color offerSoft;

  /// A Home offer control that cannot be tapped. Dark: PROPOSAL (chevron).
  final Color offerOff;

  /// The ride sheet's ink. Dark: PROPOSAL (text).
  final Color rideInk;

  /// The ride sheet's words. Dark: PROPOSAL (textSoft).
  final Color rideText;

  /// The ride sheet's quiet words. Dark: PROPOSAL (textSecond).
  final Color rideQuiet;

  /// The ride sheet's pale blue pill. Dark: PROPOSAL (greyButton).
  final Color ridePale;

  /// Words on the pale blue pill. Dark: PROPOSAL (hue lifted to 4.5:1 on ridePale).
  final Color rideBlueText;

  /// The ride sheet's grip. Dark: PROPOSAL (icon).
  final Color rideGrip;

  /// The ride sheet head's menu and settings icons. Dark: PROPOSAL (textSoft).
  final Color rideIcon;

  /// The ride sheet head's edge line. Dark: PROPOSAL (line).
  final Color rideEdge;

  /// The ride sheet head's small dots. Dark: PROPOSAL (chevron).
  final Color rideDot;

  /// The ride card's divider. Dark: PROPOSAL (line).
  final Color rideDivider;

  /// The ride sheet's route line between stops. Dark: PROPOSAL (switchOff).
  final Color rideRoute;

  /// The ride message card's icon. Dark: PROPOSAL (textSecond).
  final Color rideMessageIcon;

  /// The waiting sheet's ground. Dark: PROPOSAL (surface).
  final Color waitGround;

  /// The waiting sheet's ink. Dark: PROPOSAL (text).
  final Color waitInk;

  /// The waiting sheet's quiet words. Dark: PROPOSAL (textMuted).
  final Color waitMuted;

  /// The waiting sheet's card lines. Dark: PROPOSAL (line).
  final Color waitLine;

  /// The waiting sheet's blue words. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color waitBlueText;

  /// No-show red words and outline. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color waitRed;

  /// Waiting fee green words. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color waitGreen;

  /// The waiting fee chip's ground. Dark: PROPOSAL (greyButton).
  final Color waitGreenSoft;

  /// The waiting fee chip's line. Dark: PROPOSAL (line).
  final Color waitGreenLine;

  /// The cancel sheets' grip. Dark: PROPOSAL (sheetHandle).
  final Color cancelGrip;

  /// The cancel reason sheet's grip. Dark: PROPOSAL (sheetHandle).
  final Color cancelGripSmall;

  /// The cancel sheets' words. Dark: PROPOSAL (textSecond).
  final Color cancelText;

  /// The cancel reason sheet's title. Dark: PROPOSAL (text).
  final Color cancelInk;

  /// The cancel sheets' small labels. Dark: PROPOSAL (textMuted).
  final Color cancelLabel;

  /// The cancel sheets' top line. Dark: PROPOSAL (line).
  final Color cancelLine;

  /// The cancel sheets' dividers. Dark: PROPOSAL (line).
  final Color cancelDivider;

  /// The cancel sheets' small drawn mark. Dark: PROPOSAL (icon).
  final Color cancelMark;

  /// "Does not count" green words. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color cancelGreen;

  /// "Does not count" chip ground. Dark: PROPOSAL (greyButton).
  final Color cancelGreenSoft;

  /// The driver's own amount in the cancel sheet. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color cancelMine;

  /// The question sheets' quiet words. Dark: PROPOSAL (textSecond).
  final Color askQuiet;

  /// The question sheets' grip. Dark: PROPOSAL (sheetHandle).
  final Color askGrip;

  /// The question sheets' line. Dark: PROPOSAL (line).
  final Color askLine;

  /// The rider-cancelled sheet's ground. Dark: PROPOSAL (surface).
  final Color goneGround;

  /// The rider-cancelled sheet's handle. Dark: PROPOSAL (sheetHandle).
  final Color goneHandle;

  /// The rider-cancelled card's line. Dark: PROPOSAL (line).
  final Color goneLine;

  /// The rider-cancelled sheet's ink. Dark: PROPOSAL (text).
  final Color goneInk;

  /// The rider-cancelled sheet's quiet words. Dark: PROPOSAL (textSecond).
  final Color goneMuted;

  /// The rider-cancelled mark's red. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color goneDanger;

  /// The rider-cancelled mark's ground. Dark: PROPOSAL (greyButton).
  final Color goneDangerSoft;

  /// The rider-cancelled sheet's green icon. Dark: PROPOSAL (hue lifted).
  final Color goneGreen;

  /// The rider-cancelled sheet's grey icon. Dark: PROPOSAL (textSecond).
  final Color goneIcon;

  /// The ride start sheet's grip. Dark: PROPOSAL (sheetHandle).
  final Color startGrip;

  /// Note words in the question sheets. Dark: PROPOSAL (textSoft).
  final Color noteInk;

  /// The finish-soon sheet's grip. Dark: PROPOSAL (sheetHandle).
  final Color finishGrip;

  /// Route change: more money, green words. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color routeMore;

  /// Route change: the more-money pill. Dark: PROPOSAL (greyButton).
  final Color routeMoreSoft;

  /// Route change: the time bar's track. Dark: PROPOSAL (track).
  final Color routeBar;

  /// Going-offline banner's red icon. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color offlineRed;

  /// Going-offline banner's border. Dark: PROPOSAL (line).
  final Color offlineBorder;

  /// The trip options sheet's ground. Dark: PROPOSAL (surface).
  final Color optionsGround;

  /// The cash sheet's lines. Dark: PROPOSAL (line).
  final Color cashLine;

  /// The cash sheet's grey words. Dark: PROPOSAL (textSecond).
  final Color cashGrey;

  /// The cash sheet: the driver owes Movera. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color cashOwe;

  /// The cash sheet: Movera owes the driver, and credit. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color cashDue;

  /// The trip cards' ground. Dark: PROPOSAL (greyButton).
  final Color tripFill;

  /// The trip cards' ink, icons and drop-off mark. Dark: PROPOSAL (text).
  final Color tripInk;

  /// The trip cards' quiet words. Dark: PROPOSAL (textSecond).
  final Color tripMuted;

  /// The trip cards' round call and chat buttons. Dark: PROPOSAL (surface, on the grey card).
  final Color tripRound;

  /// The live ride screen's ground. Dark: PROPOSAL (surface).
  final Color rideCanvas;

  /// Trip options words and the included-wait bar. Dark: PROPOSAL (text).
  final Color rideSlate;

  /// Trip options card line. Dark: PROPOSAL (line).
  final Color rideCardLine;

  /// The trip options sheet's handle. Dark: PROPOSAL (sheetHandle).
  final Color cleanHandle;

  /// The trip options rows' line. Dark: PROPOSAL (line).
  final Color cleanLine;

  /// The trip options rows' words. Dark: PROPOSAL (text).
  final Color cleanInk;

  /// The trip options cancel row. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color cleanDanger;

  /// The trip options rows' second line. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color cleanSub;

  /// The trip options rows' chevron. Dark: PROPOSAL (icon).
  final Color cleanChevron;

  /// The taximeter card's figures. Dark: PROPOSAL (text).
  final Color meterInk;

  /// The taximeter card's notes. Dark: PROPOSAL (textSecond).
  final Color meterMuted;

  /// The taximeter card's line. Dark: PROPOSAL (line).
  final Color meterLine;

  /// The taximeter re-key warning. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color meterWarn;

  /// The taximeter card's ground on the ride sheet. Dark: PROPOSAL (surfaceRaised).
  final Color meterGround;

  /// The next-trip card's ground. Dark: PROPOSAL (surfaceRaised).
  final Color nextGround;

  /// The next-trip card's line. Dark: PROPOSAL (line).
  final Color nextLine;

  /// The next-trip card's words. Dark: PROPOSAL (text).
  final Color nextInk;

  /// The ride roll button's other dots. Dark: PROPOSAL (rideDot).
  final Color rollDotOff;

  /// "Guest of" under the rider's name. Dark: PROPOSAL (textSecond).
  final Color guestGrey;

  /// Top island blue (darkWithApp). Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color islandBlue;

  /// Top island green (darkWithApp). Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color islandGreen;

  /// Top island fee green (darkWithApp). Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color islandFee;

  /// The route line's far end. Dark: PROPOSAL (the offer motion's light Movera green).
  final Color routeFar;

  /// Profile card rating and status. Dark: PROPOSAL (textSecond).
  final Color profileMeta;

  /// Every dialog's box. Dark: PROPOSAL (surfaceRaised).
  final Color dialogBox;

  /// Dialog title and main button. Dark: PROPOSAL (text; the main button turns light with dark words).
  final Color dialogInk;

  /// Words on the dialog's main button. Dark: PROPOSAL (surface).
  final Color dialogOnInk;

  /// Dialog text buttons, switches, radios. Dark: PROPOSAL (the hue lifted to 4.5:1).
  final Color dialogGreen;

  /// Dialog body text. Dark: PROPOSAL (textSecond).
  final Color dialogMuted;

  /// The biometric switch row on App settings. Dark: PROPOSAL (text).
  final Color bioRowInk;

  /// Words on the map's loading ground (map unavailable). Dark (night ground only): PROPOSAL (textSecond).
  final Color mapWords;

  /// The next-trip card's icon. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color nextBlue;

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
    offerText: Color(0xFF55585F),
    offerQuiet: Color(0xFF6F737B),
    offerDark: Color(0xFF54575D),
    offerPale: Color(0xFFF6F7FA),
    offerGone: Color(0xFFF2F3F8),
    offerRingTrack: Color(0xFFD9DEE7),
    offerHandle: Color(0xFFCBCDD3),
    offerClose: Color(0xFFF1F2F7),
    offerCloseOff: Color(0xFFB4B8BF),
    offerInk: Color(0xFF111518),
    offerSub: Color(0xFF5D646C),
    offerLabel: Color(0xFF8A9399),
    offerHairline: Color(0xFFEEF0F2),
    offerSoft: Color(0xFFF1F2F4),
    offerOff: Color(0xFFA2AAB0),
    rideInk: Color(0xFF1B1D21),
    rideText: Color(0xFF4A4D53),
    rideQuiet: Color(0xFF6A7079),
    ridePale: Color(0xFFE6F2FF),
    rideBlueText: Color(0xFF0A78DC),
    rideGrip: Color(0xFF82878E),
    rideIcon: Color(0xFF3C4046),
    rideEdge: Color(0xFFD3D6DC),
    rideDot: Color(0xFFB9BEC4),
    rideDivider: Color(0xFFDFE0E5),
    rideRoute: Color(0xFFC3CAD2),
    rideMessageIcon: Color(0xFF5B6470),
    waitGround: Color(0xFFF6F7F8),
    waitInk: Color(0xFF1C242C),
    waitMuted: Color(0xFF7D898F),
    waitLine: Color(0xFFE6E8EA),
    waitBlueText: Color(0xFF0079E6),
    waitRed: Color(0xFF9E2B33),
    waitGreen: Color(0xFF146B45),
    waitGreenSoft: Color(0xFFE8F6EE),
    waitGreenLine: Color(0xFFBFE3CF),
    cancelGrip: Color(0xFFC9CCD3),
    cancelGripSmall: Color(0xFFD3D5D9),
    cancelText: Color(0xFF5D636B),
    cancelInk: Color(0xFF2A2D32),
    cancelLabel: Color(0xFF80868E),
    cancelLine: Color(0xFFE9EBEF),
    cancelDivider: Color(0xFFE8EAEE),
    cancelMark: Color(0xFFB4B9C1),
    cancelGreen: Color(0xFF1F8A4C),
    cancelGreenSoft: Color(0xFFD9F2E1),
    cancelMine: Color(0xFF2FB35C),
    askQuiet: Color(0xFF737984),
    askGrip: Color(0xFFD3D6DD),
    askLine: Color(0xFFECEEF2),
    goneGround: Color(0xFFF8FAF9),
    goneHandle: Color(0xFFD8DEDC),
    goneLine: Color(0xFFE3E9E6),
    goneInk: Color(0xFF202A31),
    goneMuted: Color(0xFF6D797F),
    goneDanger: Color(0xFF9B3B34),
    goneDangerSoft: Color(0xFFF9E9E7),
    goneGreen: Color(0xFF247254),
    goneIcon: Color(0xFF526168),
    startGrip: Color(0xFFDDE0E6),
    noteInk: Color(0xFF33363D),
    finishGrip: Color(0xFFD0D2D8),
    routeMore: Color(0xFF1B8A4C),
    routeMoreSoft: Color(0xFFE4F6EB),
    routeBar: Color(0xFFDADDE5),
    offlineRed: Color(0xFFB84F3D),
    offlineBorder: Color(0xFFE8E8E8),
    optionsGround: Color(0xFFF7F9F8),
    cashLine: Color(0xFFE8EAEE),
    cashGrey: Color(0xFF6F737B),
    cashOwe: Color(0xFFB4232C),
    cashDue: Color(0xFF1E7A46),
    tripFill: Color(0xFFF5F6F7),
    tripInk: Color(0xFF15191E),
    tripMuted: Color(0xFF8A9298),
    tripRound: Color(0xFFF1F2F4),
    rideCanvas: Color(0xFFF4F6F7),
    rideSlate: Color(0xFF252E3A),
    rideCardLine: Color(0xFFE5E9EB),
    cleanHandle: Color(0xFFD9DDDB),
    cleanLine: Color(0xFFECEEEF),
    cleanInk: Color(0xFF111614),
    cleanDanger: Color(0xFFC2453A),
    cleanSub: Color(0xFF8A9390),
    cleanChevron: Color(0xFFB4BBB8),
    meterInk: Color(0xFF12201C),
    meterMuted: Color(0xFF6B7470),
    meterLine: Color(0xFFE6E8E7),
    meterWarn: Color(0xFF8A5A00),
    meterGround: Color(0xFFF7F8F7),
    nextGround: Color(0xFFF3F6FF),
    nextLine: Color(0xFFD6E0FF),
    nextInk: Color(0xFF303A3F),
    rollDotOff: Color(0xFFCDD2D8),
    guestGrey: Color(0xFF6B7280),
    islandBlue: Color(0xFF1D5FD6),
    islandGreen: Color(0xFF15803D),
    islandFee: Color(0xFF22A447),
    routeFar: Color(0xFF12201C),
    profileMeta: Color(0xFF4A4D55),
    dialogBox: Color(0xFFFFFFFF),
    dialogInk: Color(0xFF111614),
    dialogOnInk: Color(0xFFFFFFFF),
    dialogGreen: Color(0xFF19865C),
    dialogMuted: Color(0xFF4F5B57),
    bioRowInk: Color(0xFF252E3A),
    mapWords: Color(0xFF3F4A52),
    nextBlue: Color(0xFF3B5BDB),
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
    offerText: Color(0xFFC9CCD3),
    offerQuiet: Color(0xFFB4B8C0),
    offerDark: Color(0xFFC9CCD3),
    offerPale: Color(0xFF303A3F),
    offerGone: Color(0xFF303A3F),
    offerRingTrack: Color(0xFF303A3F),
    offerHandle: Color(0xFF54575E),
    offerClose: Color(0xFF303A3F),
    offerCloseOff: Color(0xFF5B5F68),
    offerInk: Color(0xFFF1F2F7),
    offerSub: Color(0xFFB4B8C0),
    offerLabel: Color(0xFF8E939C),
    offerHairline: Color(0xFF303A3F),
    offerSoft: Color(0xFF303A3F),
    offerOff: Color(0xFF5B5F68),
    rideInk: Color(0xFFF1F2F7),
    rideText: Color(0xFFC9CCD3),
    rideQuiet: Color(0xFFB4B8C0),
    ridePale: Color(0xFF303A3F),
    rideBlueText: Color(0xFF4DA6F7),
    rideGrip: Color(0xFF8E939C),
    rideIcon: Color(0xFFC9CCD3),
    rideEdge: Color(0xFF303A3F),
    rideDot: Color(0xFF5B5F68),
    rideDivider: Color(0xFF303A3F),
    rideRoute: Color(0xFF54575E),
    rideMessageIcon: Color(0xFFB4B8C0),
    waitGround: Color(0xFF111518),
    waitInk: Color(0xFFF1F2F7),
    waitMuted: Color(0xFF8E939C),
    waitLine: Color(0xFF303A3F),
    waitBlueText: Color(0xFF43A6FF),
    waitRed: Color(0xFFDF8A90),
    waitGreen: Color(0xFF22B877),
    waitGreenSoft: Color(0xFF303A3F),
    waitGreenLine: Color(0xFF303A3F),
    cancelGrip: Color(0xFF54575E),
    cancelGripSmall: Color(0xFF54575E),
    cancelText: Color(0xFFB4B8C0),
    cancelInk: Color(0xFFF1F2F7),
    cancelLabel: Color(0xFF8E939C),
    cancelLine: Color(0xFF303A3F),
    cancelDivider: Color(0xFF303A3F),
    cancelMark: Color(0xFF8E939C),
    cancelGreen: Color(0xFF29B865),
    cancelGreenSoft: Color(0xFF303A3F),
    cancelMine: Color(0xFF31B95F),
    askQuiet: Color(0xFFB4B8C0),
    askGrip: Color(0xFF54575E),
    askLine: Color(0xFF303A3F),
    goneGround: Color(0xFF111518),
    goneHandle: Color(0xFF54575E),
    goneLine: Color(0xFF303A3F),
    goneInk: Color(0xFFF1F2F7),
    goneMuted: Color(0xFFB4B8C0),
    goneDanger: Color(0xFFD78E89),
    goneDangerSoft: Color(0xFF303A3F),
    goneGreen: Color(0xFF39B686),
    goneIcon: Color(0xFFB4B8C0),
    startGrip: Color(0xFF54575E),
    noteInk: Color(0xFFC9CCD3),
    finishGrip: Color(0xFF54575E),
    routeMore: Color(0xFF24B966),
    routeMoreSoft: Color(0xFF303A3F),
    routeBar: Color(0xFF303A3F),
    offlineRed: Color(0xFFD68F83),
    offlineBorder: Color(0xFF303A3F),
    optionsGround: Color(0xFF111518),
    cashLine: Color(0xFF303A3F),
    cashGrey: Color(0xFFB4B8C0),
    cashOwe: Color(0xFFE7868C),
    cashDue: Color(0xFF2EB96A),
    tripFill: Color(0xFF303A3F),
    tripInk: Color(0xFFF1F2F7),
    tripMuted: Color(0xFFB4B8C0),
    tripRound: Color(0xFF111518),
    rideCanvas: Color(0xFF111518),
    rideSlate: Color(0xFFF1F2F7),
    rideCardLine: Color(0xFF303A3F),
    cleanHandle: Color(0xFF54575E),
    cleanLine: Color(0xFF303A3F),
    cleanInk: Color(0xFFF1F2F7),
    cleanDanger: Color(0xFFDB8E87),
    cleanSub: Color(0xFF9BA3A0),
    cleanChevron: Color(0xFF8E939C),
    meterInk: Color(0xFFF1F2F7),
    meterMuted: Color(0xFFB4B8C0),
    meterLine: Color(0xFF303A3F),
    meterWarn: Color(0xFFDE9100),
    meterGround: Color(0xFF1C242C),
    nextGround: Color(0xFF1C242C),
    nextLine: Color(0xFF303A3F),
    nextInk: Color(0xFFF1F2F7),
    rollDotOff: Color(0xFF5B5F68),
    guestGrey: Color(0xFFB4B8C0),
    islandBlue: Color(0xFF79A2ED),
    islandGreen: Color(0xFF1EB958),
    islandFee: Color(0xFF26B950),
    routeFar: Color(0xFF8ADBA3),
    profileMeta: Color(0xFFB4B8C0),
    dialogBox: Color(0xFF1C242C),
    dialogInk: Color(0xFFF1F2F7),
    dialogOnInk: Color(0xFF111518),
    dialogGreen: Color(0xFF22B77E),
    dialogMuted: Color(0xFFB4B8C0),
    bioRowInk: Color(0xFFF1F2F7),
    mapWords: Color(0xFFB4B8C0),
    nextBlue: Color(0xFF8BA0EA),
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
    Color? offerText,
    Color? offerQuiet,
    Color? offerDark,
    Color? offerPale,
    Color? offerGone,
    Color? offerRingTrack,
    Color? offerHandle,
    Color? offerClose,
    Color? offerCloseOff,
    Color? offerInk,
    Color? offerSub,
    Color? offerLabel,
    Color? offerHairline,
    Color? offerSoft,
    Color? offerOff,
    Color? rideInk,
    Color? rideText,
    Color? rideQuiet,
    Color? ridePale,
    Color? rideBlueText,
    Color? rideGrip,
    Color? rideIcon,
    Color? rideEdge,
    Color? rideDot,
    Color? rideDivider,
    Color? rideRoute,
    Color? rideMessageIcon,
    Color? waitGround,
    Color? waitInk,
    Color? waitMuted,
    Color? waitLine,
    Color? waitBlueText,
    Color? waitRed,
    Color? waitGreen,
    Color? waitGreenSoft,
    Color? waitGreenLine,
    Color? cancelGrip,
    Color? cancelGripSmall,
    Color? cancelText,
    Color? cancelInk,
    Color? cancelLabel,
    Color? cancelLine,
    Color? cancelDivider,
    Color? cancelMark,
    Color? cancelGreen,
    Color? cancelGreenSoft,
    Color? cancelMine,
    Color? askQuiet,
    Color? askGrip,
    Color? askLine,
    Color? goneGround,
    Color? goneHandle,
    Color? goneLine,
    Color? goneInk,
    Color? goneMuted,
    Color? goneDanger,
    Color? goneDangerSoft,
    Color? goneGreen,
    Color? goneIcon,
    Color? startGrip,
    Color? noteInk,
    Color? finishGrip,
    Color? routeMore,
    Color? routeMoreSoft,
    Color? routeBar,
    Color? offlineRed,
    Color? offlineBorder,
    Color? optionsGround,
    Color? cashLine,
    Color? cashGrey,
    Color? cashOwe,
    Color? cashDue,
    Color? tripFill,
    Color? tripInk,
    Color? tripMuted,
    Color? tripRound,
    Color? rideCanvas,
    Color? rideSlate,
    Color? rideCardLine,
    Color? cleanHandle,
    Color? cleanLine,
    Color? cleanInk,
    Color? cleanDanger,
    Color? cleanSub,
    Color? cleanChevron,
    Color? meterInk,
    Color? meterMuted,
    Color? meterLine,
    Color? meterWarn,
    Color? meterGround,
    Color? nextGround,
    Color? nextLine,
    Color? nextInk,
    Color? rollDotOff,
    Color? guestGrey,
    Color? islandBlue,
    Color? islandGreen,
    Color? islandFee,
    Color? routeFar,
    Color? profileMeta,
    Color? dialogBox,
    Color? dialogInk,
    Color? dialogOnInk,
    Color? dialogGreen,
    Color? dialogMuted,
    Color? bioRowInk,
    Color? mapWords,
    Color? nextBlue,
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
      offerText: offerText ?? this.offerText,
      offerQuiet: offerQuiet ?? this.offerQuiet,
      offerDark: offerDark ?? this.offerDark,
      offerPale: offerPale ?? this.offerPale,
      offerGone: offerGone ?? this.offerGone,
      offerRingTrack: offerRingTrack ?? this.offerRingTrack,
      offerHandle: offerHandle ?? this.offerHandle,
      offerClose: offerClose ?? this.offerClose,
      offerCloseOff: offerCloseOff ?? this.offerCloseOff,
      offerInk: offerInk ?? this.offerInk,
      offerSub: offerSub ?? this.offerSub,
      offerLabel: offerLabel ?? this.offerLabel,
      offerHairline: offerHairline ?? this.offerHairline,
      offerSoft: offerSoft ?? this.offerSoft,
      offerOff: offerOff ?? this.offerOff,
      rideInk: rideInk ?? this.rideInk,
      rideText: rideText ?? this.rideText,
      rideQuiet: rideQuiet ?? this.rideQuiet,
      ridePale: ridePale ?? this.ridePale,
      rideBlueText: rideBlueText ?? this.rideBlueText,
      rideGrip: rideGrip ?? this.rideGrip,
      rideIcon: rideIcon ?? this.rideIcon,
      rideEdge: rideEdge ?? this.rideEdge,
      rideDot: rideDot ?? this.rideDot,
      rideDivider: rideDivider ?? this.rideDivider,
      rideRoute: rideRoute ?? this.rideRoute,
      rideMessageIcon: rideMessageIcon ?? this.rideMessageIcon,
      waitGround: waitGround ?? this.waitGround,
      waitInk: waitInk ?? this.waitInk,
      waitMuted: waitMuted ?? this.waitMuted,
      waitLine: waitLine ?? this.waitLine,
      waitBlueText: waitBlueText ?? this.waitBlueText,
      waitRed: waitRed ?? this.waitRed,
      waitGreen: waitGreen ?? this.waitGreen,
      waitGreenSoft: waitGreenSoft ?? this.waitGreenSoft,
      waitGreenLine: waitGreenLine ?? this.waitGreenLine,
      cancelGrip: cancelGrip ?? this.cancelGrip,
      cancelGripSmall: cancelGripSmall ?? this.cancelGripSmall,
      cancelText: cancelText ?? this.cancelText,
      cancelInk: cancelInk ?? this.cancelInk,
      cancelLabel: cancelLabel ?? this.cancelLabel,
      cancelLine: cancelLine ?? this.cancelLine,
      cancelDivider: cancelDivider ?? this.cancelDivider,
      cancelMark: cancelMark ?? this.cancelMark,
      cancelGreen: cancelGreen ?? this.cancelGreen,
      cancelGreenSoft: cancelGreenSoft ?? this.cancelGreenSoft,
      cancelMine: cancelMine ?? this.cancelMine,
      askQuiet: askQuiet ?? this.askQuiet,
      askGrip: askGrip ?? this.askGrip,
      askLine: askLine ?? this.askLine,
      goneGround: goneGround ?? this.goneGround,
      goneHandle: goneHandle ?? this.goneHandle,
      goneLine: goneLine ?? this.goneLine,
      goneInk: goneInk ?? this.goneInk,
      goneMuted: goneMuted ?? this.goneMuted,
      goneDanger: goneDanger ?? this.goneDanger,
      goneDangerSoft: goneDangerSoft ?? this.goneDangerSoft,
      goneGreen: goneGreen ?? this.goneGreen,
      goneIcon: goneIcon ?? this.goneIcon,
      startGrip: startGrip ?? this.startGrip,
      noteInk: noteInk ?? this.noteInk,
      finishGrip: finishGrip ?? this.finishGrip,
      routeMore: routeMore ?? this.routeMore,
      routeMoreSoft: routeMoreSoft ?? this.routeMoreSoft,
      routeBar: routeBar ?? this.routeBar,
      offlineRed: offlineRed ?? this.offlineRed,
      offlineBorder: offlineBorder ?? this.offlineBorder,
      optionsGround: optionsGround ?? this.optionsGround,
      cashLine: cashLine ?? this.cashLine,
      cashGrey: cashGrey ?? this.cashGrey,
      cashOwe: cashOwe ?? this.cashOwe,
      cashDue: cashDue ?? this.cashDue,
      tripFill: tripFill ?? this.tripFill,
      tripInk: tripInk ?? this.tripInk,
      tripMuted: tripMuted ?? this.tripMuted,
      tripRound: tripRound ?? this.tripRound,
      rideCanvas: rideCanvas ?? this.rideCanvas,
      rideSlate: rideSlate ?? this.rideSlate,
      rideCardLine: rideCardLine ?? this.rideCardLine,
      cleanHandle: cleanHandle ?? this.cleanHandle,
      cleanLine: cleanLine ?? this.cleanLine,
      cleanInk: cleanInk ?? this.cleanInk,
      cleanDanger: cleanDanger ?? this.cleanDanger,
      cleanSub: cleanSub ?? this.cleanSub,
      cleanChevron: cleanChevron ?? this.cleanChevron,
      meterInk: meterInk ?? this.meterInk,
      meterMuted: meterMuted ?? this.meterMuted,
      meterLine: meterLine ?? this.meterLine,
      meterWarn: meterWarn ?? this.meterWarn,
      meterGround: meterGround ?? this.meterGround,
      nextGround: nextGround ?? this.nextGround,
      nextLine: nextLine ?? this.nextLine,
      nextInk: nextInk ?? this.nextInk,
      rollDotOff: rollDotOff ?? this.rollDotOff,
      guestGrey: guestGrey ?? this.guestGrey,
      islandBlue: islandBlue ?? this.islandBlue,
      islandGreen: islandGreen ?? this.islandGreen,
      islandFee: islandFee ?? this.islandFee,
      routeFar: routeFar ?? this.routeFar,
      profileMeta: profileMeta ?? this.profileMeta,
      dialogBox: dialogBox ?? this.dialogBox,
      dialogInk: dialogInk ?? this.dialogInk,
      dialogOnInk: dialogOnInk ?? this.dialogOnInk,
      dialogGreen: dialogGreen ?? this.dialogGreen,
      dialogMuted: dialogMuted ?? this.dialogMuted,
      bioRowInk: bioRowInk ?? this.bioRowInk,
      mapWords: mapWords ?? this.mapWords,
      nextBlue: nextBlue ?? this.nextBlue,
    );
  }

  /// A mode change snaps at the middle of the theme's change instead of
  /// fading every token (Fable 30 Dec: web size; new code, nothing a driver
  /// has seen before).
  @override
  MoveraTokens lerp(ThemeExtension<MoveraTokens>? other, double t) =>
      other is MoveraTokens && t >= .5 ? other : this;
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
