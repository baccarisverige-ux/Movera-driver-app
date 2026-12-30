import 'package:flutter/material.dart';

/// Dark mode G5 (plan DARK-MODE-DRIVER-PLAN-2026-12-30, Fable 2026-12-30):
/// the colours of the support, chat and call screens that have no
/// MoveraTokens token with the same light value.
///
/// One name per MEANING. LIGHT = today's exact value, so nothing looks
/// different in light. Every DARK value is a PROPOSAL, by the rules the
/// Fable gave for G4 (owner sees the pictures: "keep it or change it?"):
/// - white words on a ground that stays coloured: fixed in both modes;
/// - a black button, or a chosen chip on ink: turned round (F1F2F7 ground,
///   111518 words);
/// - page ground: surface 111518; cards, bars, panels, sheets: 1C242C;
/// - neutral tiles, fields, chips, tracks and lines: 303A3F;
/// - tinted grounds: the dark token of that hue at 16 % over 1C242C (blue
///   18354E, green 203734), their words the same hue made lighter to 4.5:1;
/// - dark words F1F2F7, grey words B4B8C0, light labels and hints 8E939C;
/// - error DC665D, blue words 058CFF.
/// Shadows stay as they are (they hardly show on dark).
///
/// Read them with `SupportColours.of(context)`: the light or the dark set
/// by the theme's brightness.
@immutable
class SupportColours {
  const SupportColours._({
    required this.ink,
    required this.mine,
    required this.bubble,
    required this.meta,
    required this.tick,
    required this.ring,
    required this.choiceLine,
    required this.cardText,
    required this.blue,
    required this.faceLetter,
    required this.dot,
    required this.field,
    required this.hint,
    required this.send,
    required this.sendOff,
    required this.sendOffInk,
    required this.panel,
    required this.robotGround,
    required this.typingDot,
    required this.away,
    required this.moveraMark,
    required this.moveraMarkGround,
    required this.error,
    required this.rateOffGround,
    required this.rateOffInk,
    required this.starOn,
    required this.starOff,
    required this.localSheet,
    required this.localHandle,
    required this.localInk,
    required this.localButton,
    required this.onLocalButton,
    required this.localHero,
    required this.onLocalHero,
    required this.localHeroSecond,
    required this.localField,
    required this.localFieldLine,
    required this.localGreen,
    required this.onLocalGreen,
    required this.localPage,
    required this.chipOpen,
    required this.chipOpenText,
    required this.chipClosed,
    required this.chipClosedText,
    required this.localGrey,
    required this.localChevron,
    required this.callInk,
    required this.callWords,
    required this.callButton,
    required this.callOffWords,
    required this.callFailed,
    required this.callEnd,
    required this.callAnswer,
    required this.onCallColour,
    required this.onCallInk,
    required this.callDisabled,
    required this.callPage,
    required this.callTop,
    required this.callFace,
    required this.chatToast,
    required this.onChatToast,
    required this.chipOnDark,
    required this.chipGround,
    required this.chipLine,
    required this.chatBar,
    required this.chatBarInk,
    required this.chatTile,
    required this.chatTheirs,
    required this.chatTheirsInk,
    required this.onBrand,
    required this.pickerLine,
    required this.pickerTile,
    required this.pickerBand,
    required this.pickerDayOff,
    required this.onPickerChosen,
  });

  // The support chat (SupportLook, approved pictures chat-normal-1).

  /// Main words.
  final Color ink;

  /// His own bubble; the round letter of a person (blue tint).
  final Color mine;

  /// Movera's bubble; the pill of a system line.
  final Color bubble;

  /// Times, second lines.
  final Color meta;

  /// The two ticks of a sent message.
  final Color tick;

  /// The ring of a card, a thin divider.
  final Color ring;

  /// The line of a choice that is not his.
  final Color choiceLine;

  /// The trip card's words and its round mark.
  final Color cardText;

  /// Blue words and the person's letter.
  final Color blue;

  /// The support person's initial on [mine] (dark: the blue lightened to
  /// 4.5:1 on that tint).
  final Color faceLetter;

  /// The unread dot; "Movera AI writes".
  final Color dot;

  /// The writing field.
  final Color field;

  /// The writing field's hint.
  final Color hint;

  /// The send button (blue tint).
  final Color send;

  /// The send button while nothing is written.
  final Color sendOff;

  /// Its arrow then.
  final Color sendOffInk;

  /// The top bar, the bottom panels and the cards (white today).
  final Color panel;

  /// Behind the AI robot picture.
  final Color robotGround;

  /// The three "writing" dots.
  final Color typingDot;

  /// The grey line under the name in the top bar.
  final Color away;

  /// Movera's green "M" of a message from Movera.
  final Color moveraMark;

  /// Its round ground (green tint).
  final Color moveraMarkGround;

  /// Error words (Colors.red today).
  final Color error;

  /// The rating button that cannot be pressed yet.
  final Color rateOffGround;

  /// Its words.
  final Color rateOffInk;

  /// A chosen star (fixed).
  final Color starOn;

  /// A star that is not chosen (a mark).
  final Color starOff;

  // The local support preview (support_inbox.dart).

  /// The new-message sheet.
  final Color localSheet;

  /// The sheet's handle.
  final Color localHandle;

  /// Its main words.
  final Color localInk;

  /// Its black buttons.
  final Color localButton;

  /// The words on [localButton].
  final Color onLocalButton;

  /// The dark top card (stays dark, white words on it).
  final Color localHero;

  /// The words on [localHero] (fixed).
  final Color onLocalHero;

  /// Its second line (fixed).
  final Color localHeroSecond;

  /// A field of the sheet.
  final Color localField;

  /// A field's line.
  final Color localFieldLine;

  /// Movera's green: the focus line, the round support mark (fixed).
  final Color localGreen;

  /// The mark on [localGreen] (fixed).
  final Color onLocalGreen;

  /// The page.
  final Color localPage;

  /// An open conversation's chip (green tint).
  final Color chipOpen;

  /// Its words.
  final Color chipOpenText;

  /// A closed conversation's chip.
  final Color chipClosed;

  /// Its words.
  final Color chipClosedText;

  /// Grey words of a conversation card.
  final Color localGrey;

  /// A card's chevron.
  final Color localChevron;

  // The in-app call (call_screen.dart).

  /// Main words; a round button when it is on.
  final Color callInk;

  /// Second words, button labels.
  final Color callWords;

  /// A round button.
  final Color callButton;

  /// A button that cannot be used.
  final Color callOffWords;

  /// "Call failed".
  final Color callFailed;

  /// End and Decline (fixed, white mark).
  final Color callEnd;

  /// Answer (fixed, white mark).
  final Color callAnswer;

  /// The mark on [callEnd] and [callAnswer] (fixed).
  final Color onCallColour;

  /// The mark on a button that is on ([callInk] ground).
  final Color onCallInk;

  /// TripCallScreen.disabledColor.
  final Color callDisabled;

  /// The page.
  final Color callPage;

  /// The light blue at the top of the page.
  final Color callTop;

  /// The round face of who he calls.
  final Color callFace;

  // The trip chat (chat.dart, chat_g92.dart, chat_look.dart, appbar.dart).

  /// The dark call notice and the "not sent" bar (fixed).
  final Color chatToast;

  /// Their words (fixed).
  final Color onChatToast;

  /// A quick reply on a dark panel (fixed).
  final Color chipOnDark;

  /// A quick reply chip.
  final Color chipGround;

  /// Its line.
  final Color chipLine;

  /// The white bar under the trip chat (field and Send).
  final Color chatBar;

  /// The words and back arrow of the older chat app bar (unused today).
  final Color chatBarInk;

  /// A grey box on the white chat page: the call notice line, the header
  /// line, the message field.
  final Color chatTile;

  /// The other side's message bubble (see the class comment on bubbles).
  final Color chatTheirs;

  /// Its words.
  final Color chatTheirsInk;

  /// White on the brand blue (his bubble, the send button): fixed, as the
  /// blue page buttons.
  final Color onBrand;

  // The trip picker (trip_picker_page.dart).

  /// Its lines.
  final Color pickerLine;

  /// The round car tile of a trip row.
  final Color pickerTile;

  /// The days between the first and last chosen day (blue tint).
  final Color pickerBand;

  /// A day that cannot be chosen.
  final Color pickerDayOff;

  /// Words on a chosen chip or day (its ground is the ink).
  final Color onPickerChosen;

  static const light = SupportColours._(
    ink: Color(0xFF161A22),
    mine: Color(0xFFE6F3FF),
    bubble: Color(0xFFF4F5F8),
    meta: Color(0xFF6E7683),
    tick: Color(0xFF7DB9F0),
    ring: Color(0xFFEDF0F4),
    choiceLine: Color(0xFFE1E5EB),
    cardText: Color(0xFF3E4550),
    blue: Color(0xFF0573E0),
    faceLetter: Color(0xFF0573E0),
    dot: Color(0xFF048BFF),
    field: Color(0xFFF1F4F8),
    hint: Color(0xFF8A93A0),
    send: Color(0xFFD9EDFF),
    sendOff: Color(0xFFF1F3F6),
    sendOffInk: Color(0xFFA3ABB7),
    panel: Color(0xFFFFFFFF),
    robotGround: Color(0xFFF0F1F5),
    typingDot: Color(0xFF8FA0B5),
    away: Color(0xFF737984),
    moveraMark: Color(0xFF1C6B45),
    moveraMarkGround: Color(0xFFEAF5EF),
    error: Color(0xFFF44336),
    rateOffGround: Color(0xFFE4E9F0),
    rateOffInk: Color(0xFF98A1AE),
    starOn: Color(0xFFF2A12E),
    starOff: Color(0xFFA9B4C2),
    localSheet: Color(0xFFF8F9FA),
    localHandle: Color(0xFFD2D8DC),
    localInk: Color(0xFF20282E),
    localButton: Color(0xFF202A30),
    onLocalButton: Color(0xFFFFFFFF),
    localHero: Color(0xFF202A30),
    onLocalHero: Color(0xFFFFFFFF),
    localHeroSecond: Color(0xFFBFC8CD),
    localField: Color(0xFFFFFFFF),
    localFieldLine: Color(0xFFE1E5E7),
    localGreen: Color(0xFF2FBE7B),
    onLocalGreen: Color(0xFFFFFFFF),
    localPage: Color(0xFFFFFFFF),
    chipOpen: Color(0xFFE7F6EF),
    chipOpenText: Color(0xFF16895B),
    chipClosed: Color(0xFFF0F2F3),
    chipClosedText: Color(0xFF758087),
    localGrey: Color(0xFF6F7B82),
    localChevron: Color(0xFFABB3B8),
    callInk: Color(0xFF1B1C20),
    callWords: Color(0xFF5C656C),
    callButton: Color(0xFFF1F2F7),
    callOffWords: Color(0xFF9AA1AD),
    callFailed: Color(0xFFD93A2F),
    callEnd: Color(0xFFE8493F),
    callAnswer: Color(0xFF2E7D32),
    onCallColour: Color(0xFFFFFFFF),
    onCallInk: Color(0xFFFFFFFF),
    callDisabled: Color(0xFFE9ECF2),
    callPage: Color(0xFFFFFFFF),
    callTop: Color(0xFFF4F9FF),
    callFace: Color(0xFFFFFFFF),
    chatToast: Color(0xFF252E3A),
    onChatToast: Color(0xFFFFFFFF),
    chipOnDark: Color(0xFF2E3942),
    chipGround: Color(0xFFFFFFFF),
    chipLine: Color(0xFFDADDE4),
    chatBar: Color(0xFFFFFFFF),
    chatBarInk: Color(0xFF333333),
    chatTile: Color(0xFFF1F2F7),
    chatTheirs: Color(0xFFF1F2F7),
    chatTheirsInk: Color(0xFF1B1C20),
    onBrand: Color(0xFFFFFFFF),
    pickerLine: Color(0xFFE9EBEF),
    pickerTile: Color(0xFFEEF0F4),
    pickerBand: Color(0xFFE1F0FF),
    pickerDayOff: Color(0xFFB9BEC7),
    onPickerChosen: Color(0xFFFFFFFF),
  );

  /// PROPOSAL: see the class comment.
  static const dark = SupportColours._(
    ink: Color(0xFFF1F2F7),
    mine: Color(0xFF18354E),
    bubble: Color(0xFF303A3F),
    meta: Color(0xFFB4B8C0),
    tick: Color(0xFF7DB9F0),
    ring: Color(0xFF303A3F),
    choiceLine: Color(0xFF303A3F),
    cardText: Color(0xFFB4B8C0),
    blue: Color(0xFF058CFF),
    faceLetter: Color(0xFF30A0FF),
    dot: Color(0xFF058CFF),
    field: Color(0xFF303A3F),
    hint: Color(0xFFB4B8C0),
    send: Color(0xFF18354E),
    sendOff: Color(0xFF303A3F),
    sendOffInk: Color(0xFF8E939C),
    panel: Color(0xFF1C242C),
    robotGround: Color(0xFF303A3F),
    typingDot: Color(0xFF8E939C),
    away: Color(0xFFB4B8C0),
    moveraMark: Color(0xFF39AF68),
    moveraMarkGround: Color(0xFF203734),
    error: Color(0xFFDC665D),
    rateOffGround: Color(0xFF303A3F),
    rateOffInk: Color(0xFFB4B8C0),
    starOn: Color(0xFFF2A12E),
    starOff: Color(0xFF5B5F68),
    localSheet: Color(0xFF1C242C),
    localHandle: Color(0xFF303A3F),
    localInk: Color(0xFFF1F2F7),
    localButton: Color(0xFFF1F2F7),
    onLocalButton: Color(0xFF111518),
    localHero: Color(0xFF202A30),
    onLocalHero: Color(0xFFFFFFFF),
    localHeroSecond: Color(0xFFBFC8CD),
    localField: Color(0xFF303A3F),
    localFieldLine: Color(0xFF303A3F),
    localGreen: Color(0xFF2FBE7B),
    onLocalGreen: Color(0xFFFFFFFF),
    localPage: Color(0xFF111518),
    chipOpen: Color(0xFF203734),
    chipOpenText: Color(0xFF39AF68),
    chipClosed: Color(0xFF303A3F),
    chipClosedText: Color(0xFFB4B8C0),
    localGrey: Color(0xFFB4B8C0),
    localChevron: Color(0xFF8E939C),
    callInk: Color(0xFFF1F2F7),
    callWords: Color(0xFFB4B8C0),
    callButton: Color(0xFF303A3F),
    callOffWords: Color(0xFF8E939C),
    callFailed: Color(0xFFDC665D),
    callEnd: Color(0xFFE8493F),
    callAnswer: Color(0xFF2E7D32),
    onCallColour: Color(0xFFFFFFFF),
    onCallInk: Color(0xFF111518),
    callDisabled: Color(0xFF303A3F),
    callPage: Color(0xFF111518),
    callTop: Color(0xFF18354E),
    // The person picture has its own white ground: it stays light.
    callFace: Color(0xFFFFFFFF),
    chatToast: Color(0xFF252E3A),
    onChatToast: Color(0xFFFFFFFF),
    chipOnDark: Color(0xFF2E3942),
    chipGround: Color(0xFF1C242C),
    chipLine: Color(0xFF303A3F),
    chatBar: Color(0xFF1C242C),
    chatBarInk: Color(0xFFF1F2F7),
    chatTile: Color(0xFF303A3F),
    chatTheirs: Color(0xFF303A3F),
    chatTheirsInk: Color(0xFFF1F2F7),
    onBrand: Color(0xFFFFFFFF),
    pickerLine: Color(0xFF303A3F),
    pickerTile: Color(0xFF303A3F),
    pickerBand: Color(0xFF18354E),
    pickerDayOff: Color(0xFF8E939C),
    onPickerChosen: Color(0xFF111518),
  );

  /// The soft shadow of the top bar and the bottom panels (both modes).
  static const shadow = Color(0x141C355E);

  /// The soft shadow under a card (both modes).
  static const cardShadow = Color(0x0A1C355E);

  /// The set of the theme around [context].
  static SupportColours of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
