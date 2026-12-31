part of 'movera_page_style.dart';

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
