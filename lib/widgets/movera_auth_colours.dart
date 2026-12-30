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
    required this.codeBox,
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

  /// An SMS code box that is not being typed in (the page kit's grey).
  final Color codeBox;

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
    codeBox: Color(0xFFF1F2F7),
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
    codeBox: Color(0xFF303A3F),
  );

  /// The set of the theme around [context].
  static AuthPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
