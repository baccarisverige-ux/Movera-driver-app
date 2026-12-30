import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// The plain, professional look of the account screens (details, fleet,
/// live documents): white ground, Urbanist, ink buttons, boxed fields.
abstract final class AccountStyle {
  /// The same look in the colours of the theme around [context] (dark mode
  /// G6); the static members below stay light as today.
  static AccountStyleIn of(BuildContext context) =>
      AccountStyleIn(AuthPalette.of(context));

  static const ink = AuthColors.ink;
  static const muted = AuthColors.muted;
  static const line = Color(0xFFE1E7E3);
  static const field = Color(0xFFF6F7F5);
  static const green = AuthColors.green;
  static const error = AuthColors.error;
  static const amber = Color(0xFFB8740F);

  static TextStyle title() =>
      AuthText.urbanist(size: 24, weight: FontWeight.w800, height: 1.15);

  static TextStyle section() => AuthText.urbanist(
    size: 12,
    weight: FontWeight.w700,
    color: muted,
    letterSpacing: 1.2,
  );

  static TextStyle body() => AuthText.urbanist(size: 14.5, height: 1.4);

  static TextStyle hint() =>
      AuthText.urbanist(size: 13.5, height: 1.4, color: muted);

  static TextStyle label() =>
      AuthText.urbanist(size: 13, weight: FontWeight.w600);

  static TextStyle rowTitle() =>
      AuthText.urbanist(size: 16, weight: FontWeight.w600);

  static InputDecoration decoration({String? hint, String? error}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: AuthText.urbanist(size: 15, color: const Color(0xFF9AA79F)),
        errorText: error,
        errorStyle: AuthText.urbanist(size: 12.5, color: AccountStyle.error),
        // A long reason takes the lines it needs, also at the largest text.
        errorMaxLines: 12,
        filled: true,
        fillColor: field,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ink, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AccountStyle.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AccountStyle.error, width: 1.4),
        ),
      );

  static AppBar appBar(
    BuildContext context,
    String title, {
    VoidCallback? onBack,
    List<Widget>? actions,
  }) => AppBar(
    automaticallyImplyLeading: false,
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    leading: onBack == null
        ? null
        : IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, color: ink),
          ),
    titleSpacing: onBack == null ? 20 : 0,
    title: Text(
      title,
      style: AuthText.urbanist(size: 18, weight: FontWeight.w700),
    ),
    actions: actions,
  );
}

/// Black call to action in the account screens.
class AccountButton extends StatelessWidget {
  const AccountButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final child = busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: outlined ? p.ink : p.onButton,
            ),
          )
        : KeepWordsText(
            label,
            textAlign: TextAlign.center,
            style: AuthText.urbanist(
              size: 15,
              weight: FontWeight.w700,
              color: outlined ? p.ink : p.onButton,
            ),
          );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    // Job 35: from text 1.5 the button grows with its words (French
    // labels were cut at 1.5; answer 2026-12-23 00:19).
    return HeightOrMore(
      height: 52,
      from: 1.5,
      child: outlined
          ? OutlinedButton(
              onPressed: busy ? null : onPressed,
              style: OutlinedButton.styleFrom(
                shape: shape,
                side: BorderSide(color: p.ink, width: 1.2),
                foregroundColor: p.ink,
              ),
              child: child,
            )
          : FilledButton(
              onPressed: busy ? null : onPressed,
              style: FilledButton.styleFrom(
                shape: shape,
                backgroundColor: p.ink,
                disabledBackgroundColor: p.disabled,
                foregroundColor: p.onButton,
              ),
              child: child,
            ),
    );
  }
}

/// A small coloured status chip.
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: AuthText.urbanist(
          size: 12,
          weight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// A short error line under a form or a list.
class AccountErrorLine extends StatelessWidget {
  const AccountErrorLine(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          message,
          key: const ValueKey('account-error'),
          style: AuthText.urbanist(
            size: 13,
            height: 1.4,
            color: AuthPalette.of(context).error,
          ),
        ),
      ),
    );
  }
}

/// [AccountStyle] in [p]'s colours (see [AccountStyle.of]).
class AccountStyleIn {
  const AccountStyleIn(this.p);

  final AuthPalette p;

  Color get ink => p.ink;
  Color get muted => p.muted;
  Color get line => p.line;
  Color get field => p.boxField;
  Color get green => p.green;
  Color get error => p.error;
  Color get amber => p.amber;

  TextStyle title() => AccountStyle.title().copyWith(color: ink);

  TextStyle section() => AccountStyle.section().copyWith(color: muted);

  TextStyle body() => AccountStyle.body().copyWith(color: ink);

  TextStyle hint() => AccountStyle.hint().copyWith(color: muted);

  TextStyle label() => AccountStyle.label().copyWith(color: ink);

  TextStyle rowTitle() => AccountStyle.rowTitle().copyWith(color: ink);

  InputDecoration decoration({String? hint, String? error}) =>
      AccountStyle.decoration(hint: hint, error: error).copyWith(
        hintStyle: AuthText.urbanist(size: 15, color: p.hint),
        errorStyle: AuthText.urbanist(size: 12.5, color: this.error),
        fillColor: field,
        border: _box(line),
        enabledBorder: _box(line),
        focusedBorder: _box(ink, 1.4),
        errorBorder: _box(this.error),
        focusedErrorBorder: _box(this.error, 1.4),
      );

  static OutlineInputBorder _box(Color colour, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colour, width: width),
      );

  AppBar appBar(
    BuildContext context,
    String title, {
    VoidCallback? onBack,
    List<Widget>? actions,
  }) => AppBar(
    automaticallyImplyLeading: false,
    backgroundColor: p.card,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    leading: onBack == null
        ? null
        : IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onBack,
            icon: Icon(Icons.arrow_back_rounded, color: ink),
          ),
    titleSpacing: onBack == null ? 20 : 0,
    title: Text(
      title,
      style: AuthText.urbanist(size: 18, weight: FontWeight.w700, color: ink),
    ),
    actions: actions,
  );
}
