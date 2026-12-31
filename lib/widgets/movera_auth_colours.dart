import 'package:flutter/material.dart';

/// Dark mode G6 (plan DARK-MODE-DRIVER-PLAN-2026-12-30): the colours of the
/// sign-in flow ("ink and green", [AuthColors] in
/// lib/presentation/driver/auth/widgets/auth_style.dart), the sign-up steps
/// and the documents, by the brightness of the theme around them. Sign-in
/// is shown before a driver is signed in: Auto with no position then follows
/// the phone's own setting, so it reads in both.
///
/// [light] is exactly today's colour of each field. [dark] is a PROPOSAL
/// (the Fable's rules: page 111518, cards 1C242C, tiles and lines 303A3F,
/// text F1F2F7, grey B4B8C0, a black button turned round). The drawn
/// sign-in scene and pictures with their own white ground stay light; the
/// colours they draw with are not here.
@immutable
class AuthPalette {
  const AuthPalette._({
    required this.ground,
    required this.card,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.green,
    required this.field,
    required this.line,
    required this.underline,
    required this.stepIdle,
    required this.stepDone,
    required this.stepText,
    required this.noteGround,
    required this.noteText,
    required this.error,
    required this.disabled,
    required this.disabledText,
    required this.buttonTop,
    required this.buttonBottom,
    required this.onButton,
    required this.soonLine,
    required this.soon,
    required this.divider,
    required this.hint,
    required this.checkLine,
    required this.amberGround,
    required this.bioInk,
    required this.bioGrey,
    required this.onBioInk,
    required this.bioPage,
    required this.bioTile,
    required this.bioText,
    required this.bioChevron,
    required this.tile,
    required this.photoLine,
    required this.boxField,
    required this.amber,
    required this.carInk,
    required this.carBorder,
    required this.carChip,
    required this.carHint,
    required this.carDisabled,
    required this.carDisabledText,
    required this.detailsField,
    required this.detailsHint,
    required this.docGreen,
    required this.docGrey,
    required this.docGreyDot,
    required this.docBlack,
    required this.docRed,
    required this.docChevron,
    required this.page,
    required this.tagGreen,
    required this.tagGreenText,
    required this.solarInk,
    required this.docsInk,
    required this.docsMuted,
    required this.docsLine,
    required this.docsGreen,
    required this.docsTile,
    required this.docsTrack,
    required this.docsAmber,
    required this.docsRed,
    required this.docsChevron,
    required this.docCardLine,
    required this.amberLine,
    required this.grip,
    required this.chosenLine,
    required this.idleLine,
    required this.plainRed,
    required this.providerTag,
    required this.chosenCard,
    required this.radioOff,
    required this.gripSoft,
    required this.rowLine,
    required this.soonGround,
    required this.vehInk,
    required this.vehLine,
    required this.vehError,
    required this.vehRed,
    required this.removeGround,
    required this.vehGreen,
    required this.vehBlue,
    required this.vehTile,
    required this.vehIcon,
    required this.vehChevron,
    required this.sheetInk,
    required this.sheetPill,
    required this.fleetGrey,
    required this.dotOff,
    required this.bandSentence,
    required this.pickerRing,
    required this.pickerName,
  });

  /// The cool pale page.
  final Color ground;

  /// The white sign-in card, sheets and white buttons.
  final Color card;

  /// Text, the wordmark, the pin.
  final Color ink;

  /// Second lines.
  final Color muted;

  /// Small notes.
  final Color faint;

  /// The accent word of a headline, the resend timer, links.
  final Color green;

  /// A filled input.
  final Color field;

  /// The line of a card or a chip.
  final Color line;

  /// The underline of a resting input.
  final Color underline;

  /// A step still to come.
  final Color stepIdle;

  /// A step done.
  final Color stepDone;

  /// The "step 2 of 4" words.
  final Color stepText;

  /// Quiet grey for notes and chips.
  final Color noteGround;

  /// Their words.
  final Color noteText;

  /// An error under an input.
  final Color error;

  /// A primary button that cannot be used.
  final Color disabled;

  /// Its words.
  final Color disabledText;

  /// The black primary button (a soft top-to-bottom shade).
  final Color buttonTop;
  final Color buttonBottom;

  /// Words and marks on it.
  final Color onButton;

  /// The line of a "coming soon" choice.
  final Color soonLine;

  /// Its "coming soon" word.
  final Color soon;

  /// The "or" dividers.
  final Color divider;

  /// The hint in an empty input.
  final Color hint;

  /// The line of an empty tick box.
  final Color checkLine;

  /// The amber note "you were signed out".
  final Color amberGround;

  /// The Face ID screens' black: titles, the glyph, the black button.
  final Color bioInk;

  /// Their grey line.
  final Color bioGrey;

  /// Words on the black button.
  final Color onBioInk;

  /// Their white page.
  final Color bioPage;

  /// The very light grey choice cards.
  final Color bioTile;

  /// The second line of a choice card and the privacy text.
  final Color bioText;

  /// The chevron of a choice card.
  final Color bioChevron;

  /// A grey tile on a white band: an SMS code box not being typed in, a
  /// photo box, the empty profile photo (the page kit's grey).
  final Color tile;

  /// The line around a document photo box.
  final Color photoLine;

  /// The boxed field of the account screens (AccountStyle).
  final Color boxField;

  /// Their amber word (waiting, expiring).
  final Color amber;

  /// Car form (CarFormStyle): its black, words and chosen chip.
  final Color carInk;

  /// Car form: a field's line.
  final Color carBorder;

  /// Car form: a chip's line.
  final Color carChip;

  /// Car form: hints and grey words.
  final Color carHint;

  /// Car form: a button that cannot be used.
  final Color carDisabled;

  /// Car form: its words.
  final Color carDisabledText;

  /// Details step (DetailsStyle): its soft grey box.
  final Color detailsField;

  /// Details step: the hint in a box.
  final Color detailsHint;

  /// Document row: approved.
  final Color docGreen;

  /// Document row: in review, waiting.
  final Color docGrey;

  /// Document row: their dot.
  final Color docGreyDot;

  /// Document row: the title, needed and expiring.
  final Color docBlack;

  /// Document row: rejected, expired.
  final Color docRed;

  /// Document row: its chevron.
  final Color docChevron;

  /// A white page (sign-up, details, documents).
  final Color page;

  /// A small green tag's ground (saved).
  final Color tagGreen;

  /// Its words.
  final Color tagGreenText;

  /// The sign-up Solar icons' own ink (SolarIcon with no colour).
  final Color solarInk;

  /// The demo documents list (DriverDocuments): its ink.
  final Color docsInk;

  /// Its grey words.
  final Color docsMuted;

  /// Its lines.
  final Color docsLine;

  /// Approved, and the progress bar.
  final Color docsGreen;

  /// Its grey note box.
  final Color docsTile;

  /// The progress bar's track.
  final Color docsTrack;

  /// In review.
  final Color docsAmber;

  /// Needed.
  final Color docsRed;

  /// Its chevron.
  final Color docsChevron;

  /// The live documents card's line.
  final Color docCardLine;

  /// The line round an amber note (camera blocked).
  final Color amberLine;

  /// A sheet's grip.
  final Color grip;

  /// The line round a chosen row (country).
  final Color chosenLine;

  /// The line round a row not chosen.
  final Color idleLine;

  /// A plain error word (Material red today).
  final Color plainRed;

  /// The 'from Apple/Google' tag's ground.
  final Color providerTag;

  /// A chosen account-type card.
  final Color chosenCard;

  /// A radio not chosen.
  final Color radioOff;

  /// The details sheet's grip.
  final Color gripSoft;

  /// A picker row's line.
  final Color rowLine;

  /// A 'soon' tag's ground (its words are soon).
  final Color soonGround;

  /// Vehicle documents and photo pages: their ink.
  final Color vehInk;

  /// Their lines.
  final Color vehLine;

  /// Add vehicle: an error word.
  final Color vehError;

  /// Remove vehicle: its red word on removeGround.
  final Color vehRed;

  /// The remove-vehicle button's ground (DC665D reads 4.5 on it).
  final Color removeGround;

  /// A done note.
  final Color vehGreen;

  /// A to-do note.
  final Color vehBlue;

  /// The photo box.
  final Color vehTile;

  /// Its camera icon.
  final Color vehIcon;

  /// A row's chevron.
  final Color vehChevron;

  /// The virtual session sheet's words.
  final Color sheetInk;

  /// Its state pill.
  final Color sheetPill;

  /// A fleet car row's grey words (plate, colour, seats, categories).
  final Color fleetGrey;

  /// A driver offline (My fleet's dot).
  final Color dotOff;

  /// Whole sentences in a white band (bandSentence).
  final Color bandSentence;

  /// The ring round a car-colour dot (1 px).
  final Color pickerRing;

  /// A car colour's name under its dot.
  final Color pickerName;

  static const light = AuthPalette._(
    ground: Color(0xFFEEF1E8),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF111214),
    muted: Color(0xFF65716B),
    faint: Color(0xFF676F6B),
    green: Color(0xFF147A50),
    field: Color(0xFFF1F4F2),
    line: Color(0xFFE1E7E3),
    underline: Color(0xFFD5DCD7),
    stepIdle: Color(0xFFDDE5DF),
    stepDone: Color(0xFF9BBEAA),
    stepText: Color(0xFF647069),
    noteGround: Color(0xFFF3F4F5),
    noteText: Color(0xFF3A3F3C),
    error: Color(0xFFB3261E),
    disabled: Color(0xFFF0F0F1),
    disabledText: Color(0xFFA6A7A9),
    buttonTop: Color(0xFF1C1C1E),
    buttonBottom: Color(0xFF050506),
    onButton: Color(0xFFFFFFFF),
    soonLine: Color(0xFFEDEFEA),
    soon: Color(0xFFB07A1A),
    divider: Color(0xFFE4EAE5),
    hint: Color(0xFF9AA79F),
    checkLine: Color(0xFFB8C4BC),
    amberGround: Color(0xFFFFF4E5),
    bioInk: Color(0xFF000000),
    bioGrey: Color(0xFF8E8E93),
    onBioInk: Color(0xFFFFFFFF),
    bioPage: Color(0xFFFFFFFF),
    bioTile: Color(0xFFF4F4F5),
    bioText: Color(0xFF4A524E),
    bioChevron: Color(0xFF9AA19D),
    tile: Color(0xFFF1F2F7),
    photoLine: Color(0xFFD5DCE6),
    boxField: Color(0xFFF6F7F5),
    amber: Color(0xFFB8740F),
    carInk: Color(0xFF000000),
    carBorder: Color(0xFFE3E3E3),
    carChip: Color(0xFFD6D6D6),
    carHint: Color(0xFF6B6B6B),
    carDisabled: Color(0xFFE6E6E6),
    carDisabledText: Color(0xFF8A8A8A),
    detailsField: Color(0xFFF5F7F4),
    detailsHint: Color(0xFF9AA49D),
    docGreen: Color(0xFF1F9D55),
    docGrey: Color(0xFF8A8A8A),
    docGreyDot: Color(0xFFB5B5B5),
    docBlack: Color(0xFF111111),
    docRed: Color(0xFFC8372D),
    docChevron: Color(0xFFB0B0B0),
    page: Color(0xFFFFFFFF),
    tagGreen: Color(0xFFE6F4EA),
    tagGreenText: Color(0xFF1E7B3A),
    solarInk: Color(0xFF12201C),
    docsInk: Color(0xFF111614),
    docsMuted: Color(0xFF7D898F),
    docsLine: Color(0xFFECEEEF),
    docsGreen: Color(0xFF1FA463),
    docsTile: Color(0xFFF4F6F6),
    docsTrack: Color(0xFFEDEFF0),
    docsAmber: Color(0xFFD08A1E),
    docsRed: Color(0xFFC2453A),
    docsChevron: Color(0xFFB4BBB8),
    docCardLine: Color(0xFFECECEC),
    amberLine: Color(0xFFF0D2A6),
    grip: Color(0xFFDDE0E6),
    chosenLine: Color(0xFF000000),
    idleLine: Color(0x42000000),
    plainRed: Color(0xFFF44336),
    providerTag: Color(0xFFE6F2EC),
    chosenCard: Color(0xFFF1F6F2),
    radioOff: Color(0xFFC7CFC9),
    gripSoft: Color(0xFFDDE3DE),
    rowLine: Color(0xFFEEF1EC),
    soonGround: Color(0xFFFBF1DD),
    vehInk: Color(0xFF252E3A),
    vehLine: Color(0xFFE6E8EA),
    vehError: Color(0xFFB84F3D),
    vehRed: Color(0xFFC4473A),
    removeGround: Color(0xFFF4F6F7),
    vehGreen: Color(0xFF1F7A4D),
    vehBlue: Color(0xFF3D5A80),
    vehTile: Color(0xFFF4F6F7),
    vehIcon: Color(0xFF8A949A),
    vehChevron: Color(0xFFB0B8BC),
    sheetInk: Color(0xFF1B1D21),
    sheetPill: Color(0xFFEFF0F5),
    fleetGrey: Color(0xFF666A73),
    dotOff: Color(0xFFB9BDC6),
    bandSentence: Color(0xFF3A3D44),
    pickerRing: Color(0x42000000),
    pickerName: Color(0xFF000000),
  );

  /// PROPOSAL: see the class comment.
  static const dark = AuthPalette._(
    ground: Color(0xFF111518),
    card: Color(0xFF1C242C),
    ink: Color(0xFFF1F2F7),
    muted: Color(0xFFB4B8C0),
    faint: Color(0xFFB4B8C0),
    green: Color(0xFF39AF68),
    field: Color(0xFF303A3F),
    line: Color(0xFF303A3F),
    underline: Color(0xFF303A3F),
    stepIdle: Color(0xFF303A3F),
    stepDone: Color(0xFF2F6B4E),
    stepText: Color(0xFFB4B8C0),
    noteGround: Color(0xFF303A3F),
    noteText: Color(0xFFF1F2F7),
    error: Color(0xFFDC665D),
    disabled: Color(0xFF303A3F),
    disabledText: Color(0xFFB4B8C0),
    buttonTop: Color(0xFFF1F2F7),
    buttonBottom: Color(0xFFF1F2F7),
    onButton: Color(0xFF111518),
    soonLine: Color(0xFF303A3F),
    soon: Color(0xFFD7890D),
    divider: Color(0xFF303A3F),
    hint: Color(0xFFB4B8C0),
    checkLine: Color(0xFF8E939C),
    amberGround: Color(0xFF363227),
    bioInk: Color(0xFFF1F2F7),
    bioGrey: Color(0xFFB4B8C0),
    onBioInk: Color(0xFF111518),
    bioPage: Color(0xFF111518),
    bioTile: Color(0xFF303A3F),
    bioText: Color(0xFFB4B8C0),
    bioChevron: Color(0xFF8E939C),
    tile: Color(0xFF303A3F),
    photoLine: Color(0xFF303A3F),
    boxField: Color(0xFF303A3F),
    amber: Color(0xFFD7890D),
    carInk: Color(0xFFF1F2F7),
    carBorder: Color(0xFF303A3F),
    carChip: Color(0xFF303A3F),
    carHint: Color(0xFFB4B8C0),
    carDisabled: Color(0xFF303A3F),
    carDisabledText: Color(0xFFB4B8C0),
    detailsField: Color(0xFF303A3F),
    detailsHint: Color(0xFFB4B8C0),
    docGreen: Color(0xFF39AF68),
    docGrey: Color(0xFFB4B8C0),
    docGreyDot: Color(0xFF8E939C),
    docBlack: Color(0xFFF1F2F7),
    docRed: Color(0xFFDC665D),
    docChevron: Color(0xFF8E939C),
    page: Color(0xFF111518),
    tagGreen: Color(0xFF203734),
    tagGreenText: Color(0xFF39AF68),
    solarInk: Color(0xFFF1F2F7),
    docsInk: Color(0xFFF1F2F7),
    docsMuted: Color(0xFFB4B8C0),
    docsLine: Color(0xFF303A3F),
    docsGreen: Color(0xFF39AF68),
    docsTile: Color(0xFF303A3F),
    docsTrack: Color(0xFF303A3F),
    docsAmber: Color(0xFFD7890D),
    docsRed: Color(0xFFDC665D),
    docsChevron: Color(0xFF8E939C),
    docCardLine: Color(0xFF303A3F),
    amberLine: Color(0xFF5A4A2A),
    grip: Color(0xFF303A3F),
    chosenLine: Color(0xFFF1F2F7),
    idleLine: Color(0xFF303A3F),
    plainRed: Color(0xFFDC665D),
    providerTag: Color(0xFF203734),
    chosenCard: Color(0xFF203734),
    radioOff: Color(0xFF8E939C),
    gripSoft: Color(0xFF303A3F),
    rowLine: Color(0xFF303A3F),
    soonGround: Color(0xFF363227),
    vehInk: Color(0xFFF1F2F7),
    vehLine: Color(0xFF303A3F),
    vehError: Color(0xFFDC665D),
    vehRed: Color(0xFFDC665D),
    removeGround: Color(0xFF1C242C),
    vehGreen: Color(0xFF39AF68),
    vehBlue: Color(0xFF058CFF),
    vehTile: Color(0xFF303A3F),
    vehIcon: Color(0xFF8E939C),
    vehChevron: Color(0xFF8E939C),
    sheetInk: Color(0xFFF1F2F7),
    sheetPill: Color(0xFF303A3F),
    fleetGrey: Color(0xFFB4B8C0),
    dotOff: Color(0xFF8E939C),
    bandSentence: Color(0xFFF1F2F7),
    pickerRing: Color(0xFFB4B8C0),
    pickerName: Color(0xFFF1F2F7),
  );

  /// The set of the theme around [context].
  static AuthPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
