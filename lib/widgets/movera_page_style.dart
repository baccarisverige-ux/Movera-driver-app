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

  /// The next-trip card's icon. Dark: PROPOSAL (hue lifted to 4.5:1).
  final Color nextBlue;

  static const light = _moveraLight;

  /// PROPOSAL: see the class comment.
  static const dark = _moveraDark;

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
    Color? schedTabs,
    Color? ridePillGrey,
    Color? ridePillGreen,
    Color? ridePillGreenText,
    Color? rideRailDots,
    Color? schedNoteBody,
    Color? historyTabs,
    Color? detailInk,
    Color? detailMuted,
    Color? detailTile,
    Color? detailLine,
    Color? detailChip,
    Color? detailGreen,
    Color? detailRed,
    Color? detailRail,
    Color? legacyTitle,
    Color? legacySubtitle,
    Color? legacyLabel,
    Color? legacyNote,
    Color? legacyTile,
    Color? legacyDivider,
    Color? legacyDone,
    Color? legacyDoneFill,
    Color? promoGrey,
    Color? promoChipBlue,
    Color? promoChipBlueText,
    Color? promoChipGrey,
    Color? promoTrack,
    Color? logsTrack,
    Color? destQuiet,
    Color? destHint,
    Color? destClear,
    Color? destLine,
    Color? destChevron,
    Color? destGround,
    Color? queueBlue,
    Color? btnDisabledFill,
    Color? btnDisabledText,
    Color? doneGrey,
    Color? doneGreen,
    Color? doneEarly,
    Color? doneStarOff,
    Color? radarNew,
    Color? feeInk,
    Color? feeMuted,
    Color? feeFaint,
    Color? feeScale,
    Color? feeTile,
    Color? feeTrack,
    Color? feeStepLine,
    Color? feeDone,
    Color? feePage,
    Color? feeAddPhoto,
    Color? feeOnInk,
    Color? feeOff,
    Color? feeOffText,
    Color? feeLink,
    Color? feeLinkChevron,
    Color? contentInk,
    Color? contentMuted,
    Color? contentGround,
    Color? contentCard,
    Color? contentLine,
    Color? contentRed,
    Color? contentOnInk,
    Color? termsMuted,
    Color? staleGround,
    Color? staleInk,
    Color? bannerGround,
    Color? slateInk,
    Color? slateMuted,
    Color? safeOkTint,
    Color? safeBadTint,
    Color? safeOkText,
    Color? safeBadText,
    Color? safeBadIcon,
    Color? safeRowIcon,
    Color? safeChevron,
    Color? safeHandle,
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
      schedTabs: schedTabs ?? this.schedTabs,
      ridePillGrey: ridePillGrey ?? this.ridePillGrey,
      ridePillGreen: ridePillGreen ?? this.ridePillGreen,
      ridePillGreenText: ridePillGreenText ?? this.ridePillGreenText,
      rideRailDots: rideRailDots ?? this.rideRailDots,
      schedNoteBody: schedNoteBody ?? this.schedNoteBody,
      historyTabs: historyTabs ?? this.historyTabs,
      detailInk: detailInk ?? this.detailInk,
      detailMuted: detailMuted ?? this.detailMuted,
      detailTile: detailTile ?? this.detailTile,
      detailLine: detailLine ?? this.detailLine,
      detailChip: detailChip ?? this.detailChip,
      detailGreen: detailGreen ?? this.detailGreen,
      detailRed: detailRed ?? this.detailRed,
      detailRail: detailRail ?? this.detailRail,
      legacyTitle: legacyTitle ?? this.legacyTitle,
      legacySubtitle: legacySubtitle ?? this.legacySubtitle,
      legacyLabel: legacyLabel ?? this.legacyLabel,
      legacyNote: legacyNote ?? this.legacyNote,
      legacyTile: legacyTile ?? this.legacyTile,
      legacyDivider: legacyDivider ?? this.legacyDivider,
      legacyDone: legacyDone ?? this.legacyDone,
      legacyDoneFill: legacyDoneFill ?? this.legacyDoneFill,
      promoGrey: promoGrey ?? this.promoGrey,
      promoChipBlue: promoChipBlue ?? this.promoChipBlue,
      promoChipBlueText: promoChipBlueText ?? this.promoChipBlueText,
      promoChipGrey: promoChipGrey ?? this.promoChipGrey,
      promoTrack: promoTrack ?? this.promoTrack,
      logsTrack: logsTrack ?? this.logsTrack,
      destQuiet: destQuiet ?? this.destQuiet,
      destHint: destHint ?? this.destHint,
      destClear: destClear ?? this.destClear,
      destLine: destLine ?? this.destLine,
      destChevron: destChevron ?? this.destChevron,
      destGround: destGround ?? this.destGround,
      queueBlue: queueBlue ?? this.queueBlue,
      btnDisabledFill: btnDisabledFill ?? this.btnDisabledFill,
      btnDisabledText: btnDisabledText ?? this.btnDisabledText,
      doneGrey: doneGrey ?? this.doneGrey,
      doneGreen: doneGreen ?? this.doneGreen,
      doneEarly: doneEarly ?? this.doneEarly,
      doneStarOff: doneStarOff ?? this.doneStarOff,
      radarNew: radarNew ?? this.radarNew,
      feeInk: feeInk ?? this.feeInk,
      feeMuted: feeMuted ?? this.feeMuted,
      feeFaint: feeFaint ?? this.feeFaint,
      feeScale: feeScale ?? this.feeScale,
      feeTile: feeTile ?? this.feeTile,
      feeTrack: feeTrack ?? this.feeTrack,
      feeStepLine: feeStepLine ?? this.feeStepLine,
      feeDone: feeDone ?? this.feeDone,
      feePage: feePage ?? this.feePage,
      feeAddPhoto: feeAddPhoto ?? this.feeAddPhoto,
      feeOnInk: feeOnInk ?? this.feeOnInk,
      feeOff: feeOff ?? this.feeOff,
      feeOffText: feeOffText ?? this.feeOffText,
      feeLink: feeLink ?? this.feeLink,
      feeLinkChevron: feeLinkChevron ?? this.feeLinkChevron,
      contentInk: contentInk ?? this.contentInk,
      contentMuted: contentMuted ?? this.contentMuted,
      contentGround: contentGround ?? this.contentGround,
      contentCard: contentCard ?? this.contentCard,
      contentLine: contentLine ?? this.contentLine,
      contentRed: contentRed ?? this.contentRed,
      contentOnInk: contentOnInk ?? this.contentOnInk,
      termsMuted: termsMuted ?? this.termsMuted,
      staleGround: staleGround ?? this.staleGround,
      staleInk: staleInk ?? this.staleInk,
      bannerGround: bannerGround ?? this.bannerGround,
      slateInk: slateInk ?? this.slateInk,
      slateMuted: slateMuted ?? this.slateMuted,
      safeOkTint: safeOkTint ?? this.safeOkTint,
      safeBadTint: safeBadTint ?? this.safeBadTint,
      safeOkText: safeOkText ?? this.safeOkText,
      safeBadText: safeBadText ?? this.safeBadText,
      safeBadIcon: safeBadIcon ?? this.safeBadIcon,
      safeRowIcon: safeRowIcon ?? this.safeRowIcon,
      safeChevron: safeChevron ?? this.safeChevron,
      safeHandle: safeHandle ?? this.safeHandle,
      nextBlue: nextBlue ?? this.nextBlue,
    );
  }

  /// A mode change snaps at the middle (Fable 30 Dec: web size).
  @override
  MoveraTokens lerp(ThemeExtension<MoveraTokens>? other, double t) =>
      other is MoveraTokens && t >= .5 ? other : this;
}
