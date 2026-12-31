import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

part 'movera_page_text.dart';
part 'movera_tokens_values.dart';

/// Dark mode S1: the app's colours by MEANING, light and dark (the rules:
/// movera_tokens_values.dart). Read them with `MoveraTokens.of(context)`.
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
    required this.islandFill,
    required this.routeFar,
    required this.profileMeta,
    required this.dialogBox,
    required this.dialogInk,
    required this.dialogOnInk,
    required this.dialogGreen,
    required this.dialogMuted,
    required this.bioRowInk,
    required this.mapWords,
    required this.schedTabs,
    required this.ridePillGrey,
    required this.ridePillGreen,
    required this.ridePillGreenText,
    required this.rideRailDots,
    required this.schedNoteBody,
    required this.historyTabs,
    required this.detailInk,
    required this.detailMuted,
    required this.detailTile,
    required this.detailLine,
    required this.detailChip,
    required this.detailGreen,
    required this.detailRed,
    required this.detailRail,
    required this.legacyTitle,
    required this.legacySubtitle,
    required this.legacyLabel,
    required this.legacyNote,
    required this.legacyTile,
    required this.legacyDivider,
    required this.legacyDone,
    required this.legacyDoneFill,
    required this.promoGrey,
    required this.promoChipBlue,
    required this.promoChipBlueText,
    required this.promoChipGrey,
    required this.promoTrack,
    required this.logsTrack,
    required this.destQuiet,
    required this.destHint,
    required this.destClear,
    required this.destLine,
    required this.destChevron,
    required this.destGround,
    required this.queueBlue,
    required this.btnDisabledFill,
    required this.btnDisabledText,
    required this.doneGrey,
    required this.doneGreen,
    required this.doneEarly,
    required this.doneStarOff,
    required this.radarNew,
    required this.offerListLine,
    required this.sheetGround,
    required this.versionLine,
    required this.riderShareTint,
    required this.feeInk,
    required this.feeMuted,
    required this.feeFaint,
    required this.feeScale,
    required this.feeTile,
    required this.feeTrack,
    required this.feeStepLine,
    required this.feeDone,
    required this.feePage,
    required this.feeAddPhoto,
    required this.feeOnInk,
    required this.feeOff,
    required this.feeOffText,
    required this.feeLink,
    required this.feeLinkChevron,
    required this.contentInk,
    required this.contentMuted,
    required this.contentGround,
    required this.contentCard,
    required this.contentLine,
    required this.contentRed,
    required this.contentOnInk,
    required this.termsMuted,
    required this.staleGround,
    required this.staleInk,
    required this.bannerGround,
    required this.slateInk,
    required this.slateMuted,
    required this.safeOkTint,
    required this.safeBadTint,
    required this.safeOkText,
    required this.safeBadText,
    required this.safeBadIcon,
    required this.safeRowIcon,
    required this.safeChevron,
    required this.safeHandle,
    required this.updHandle,
    required this.updTint,
    required this.updDismiss,
    required this.problemMuted,
    required this.islandInk,
    required this.islandTile,
    required this.islandBorder,
    required this.locatingGround,
    required this.locatingDot,
    required this.locatingText,
    required this.todayLine,
    required this.todayBorder,
    required this.mapWait,
    required this.stopSquare,
    required this.nextBlue,
    required this.flashBlink,
    required this.batteryBanner,
    required this.batteryBannerInk,
    required this.batteryBannerCritical,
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

  /// TestFlight 123 (owner, option B): the ONE fill of every island face, the offer pills and Home's round buttons. Light: today's white. Dark: the dark sheet colour (as sheetGround).
  final Color islandFill;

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

  /// G7: the Requests / Accepted switch of Scheduled rides.
  final Color schedTabs;

  /// G7: the grey ride pill (illustrative route).
  final Color ridePillGrey;

  /// G7: the green ride pill ground.
  final Color ridePillGreen;

  /// G7: words in the green ride pill (dark: hue lifted to 4.5:1).
  final Color ridePillGreenText;

  /// G7: the dotted line between pickup and drop-off (decoration).
  final Color rideRailDots;

  /// G7: the small words of the Good to know notes.
  final Color schedNoteBody;

  /// G7: the Today / Week / Month switch of Earnings & history.
  final Color historyTabs;

  /// G7: the words of trip details and the cash sheet.
  final Color detailInk;

  /// G7: the small words of trip details.
  final Color detailMuted;

  /// G7: the grey tiles of trip details.
  final Color detailTile;

  /// G7: the lines of trip details.
  final Color detailLine;

  /// G7: the chips of trip details.
  final Color detailChip;

  /// G7: green words in trip details (dark: lifted to 4.5:1).
  final Color detailGreen;

  /// G7: red words of a past Ride Check in trip details (dark: lifted to 4.5:1; not a live safety red).
  final Color detailRed;

  /// G7: the thin line from pickup to drop-off (decoration).
  final Color detailRail;

  /// G7: the demo trip page (history_detail_legacy) titles.
  final Color legacyTitle;

  /// G7: the demo trip page small words.
  final Color legacySubtitle;

  /// G7: the demo trip page Pickup / Drop-off labels.
  final Color legacyLabel;

  /// G7: the demo trip page payout note.
  final Color legacyNote;

  /// G7: the demo trip page light-blue tiles.
  final Color legacyTile;

  /// G7: the demo trip page band between parts.
  final Color legacyDivider;

  /// G7: the demo trip page Completed words (dark: lifted to 4.5:1).
  final Color legacyDone;

  /// G7: the demo trip page Completed chip.
  final Color legacyDoneFill;

  /// G7: the grey words of Campaigns.
  final Color promoGrey;

  /// G7: the blue New chip ground in Campaigns.
  final Color promoChipBlue;

  /// G7: the New chip words (dark: hue lifted to 4.5:1).
  final Color promoChipBlueText;

  /// G7: the grey chip ground in Campaigns.
  final Color promoChipGrey;

  /// G7: the empty part of a campaign progress bar.
  final Color promoTrack;

  /// G7: the empty part of the Driving logs bar.
  final Color logsTrack;

  /// G7: Destination mode grey words.
  final Color destQuiet;

  /// G7: Destination mode field hint.
  final Color destHint;

  /// G7: Destination mode clear cross (icon).
  final Color destClear;

  /// G7: Destination mode lines.
  final Color destLine;

  /// G7: Destination mode chevrons (icon).
  final Color destChevron;

  /// G7: the Destination sheet page ground (RideSheet.grey today).
  final Color destGround;

  /// G7: the blue words of In airport queue (dark: lifted to 4.5:1).
  final Color queueBlue;

  /// G7: CustomButton disabled ground.
  final Color btnDisabledFill;

  /// G7: CustomButton disabled words.
  final Color btnDisabledText;

  /// G7: Ride completed grey words.
  final Color doneGrey;

  /// G7: Ride completed green (dark: lifted to 4.5:1).
  final Color doneGreen;

  /// G7: Ride completed ended-early words (dark: lifted to 4.5:1).
  final Color doneEarly;

  /// G7: Ride completed empty stars (icon).
  final Color doneStarOff;

  /// G7: Radar New words and icon (dark: lifted to 4.5:1).
  final Color radarNew;

  /// The line between listed offers (Ride requests). Light: today, the text ink. Dark: the line colour 303A3F, not a light seam (owner 30 Dec).
  final Color offerListLine;

  /// S9: the ground of MoveraModalSheet (the driver suspended sheet).
  final Color sheetGround;

  /// S9: the app version line under the menu (light: below 4.5:1 today, listed).
  final Color versionLine;

  /// S9: the rider is sharing his position chip on the live ride.
  final Color riderShareTint;

  /// G7: Cleaning fee words.
  final Color feeInk;

  /// G7: Cleaning fee grey words.
  final Color feeMuted;

  /// G7: Cleaning fee faint words.
  final Color feeFaint;

  /// G7: Cleaning fee slider scale.
  final Color feeScale;

  /// G7: Cleaning fee tiles.
  final Color feeTile;

  /// G7: Cleaning fee slider track.
  final Color feeTrack;

  /// G7: Cleaning fee step line.
  final Color feeStepLine;

  /// G7: Cleaning fee done circle (white tick): the same in both modes.
  final Color feeDone;

  /// G7: Cleaning fee page ground.
  final Color feePage;

  /// G7: Cleaning fee Add photo words.
  final Color feeAddPhoto;

  /// G7: Cleaning fee Send words on the ink button (dark: the button turns light with dark words, as the dialogs).
  final Color feeOnInk;

  /// G7: Cleaning fee Send button that cannot be pressed.
  final Color feeOff;

  /// G7: Cleaning fee Send words that cannot be pressed.
  final Color feeOffText;

  /// G7: Report a cleaning fee row words (trip details).
  final Color feeLink;

  /// G7: Report a cleaning fee row chevron.
  final Color feeLinkChevron;

  /// G7: content screens words and icons (update, terms, legal, min version, cards).
  final Color contentInk;

  /// G7: content screens grey words.
  final Color contentMuted;

  /// G7: content full screens ground.
  final Color contentGround;

  /// G7: content cards and the new terms paper.
  final Color contentCard;

  /// G7: content card border.
  final Color contentLine;

  /// G7: content error words and outlined button (dark: lifted to 4.5:1).
  final Color contentRed;

  /// G7: words on the content ink button (dark: the button turns light with dark words, as the dialogs).
  final Color contentOnInk;

  /// G7: new terms page grey words.
  final Color termsMuted;

  /// G7: stale position banner ground (its amber border stays).
  final Color staleGround;

  /// G7: stale position banner words (dark: the hue lifted to 4.5:1).
  final Color staleInk;

  /// G7: trip status banner ground.
  final Color bannerGround;

  /// G7: slate words (trip status banner title, safety toolkit).
  final Color slateInk;

  /// G7: slate grey words on the same sheets.
  final Color slateMuted;

  /// G7: safety toolkit status and On pill, it worked (tint).
  final Color safeOkTint;

  /// G7: safety toolkit status, it failed (tint).
  final Color safeBadTint;

  /// G7: safety toolkit status words, it worked (dark: lifted to 4.5:1).
  final Color safeOkText;

  /// G7: safety toolkit status words, it failed (dark: lifted to 4.5:1).
  final Color safeBadText;

  /// G7: safety toolkit status icon, it failed (dark: lifted).
  final Color safeBadIcon;

  /// G7: safety toolkit row icons.
  final Color safeRowIcon;

  /// G7: safety toolkit row chevrons.
  final Color safeChevron;

  /// G7: safety toolkit sheet handle.
  final Color safeHandle;

  /// G7: app update sheet handle.
  final Color updHandle;

  /// G7: app update sheet icon tile.
  final Color updTint;

  /// G7: app update sheet Later words.
  final Color updDismiss;

  /// G7: trip problem sheet grey words.
  final Color problemMuted;

  /// G7: destination details sheet words and icons.
  final Color islandInk;

  /// G7: destination details icon tile.
  final Color islandTile;

  /// G7: destination details outlined button.
  final Color islandBorder;

  /// G7: Home map ground while the first position is found (dark: the night land).
  final Color locatingGround;

  /// G7: the locating dot.
  final Color locatingDot;

  /// G7: Finding your location words.
  final Color locatingText;

  /// G7: Home details sheet row lines.
  final Color todayLine;

  /// G7: Home details sheet card edge.
  final Color todayBorder;

  /// G7: the reservation route page ground under its map (dark: the night land).
  final Color mapWait;

  /// G7: the stop square in the reservation and event sheets.
  final Color stopSquare;

  /// The next-trip card's icon. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color nextBlue;

  /// Sound & voice (owner 2026-12-30, flash-approved.gif): the soft white
  /// blink over the whole screen when Flash for requests is on: white at
  /// about 35 %, so the screen stays visible. The same in both modes.
  final Color flashBlink;

  /// The orange low battery banner at the top (owner 2026-12-30, his
  /// picture battery-banner-owner-ai.png): the owner's orange #FE6E00, the
  /// same in both modes (owner 30 Dec: the same orange at night).
  final Color batteryBanner;

  /// White words and icon on [batteryBanner], the same in both modes:
  /// owner 30 Dec chose white. White reads 2.8:1 there, below the 4.5:1
  /// rule: the owner's own exception (black, 7.4:1, was shown and not
  /// chosen).
  final Color batteryBannerInk;

  /// SOUND-VOICE: the RED low battery banner at the last level (owner 30
  /// Dec, Rules decisions line 32: 5 % and below), the same red in both
  /// modes, the colour of his picture battery-red-example.png. The words
  /// stay [batteryBannerInk] white: 5.2:1 on it.
  final Color batteryBannerCritical;

  static const light = _moveraLight;

  /// PROPOSAL: see the class comment.
  static const dark = _moveraDark;

  /// The tokens of the theme around [context] (light when none is set).
  static MoveraTokens of(BuildContext context) =>
      Theme.of(context).extension<MoveraTokens>() ?? light;

  /// A copy with every token kept. To change some tokens: [copyWithColors]
  /// (movera_tokens_values.dart, for the file size rule).
  @override
  MoveraTokens copyWith() => copyWithColors();

  /// A mode change snaps at the middle (Fable 30 Dec: web size).
  @override
  MoveraTokens lerp(ThemeExtension<MoveraTokens>? other, double t) =>
      other is MoveraTokens && t >= .5 ? other : this;
}
