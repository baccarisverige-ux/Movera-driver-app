import 'package:flutter/material.dart';

/// Dark mode G4 (plan DARK-MODE-DRIVER-PLAN-2026-12-30, Fable 2026-12-30):
/// the colours of the money screens (earnings, payouts, wallet, bank) that
/// have no MoveraTokens token with the same light value.
///
/// One name per MEANING. LIGHT = today's exact value, so nothing looks
/// different in light; where two screens use different light values for the
/// same meaning, they keep two names. Every DARK value is a PROPOSAL by the
/// Fable's rules (owner sees the pictures: "keep it or change it?"):
/// - white on a ground that stays coloured: white in both modes;
/// - black button / selected tab: turned round (F1F2F7 ground, 111518 text);
/// - page ground: surface 111518; card ground: surfaceRaised 1C242C;
/// - neutral tiles, chips, tracks, strips and lines: 303A3F;
/// - tinted grounds: the dark token of that hue at 16 % over 1C242C;
/// - dark text F1F2F7, grey text B4B8C0, light labels and hints 8E939C
///   (B4B8C0 where 8E939C does not reach 4.5:1);
/// - owe / error DC665D, due 339C5D, blue text 058CFF, amber text C17B0C.
///
/// Read them with `MoneyColours.of(context)`: the light or the dark set by
/// the theme's brightness.
@immutable
class MoneyColours {
  const MoneyColours._({
    required this.onPill,
    required this.inkButton,
    required this.onInkButton,
    required this.tabOn,
    required this.onTabOn,
    required this.pageGround,
    required this.cardGround,
    required this.payoutTile,
    required this.segmentTrack,
    required this.tabOff,
    required this.statsStrip,
    required this.paidChip,
    required this.paidChipText,
    required this.pauseGround,
    required this.statsPinGround,
    required this.payoutText,
    required this.partsText,
    required this.formInk,
    required this.fleetText,
    required this.statsText,
    required this.bankIcon,
    required this.payoutSubtle,
    required this.payoutMuted,
    required this.partsMuted,
    required this.moneyRowValue,
    required this.bankGreyText,
    required this.formMuted,
    required this.statsLabel,
    required this.statsSubtitle,
    required this.formHint,
    required this.statsDivider,
    required this.statsDash,
    required this.bankStatusPillGrey,
    required this.bankStatusPillRed,
    required this.payoutLine,
    required this.formLine,
    required this.owe,
    required this.formError,
    required this.due,
    required this.bankButtonText,
    required this.pauseText,
    required this.formTick,
    required this.activeTick,
  });

  /// White text on a status pill whose ground stays coloured (fixed).
  final Color onPill;

  /// The black Save button of Add bank account (its ground).
  final Color inkButton;

  /// The text on [inkButton].
  final Color onInkButton;

  /// The selected tab of Earning stats (its ground).
  final Color tabOn;

  /// The text and arrow on [tabOn].
  final Color onTabOn;

  /// A white page ground (Add bank account, Earning stats' bar).
  final Color pageGround;

  /// A white card ground (the payout week card, the segment's chosen half).
  final Color cardGround;

  /// The payout status chip (waiting).
  final Color payoutTile;

  /// The track of the Swedish / International segment.
  final Color segmentTrack;

  /// An Earning stats tab that is not chosen.
  final Color tabOff;

  /// The thin strip over Earning stats' list.
  final Color statsStrip;

  /// The paid payout chip (green tint).
  final Color paidChip;

  /// The words on [paidChip] ([due] did not reach 4.5:1 on it in dark).
  final Color paidChipText;

  /// The payout pause box (amber tint).
  final Color pauseGround;

  /// The round pickup / drop-off marks of Earning stats (blue tint).
  final Color statsPinGround;

  /// The payout week card's text.
  final Color payoutText;

  /// The Movera parts' amounts.
  final Color partsText;

  /// Add bank account's text, field values and icons.
  final Color formInk;

  /// "Your payouts go to …" (payout to fleet).
  final Color fleetText;

  /// Earning stats' text.
  final Color statsText;

  /// The bank icon of My bank's account row.
  final Color bankIcon;

  /// The payout card's second text (waiting chip).
  final Color payoutSubtle;

  /// The payout card's labels and chevron.
  final Color payoutMuted;

  /// The Movera parts' labels.
  final Color partsMuted;

  /// An amount at the end of a money row (default).
  final Color moneyRowValue;

  /// My bank's grey words (labels, the unit, the week lines).
  final Color bankGreyText;

  /// Add bank account's labels.
  final Color formMuted;

  /// Earning stats' "Pickup from" / "Drop off location".
  final Color statsLabel;

  /// Earning stats' second line.
  final Color statsSubtitle;

  /// Add bank account's empty-field hint.
  final Color formHint;

  /// The lines between Earning stats' rides.
  final Color statsDivider;

  /// The dotted line from pickup to drop-off of Earning stats (a mark in
  /// the ink colour).
  final Color statsDash;

  /// The grey ground of the bank row's status pill (fixed).
  final Color bankStatusPillGrey;

  /// The red ground of the bank row's "Rejected" pill (fixed).
  final Color bankStatusPillRed;

  /// The payout card's lines.
  final Color payoutLine;

  /// Add bank account's lines.
  final Color formLine;

  /// Money he owes on the payout card (minus).
  final Color owe;

  /// Add bank account's error words.
  final Color formError;

  /// Money due to him on the payout card (plus, paid chip text).
  final Color due;

  /// The bank row's Add / Change words.
  final Color bankButtonText;

  /// The payout pause box's words.
  final Color pauseText;

  /// Add bank account's tick (fixed).
  final Color formTick;

  /// The "payouts active" tick of My bank.
  final Color activeTick;

  static const light = MoneyColours._(
    onPill: Color(0xFFFFFFFF),
    inkButton: Color(0xFF111614),
    onInkButton: Color(0xFFFFFFFF),
    tabOn: Color(0xFF333333),
    onTabOn: Color(0xFFFFFFFF),
    pageGround: Color(0xFFFFFFFF),
    cardGround: Color(0xFFFFFFFF),
    payoutTile: Color(0xFFF4F5F6),
    segmentTrack: Color(0xFFF2F3F3),
    tabOff: Color(0xFFEDEDED),
    statsStrip: Color(0xFFFAFAFA),
    paidChip: Color(0xFFE7F4EC),
    paidChipText: Color(0xFF1E7A46),
    pauseGround: Color(0xFFFFF4E5),
    statsPinGround: Color(0xFFF3F6FB),
    payoutText: Color(0xFF1F2933),
    partsText: Color(0xFF12201C),
    formInk: Color(0xFF111614),
    fleetText: Color(0xFF252E3A),
    statsText: Color(0xFF333333),
    bankIcon: Color(0xFF3A3D45),
    payoutSubtle: Color(0xFF5F6B72),
    payoutMuted: Color(0xFF667178),
    partsMuted: Color(0xFF6B7470),
    moneyRowValue: Color(0xFF4A4D55),
    bankGreyText: Color(0xFF5E646F),
    formMuted: Color(0xFF8A9390),
    statsLabel: Color(0xFFA3A3A3),
    statsSubtitle: Color(0xFF909090),
    formHint: Color(0xFFB4BBB8),
    statsDivider: Color(0xFF909090),
    statsDash: Color(0xFF000000),
    bankStatusPillGrey: Color(0xFF6B7079),
    bankStatusPillRed: Color(0xFFC2352A),
    payoutLine: Color(0xFFECEEF0),
    formLine: Color(0xFFE7E9EA),
    owe: Color(0xFFB4232C),
    formError: Color(0xFFC2453A),
    due: Color(0xFF1E7A46),
    bankButtonText: Color(0xFF0A6FD1),
    pauseText: Color(0xFF8A4B00),
    formTick: Color(0xFF1FA463),
    activeTick: Color(0xFF2F8F55),
  );

  /// PROPOSAL: see the class comment.
  static const dark = MoneyColours._(
    onPill: Color(0xFFFFFFFF),
    inkButton: Color(0xFFF1F2F7),
    onInkButton: Color(0xFF111518),
    tabOn: Color(0xFFF1F2F7),
    onTabOn: Color(0xFF111518),
    pageGround: Color(0xFF111518),
    cardGround: Color(0xFF1C242C),
    payoutTile: Color(0xFF303A3F),
    segmentTrack: Color(0xFF303A3F),
    tabOff: Color(0xFF303A3F),
    statsStrip: Color(0xFF303A3F),
    paidChip: Color(0xFF203734),
    // 339C5D read 3.65:1 on 203734: the same hue, lighter to 4.5:1.
    paidChipText: Color(0xFF39AF68),
    pauseGround: Color(0xFF363227),
    statsPinGround: Color(0xFF18354E),
    payoutText: Color(0xFFF1F2F7),
    partsText: Color(0xFFF1F2F7),
    formInk: Color(0xFFF1F2F7),
    fleetText: Color(0xFFF1F2F7),
    statsText: Color(0xFFF1F2F7),
    bankIcon: Color(0xFFB4B8C0),
    payoutSubtle: Color(0xFFB4B8C0),
    payoutMuted: Color(0xFFB4B8C0),
    partsMuted: Color(0xFFB4B8C0),
    moneyRowValue: Color(0xFFB4B8C0),
    bankGreyText: Color(0xFFB4B8C0),
    // 8E939C read 3.77:1 on the segment's 303A3F: B4B8C0 (Fable's rule).
    formMuted: Color(0xFFB4B8C0),
    statsLabel: Color(0xFF8E939C),
    statsSubtitle: Color(0xFF8E939C),
    formHint: Color(0xFF8E939C),
    statsDivider: Color(0xFF303A3F),
    statsDash: Color(0xFFF1F2F7),
    bankStatusPillGrey: Color(0xFF6B7079),
    bankStatusPillRed: Color(0xFFC2352A),
    payoutLine: Color(0xFF303A3F),
    formLine: Color(0xFF303A3F),
    owe: Color(0xFFDC665D),
    formError: Color(0xFFDC665D),
    due: Color(0xFF339C5D),
    bankButtonText: Color(0xFF058CFF),
    // C17B0C read 3.72:1 on 363227: the same hue, lighter to 4.5:1.
    pauseText: Color(0xFFD7890D),
    formTick: Color(0xFF1FA463),
    activeTick: Color(0xFF339C5D),
  );

  /// The set of the theme around [context].
  static MoneyColours of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
