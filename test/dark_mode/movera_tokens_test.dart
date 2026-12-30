import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/constants/appcolors.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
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

  test('G2: LIGHT is today exactly for the offer and ride sheets', () {
    final today = {
      'offerText': (l.offerText, const Color(0xFF55585F)),
      'offerQuiet': (l.offerQuiet, const Color(0xFF6F737B)),
      'offerDark': (l.offerDark, const Color(0xFF54575D)),
      'offerPale': (l.offerPale, const Color(0xFFF6F7FA)),
      'offerGone': (l.offerGone, const Color(0xFFF2F3F8)),
      'offerRingTrack': (l.offerRingTrack, const Color(0xFFD9DEE7)),
      'offerHandle': (l.offerHandle, const Color(0xFFCBCDD3)),
      'offerClose': (l.offerClose, const Color(0xFFF1F2F7)),
      'offerCloseOff': (l.offerCloseOff, const Color(0xFFB4B8BF)),
      'offerInk': (l.offerInk, const Color(0xFF111518)),
      'offerSub': (l.offerSub, const Color(0xFF5D646C)),
      'offerLabel': (l.offerLabel, const Color(0xFF8A9399)),
      'offerHairline': (l.offerHairline, const Color(0xFFEEF0F2)),
      'offerSoft': (l.offerSoft, const Color(0xFFF1F2F4)),
      'offerOff': (l.offerOff, const Color(0xFFA2AAB0)),
      'rideInk': (l.rideInk, const Color(0xFF1B1D21)),
      'rideText': (l.rideText, const Color(0xFF4A4D53)),
      'rideQuiet': (l.rideQuiet, const Color(0xFF6A7079)),
      'ridePale': (l.ridePale, const Color(0xFFE6F2FF)),
      'rideBlueText': (l.rideBlueText, const Color(0xFF0A78DC)),
      'rideGrip': (l.rideGrip, const Color(0xFF82878E)),
      'rideIcon': (l.rideIcon, const Color(0xFF3C4046)),
      'rideEdge': (l.rideEdge, const Color(0xFFD3D6DC)),
      'rideDot': (l.rideDot, const Color(0xFFB9BEC4)),
      'rideDivider': (l.rideDivider, const Color(0xFFDFE0E5)),
      'rideRoute': (l.rideRoute, const Color(0xFFC3CAD2)),
      'rideMessageIcon': (l.rideMessageIcon, const Color(0xFF5B6470)),
      'waitGround': (l.waitGround, const Color(0xFFF6F7F8)),
      'waitInk': (l.waitInk, const Color(0xFF1C242C)),
      'waitMuted': (l.waitMuted, const Color(0xFF7D898F)),
      'waitLine': (l.waitLine, const Color(0xFFE6E8EA)),
      'waitBlueText': (l.waitBlueText, const Color(0xFF0079E6)),
      'waitRed': (l.waitRed, const Color(0xFF9E2B33)),
      'waitGreen': (l.waitGreen, const Color(0xFF146B45)),
      'waitGreenSoft': (l.waitGreenSoft, const Color(0xFFE8F6EE)),
      'waitGreenLine': (l.waitGreenLine, const Color(0xFFBFE3CF)),
      'cancelGrip': (l.cancelGrip, const Color(0xFFC9CCD3)),
      'cancelGripSmall': (l.cancelGripSmall, const Color(0xFFD3D5D9)),
      'cancelText': (l.cancelText, const Color(0xFF5D636B)),
      'cancelInk': (l.cancelInk, const Color(0xFF2A2D32)),
      'cancelLabel': (l.cancelLabel, const Color(0xFF80868E)),
      'cancelLine': (l.cancelLine, const Color(0xFFE9EBEF)),
      'cancelDivider': (l.cancelDivider, const Color(0xFFE8EAEE)),
      'cancelMark': (l.cancelMark, const Color(0xFFB4B9C1)),
      'cancelGreen': (l.cancelGreen, const Color(0xFF1F8A4C)),
      'cancelGreenSoft': (l.cancelGreenSoft, const Color(0xFFD9F2E1)),
      'cancelMine': (l.cancelMine, const Color(0xFF2FB35C)),
      'askQuiet': (l.askQuiet, const Color(0xFF737984)),
      'askGrip': (l.askGrip, const Color(0xFFD3D6DD)),
      'askLine': (l.askLine, const Color(0xFFECEEF2)),
      'goneGround': (l.goneGround, const Color(0xFFF8FAF9)),
      'goneHandle': (l.goneHandle, const Color(0xFFD8DEDC)),
      'goneLine': (l.goneLine, const Color(0xFFE3E9E6)),
      'goneInk': (l.goneInk, const Color(0xFF202A31)),
      'goneMuted': (l.goneMuted, const Color(0xFF6D797F)),
      'goneDanger': (l.goneDanger, const Color(0xFF9B3B34)),
      'goneDangerSoft': (l.goneDangerSoft, const Color(0xFFF9E9E7)),
      'goneGreen': (l.goneGreen, const Color(0xFF247254)),
      'goneIcon': (l.goneIcon, const Color(0xFF526168)),
      'startGrip': (l.startGrip, const Color(0xFFDDE0E6)),
      'noteInk': (l.noteInk, const Color(0xFF33363D)),
      'finishGrip': (l.finishGrip, const Color(0xFFD0D2D8)),
      'routeMore': (l.routeMore, const Color(0xFF1B8A4C)),
      'routeMoreSoft': (l.routeMoreSoft, const Color(0xFFE4F6EB)),
      'routeBar': (l.routeBar, const Color(0xFFDADDE5)),
      'offlineRed': (l.offlineRed, const Color(0xFFB84F3D)),
      'offlineBorder': (l.offlineBorder, const Color(0xFFE8E8E8)),
      'optionsGround': (l.optionsGround, const Color(0xFFF7F9F8)),
      'cashLine': (l.cashLine, const Color(0xFFE8EAEE)),
      'cashGrey': (l.cashGrey, const Color(0xFF6F737B)),
      'cashOwe': (l.cashOwe, const Color(0xFFB4232C)),
      'cashDue': (l.cashDue, const Color(0xFF1E7A46)),
      'tripFill': (l.tripFill, const Color(0xFFF5F6F7)),
      'tripInk': (l.tripInk, const Color(0xFF15191E)),
      'tripMuted': (l.tripMuted, const Color(0xFF8A9298)),
      'tripRound': (l.tripRound, const Color(0xFFF1F2F4)),
      'rideCanvas': (l.rideCanvas, const Color(0xFFF4F6F7)),
      'rideSlate': (l.rideSlate, const Color(0xFF252E3A)),
      'rideCardLine': (l.rideCardLine, const Color(0xFFE5E9EB)),
      'cleanHandle': (l.cleanHandle, const Color(0xFFD9DDDB)),
      'cleanLine': (l.cleanLine, const Color(0xFFECEEEF)),
      'cleanInk': (l.cleanInk, const Color(0xFF111614)),
      'cleanDanger': (l.cleanDanger, const Color(0xFFC2453A)),
      'cleanSub': (l.cleanSub, const Color(0xFF8A9390)),
      'cleanChevron': (l.cleanChevron, const Color(0xFFB4BBB8)),
      'meterInk': (l.meterInk, const Color(0xFF12201C)),
      'meterMuted': (l.meterMuted, const Color(0xFF6B7470)),
      'meterLine': (l.meterLine, const Color(0xFFE6E8E7)),
      'meterWarn': (l.meterWarn, const Color(0xFF8A5A00)),
      'meterGround': (l.meterGround, const Color(0xFFF7F8F7)),
      'nextGround': (l.nextGround, const Color(0xFFF3F6FF)),
      'nextLine': (l.nextLine, const Color(0xFFD6E0FF)),
      'nextInk': (l.nextInk, const Color(0xFF303A3F)),
      'rollDotOff': (l.rollDotOff, const Color(0xFFCDD2D8)),
      'guestGrey': (l.guestGrey, const Color(0xFF6B7280)),
      'nextBlue': (l.nextBlue, const Color(0xFF3B5BDB)),
    };
    for (final e in today.entries) {
      expect(e.value.$1, e.value.$2, reason: e.key);
    }
  });

  test('G3: LIGHT is today exactly for the island and the route', () {
    expect(l.islandBlue, HomeIslandLook.blue);
    expect(l.islandGreen, HomeIslandLook.green);
    expect(l.islandFee, NoticeLook.feeGreen);
    expect(l.routeFar, DriverRouteStyle.destinationColor);
    // G7: the Profile card's rating and status (today's #4A4D55).
    expect(l.profileMeta, const Color(0xFF4A4D55));
    // G7: the dialogs (MoveraDialogTheme) and the biometric row, as today.
    expect(l.dialogInk, MoveraDialogTheme.ink);
    expect(l.dialogGreen, MoveraDialogTheme.green);
    expect(l.dialogMuted, MoveraDialogTheme.muted);
    expect(l.dialogBox, const Color(0xFFFFFFFF));
    expect(l.dialogOnInk, const Color(0xFFFFFFFF));
    expect(l.bioRowInk, const Color(0xFF252E3A));
    expect(l.mapWords, const Color(0xFF3F4A52));
    // Dark: the route's far end is the offer motion's light Movera green.
    expect(d.routeFar, DriverRouteStyle.pickupLight);
    expect(l.schedTabs, const Color(0xFFE2E5EC));
    expect(l.ridePillGrey, const Color(0xFFEEF0F4));
    expect(l.ridePillGreen, const Color(0xFFDDF1E5));
    expect(l.ridePillGreenText, const Color(0xFF256B41));
    expect(l.rideRailDots, const Color(0xFFC4C8D0));
    expect(l.schedNoteBody, const Color(0xFF6B717B));
    expect(l.historyTabs, const Color(0xFFE3E5EA));
    expect(l.detailInk, const Color(0xFF1F2933));
    expect(l.detailMuted, const Color(0xFF7C868D));
    expect(l.detailTile, const Color(0xFFF4F5F6));
    expect(l.detailLine, const Color(0xFFECEEF0));
    expect(l.detailChip, const Color(0xFFF1F2F3));
    expect(l.detailGreen, const Color(0xFF1C7C54));
    expect(l.detailRed, const Color(0xFFC2453A));
    expect(l.detailRail, const Color(0xFFB8BEC2));
    expect(l.legacyTitle, const Color(0xFF333333));
    expect(l.legacySubtitle, const Color(0xFF909090));
    expect(l.legacyLabel, const Color(0xFFA3A3A3));
    expect(l.legacyNote, const Color(0xFF7D898F));
    expect(l.legacyTile, const Color(0xFFF3F6FB));
    expect(l.legacyDivider, const Color(0xFFF9F9F9));
    expect(l.legacyDone, const Color(0xFF05663F));
    expect(l.legacyDoneFill, const Color(0xFFE6F4EC));
    expect(l.promoGrey, const Color(0xFF7A8090));
    expect(l.promoChipBlue, const Color(0xFFDCEBFF));
    expect(l.promoChipBlueText, const Color(0xFF0A66D6));
    expect(l.promoChipGrey, const Color(0xFFEEF0F4));
    expect(l.promoTrack, const Color(0xFFE8EAF0));
    expect(l.logsTrack, const Color(0xFFE6E8EE));
    expect(l.destQuiet, const Color(0xFF737984));
    expect(l.destHint, const Color(0xFF8B919C));
    expect(l.destClear, const Color(0xFF9298A3));
    expect(l.destLine, const Color(0xFFECEEF2));
    expect(l.destChevron, const Color(0xFFB4B9C2));
    expect(l.destGround, const Color(0xFFEFF0F5));
    expect(l.queueBlue, const Color(0xFF0088FF));
    expect(l.btnDisabledFill, const Color(0xFFE4E7E9));
    expect(l.btnDisabledText, const Color(0xFF8A9297));
    expect(l.doneGrey, const Color(0xFF6F737B));
    expect(l.doneGreen, const Color(0xFF2E9E5B));
    expect(l.doneEarly, const Color(0xFF7A5200));
    expect(l.doneStarOff, const Color(0xFFAAB0BB));
    expect(l.radarNew, const Color(0xFF0A6BD2));
    expect(l.feeInk, const Color(0xFF0B0B0C));
    expect(l.feeMuted, const Color(0xFF6B6B70));
    expect(l.feeFaint, const Color(0xFF8A8A90));
    expect(l.feeScale, const Color(0xFF9A9AA0));
    expect(l.feeTile, const Color(0xFFF4F4F6));
    expect(l.feeTrack, const Color(0xFFECECEF));
    expect(l.feeStepLine, const Color(0xFFDADADF));
    expect(l.feeDone, const Color(0xFF1E8E5A));
    expect(l.feePage, const Color(0xFFFFFFFF));
    expect(l.feeAddPhoto, const Color(0xFF3A3A3D));
    expect(l.feeOnInk, const Color(0xFFFFFFFF));
    expect(l.feeOff, const Color(0xFFD9D9DE));
    expect(l.feeOffText, const Color(0xFFFFFFFF));
    expect(l.feeLink, const Color(0xFF1F2933));
    expect(l.feeLinkChevron, const Color(0xFF7C868D));
    expect(l.contentInk, const Color(0xFF111614));
    expect(l.contentMuted, const Color(0xFF5D6A70));
    expect(l.contentGround, const Color(0xFFF9FBFA));
    expect(l.contentCard, const Color(0xFFFFFFFF));
    expect(l.contentLine, const Color(0xFFE5E9EB));
    expect(l.contentRed, const Color(0xFFCB424B));
    expect(l.contentOnInk, const Color(0xFFFFFFFF));
    expect(l.termsMuted, const Color(0xFF5D626C));
    expect(l.staleGround, const Color(0xFFFFF4D6));
    expect(l.staleInk, const Color(0xFF3D2E00));
    expect(l.bannerGround, const Color(0xFFFCFDFC));
    expect(l.slateInk, const Color(0xFF252E3A));
    expect(l.slateMuted, const Color(0xFF7D898F));
    expect(l.safeOkTint, const Color(0xFFE7F4EE));
    expect(l.safeBadTint, const Color(0xFFFCEEEE));
    expect(l.safeOkText, const Color(0xFF496158));
    expect(l.safeBadText, const Color(0xFF7A2E2A));
    expect(l.safeBadIcon, const Color(0xFFB3261E));
    expect(l.safeRowIcon, const Color(0xFF4D5A61));
    expect(l.safeChevron, const Color(0xFF98A3A8));
    expect(l.safeHandle, const Color(0xFFD6DDE0));
    expect(l.updHandle, const Color(0xFFD7DEDB));
    expect(l.updTint, const Color(0xFFE6F5EE));
    expect(l.updDismiss, const Color(0xFF66737A));
    expect(l.problemMuted, const Color(0xFF5E6461));
    expect(l.islandInk, const Color(0xFF111315));
    expect(l.islandTile, const Color(0xFFF1F3F5));
    expect(l.islandBorder, const Color(0xFFDADEE1));
    expect(l.locatingGround, const Color(0xFFEEF0F2));
    expect(l.locatingDot, const Color(0xFF8A939B));
    expect(l.locatingText, const Color(0xFF5F6B72));
    expect(l.todayLine, const Color(0xFFEDEFF0));
    expect(l.todayBorder, const Color(0xFFE7E9EA));
    expect(l.mapWait, const Color(0xFFE6EAED));
    expect(l.stopSquare, const Color(0xFF8E929C));
    expect(l.offerListLine, const Color(0xFF1B1C20));
    expect(l.sheetGround, const Color(0xFFF7F9F9));
    expect(l.versionLine, const Color(0xFFA9AEB8));
    expect(l.riderShareTint, const Color(0xFFE8F5EC));
    expect(l.islandFill, const Color(0xFFFFFFFF));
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
      // G2.
      'offerText': d.offerText,
      'offerQuiet': d.offerQuiet,
      'offerDark': d.offerDark,
      'offerInk': d.offerInk,
      'offerSub': d.offerSub,
      'offerLabel': d.offerLabel,
      'rideInk': d.rideInk,
      // G3 (the dark island, HomeIslandLook.darkWithApp).
      'islandBlue': d.islandBlue,
      'islandGreen': d.islandGreen,
      'islandFee': d.islandFee,
      // G7.
      'profileMeta': d.profileMeta,
      'dialogInk': d.dialogInk,
      'dialogGreen': d.dialogGreen,
      'dialogMuted': d.dialogMuted,
      'bioRowInk': d.bioRowInk,
      'mapWords': d.mapWords,
      'versionLine': d.versionLine,
      'locatingText': d.locatingText,
      'islandInk': d.islandInk,
      'problemMuted': d.problemMuted,
      'updDismiss': d.updDismiss,
      'safeBadText': d.safeBadText,
      'safeOkText': d.safeOkText,
      'slateMuted': d.slateMuted,
      'slateInk': d.slateInk,
      'staleInk': d.staleInk,
      'termsMuted': d.termsMuted,
      'contentRed': d.contentRed,
      'contentMuted': d.contentMuted,
      'contentInk': d.contentInk,
      'feeLink': d.feeLink,
      'feeAddPhoto': d.feeAddPhoto,
      'feeMuted': d.feeMuted,
      'feeInk': d.feeInk,
      'radarNew': d.radarNew,
      'doneEarly': d.doneEarly,
      'doneGreen': d.doneGreen,
      'doneGrey': d.doneGrey,
      'btnDisabledText': d.btnDisabledText,
      'queueBlue': d.queueBlue,
      'destHint': d.destHint,
      'destQuiet': d.destQuiet,
      'promoChipBlueText': d.promoChipBlueText,
      'promoGrey': d.promoGrey,
      'legacyDone': d.legacyDone,
      'legacyNote': d.legacyNote,
      'legacyLabel': d.legacyLabel,
      'legacySubtitle': d.legacySubtitle,
      'legacyTitle': d.legacyTitle,
      'detailRed': d.detailRed,
      'detailGreen': d.detailGreen,
      'detailMuted': d.detailMuted,
      'detailInk': d.detailInk,
      'schedNoteBody': d.schedNoteBody,
      'ridePillGreenText': d.ridePillGreenText,
      'rideText': d.rideText,
      'rideQuiet': d.rideQuiet,
      'rideBlueText': d.rideBlueText,
      'waitInk': d.waitInk,
      'waitMuted': d.waitMuted,
      'waitBlueText': d.waitBlueText,
      'waitRed': d.waitRed,
      'waitGreen': d.waitGreen,
      'cancelText': d.cancelText,
      'cancelInk': d.cancelInk,
      'cancelLabel': d.cancelLabel,
      'cancelGreen': d.cancelGreen,
      'cancelMine': d.cancelMine,
      'askQuiet': d.askQuiet,
      'goneInk': d.goneInk,
      'goneMuted': d.goneMuted,
      'goneDanger': d.goneDanger,
      'noteInk': d.noteInk,
      'routeMore': d.routeMore,
      'offlineRed': d.offlineRed,
      'cashGrey': d.cashGrey,
      'cashOwe': d.cashOwe,
      'cashDue': d.cashDue,
      'tripInk': d.tripInk,
      'tripMuted': d.tripMuted,
      'rideSlate': d.rideSlate,
      'cleanInk': d.cleanInk,
      'cleanDanger': d.cleanDanger,
      'cleanSub': d.cleanSub,
      'meterInk': d.meterInk,
      'meterMuted': d.meterMuted,
      'meterWarn': d.meterWarn,
      'nextInk': d.nextInk,
      'guestGrey': d.guestGrey,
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
    // G2: the trip cards' words on their grey ground.
    expect(contrastRatio(d.tripInk, d.tripFill), greaterThanOrEqualTo(4.5));
    expect(contrastRatio(d.tripMuted, d.tripFill), greaterThanOrEqualTo(4.5));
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
      contains('_red = MoveraSafetyColors.sos'),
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
    expect(l.copyWithColors(text: d.text).text, d.text);
    expect(l.copyWith().surface, l.surface);
  });

  test('the line between listed offers is 303A3F in dark (owner 30 Dec)', () {
    expect(MoveraTokens.dark.offerListLine, const Color(0xFF303A3F));
    expect(MoveraTokens.light.offerListLine, const Color(0xFF1B1C20));
  });
}
