import 'dart:async';

import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/country_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/auth/phone_country.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_scaffold.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/auth/widgets/phone_country_picker.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Black call to action. [onPressed] null shows the disabled state: the same
/// black, very light.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.showArrow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final active = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      // excludeSemantics drops the InkWell's tap action, so the button
      // carries its own for screen readers.
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      // Job 35: from text 1.6 the button grows with its words.
      child: HeightOrMore(
        height: 56,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: active
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AuthPalette.of(context).buttonTop,
                      AuthPalette.of(context).buttonBottom,
                    ],
                  )
                : null,
            color: active ? null : AuthPalette.of(context).disabled,
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 20,
                      offset: Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: enabled ? onPressed : null,
              child: Center(
                child: busy
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AuthPalette.of(context).onButton,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: KeepWordsText(
                              label,
                              textAlign: TextAlign.center,
                              style: AuthText.of(context).urbanist(
                                size: 16,
                                weight: FontWeight.w600,
                                color: active
                                    ? AuthPalette.of(context).onButton
                                    : AuthPalette.of(context).disabledText,
                              ),
                            ),
                          ),
                          if (showArrow && active) ...[
                            const SizedBox(width: 10),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: AuthPalette.of(context).onButton,
                              size: 20,
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round 4b: the white outlined Apple / Google button under the phone
/// form. [comingSoon] is the state after the server (or this platform)
/// said the provider is not ready: the button stays, quiet, with a
/// "Coming soon" tag, and the phone keeps working.
class AuthProviderButton extends StatelessWidget {
  const AuthProviderButton({
    super.key,
    required this.label,
    required this.leading,
    required this.onPressed,
    this.busy = false,
    this.comingSoon = false,
  });

  final String label;
  final Widget leading;
  final VoidCallback? onPressed;
  final bool busy;
  final bool comingSoon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy && !comingSoon;
    return Semantics(
      button: true,
      enabled: enabled,
      label: comingSoon
          ? '${tr.authContinueWith(label)}, ${tr.acctComingSoon}'
          : tr.authContinueWith(label),
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      // From text 1.6 the button grows with its words.
      child: HeightOrMore(
        height: 52,
        child: Material(
          color: comingSoon
              ? AuthPalette.of(context).noteGround
              : AuthPalette.of(context).card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: comingSoon
                  ? AuthPalette.of(context).soonLine
                  : AuthPalette.of(context).line,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AuthPalette.of(context).ink,
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Opacity(
                                opacity: comingSoon ? 0.45 : 1,
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: leading,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: KeepWordsText(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AuthText.of(context).urbanist(
                                    size: 15,
                                    weight: FontWeight.w600,
                                    color: comingSoon
                                        ? AuthPalette.of(context).disabledText
                                        : AuthPalette.of(context).ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (comingSoon)
                            KeepWordsText(
                              tr.acctComingSoon.toUpperCase(),
                              textKey: ValueKey('auth-provider-soon-$label'),
                              textAlign: TextAlign.center,
                              style: AuthText.of(context).urbanist(
                                size: 9.5,
                                weight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: AuthPalette.of(context).soon,
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "or" between the phone form and the provider buttons.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Divider(color: AuthPalette.of(context).divider, height: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(tr.authOr, style: AuthText.of(context).small()),
        ),
        Expanded(
          child: Divider(color: AuthPalette.of(context).divider, height: 1),
        ),
      ],
    );
  }
}

/// Underlined input: a thin grey line that turns ink while focused and red
/// on error. No box, no fill.
class AuthInputShell extends StatefulWidget {
  const AuthInputShell({
    super.key,
    required this.focusNode,
    required this.child,
    this.leading,
    this.hasError = false,
    this.leadingFlush = false,
  });

  final FocusNode focusNode;
  final Widget child;
  final Widget? leading;
  final bool hasError;

  /// The [leading] widget runs to the shell's left edge (a tap target
  /// with its own padding).
  final bool leadingFlush;

  @override
  State<AuthInputShell> createState() => _AuthInputShellState();
}

class _AuthInputShellState extends State<AuthInputShell> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_changed);
  }

  @override
  void didUpdateWidget(AuthInputShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_changed);
      widget.focusNode.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final focused = widget.focusNode.hasFocus;
    // From text 1.6 the line grows with what is typed.
    final large = isLargeText(context);
    // 3A item 2 (one hand in a car): a tap anywhere on the 52 high line opens
    // the field, not only on its line of text.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.focusNode.requestFocus,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: large ? null : 52,
        constraints: large ? const BoxConstraints(minHeight: 52) : null,
        padding: EdgeInsets.only(
          left: widget.leadingFlush && widget.leading != null ? 0 : 2,
          right: 2,
        ),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: authUnderlineColor(
                context,
                focused: focused,
                error: widget.hasError,
              ),
              width: focused ? 1.6 : 1.2,
            ),
          ),
        ),
        child: Row(
          children: [
            if (widget.leading != null) widget.leading!,
            Expanded(child: widget.child),
          ],
        ),
      ),
    );
  }
}

/// The underline of an input: ink while focused, red on error, grey at rest.
Color authUnderlineColor(
  BuildContext context, {
  required bool focused,
  required bool error,
}) => error
    ? AuthPalette.of(context).error
    : focused
    ? AuthPalette.of(context).ink
    : AuthPalette.of(context).underline;

/// Keeps only the national part of a number pasted in international form.
///
/// The field sits after the country's dial code, so a number pasted as
/// +46 70 ..., 0046 70 ... or (zone countries) 46 70 ... keeps only its
/// national part instead of getting a second dial code. A pasted number of
/// another country (+33 6 ...) switches the field to that country through
/// [onCountry].
class NationalNumberFormatter extends TextInputFormatter {
  NationalNumberFormatter({PhoneCountry? country, this.onCountry})
    : country = country ?? PhoneCountries.sweden;

  final PhoneCountry country;
  final ValueChanged<PhoneCountry>? onCountry;

  static final _international = RegExp(r'^\s*(?:\+|00)');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final digits = text.replaceAll(RegExp(r'\D'), '');
    final prefix = _international.firstMatch(text);
    PhoneCountry? dialled;
    String? national;
    if (prefix != null) {
      final rest = digits.substring(text.trimLeft().startsWith('00') ? 2 : 0);
      dialled = PhoneCountries.ofInternational(rest, preferred: country);
      // Only once the whole number is there (a paste or autofill): a lone
      // '+' being typed is dropped by the digit filter as before.
      if (dialled == null || rest.length < dialled.dial.length + 4) {
        return newValue;
      }
      national = _after(text, prefix.end, dialled.dial.length);
    } else {
      final length = mobileLengthOf(country);
      if (length == null ||
          !digits.startsWith(country.dial) ||
          digits.length < country.dial.length + length) {
        return newValue;
      }
      national = _after(text, 0, country.dial.length);
    }
    if (dialled != null && dialled.iso != country.iso) {
      final picked = dialled;
      scheduleMicrotask(() => onCountry?.call(picked));
    }
    return TextEditingValue(
      text: national,
      selection: TextSelection.collapsed(offset: national.length),
    );
  }

  /// [text] from [start] with the first [count] digits and a following
  /// "(0)" removed.
  static String _after(String text, int start, int count) {
    var i = start;
    var seen = 0;
    while (i < text.length && seen < count) {
      if (RegExp(r'\d').hasMatch(text[i])) seen++;
      i++;
    }
    return text
        .substring(i)
        .replaceFirst(RegExp(r'^\s*\(0\)\s*'), '')
        .trimLeft();
  }
}

/// The phone field: the country button (flag and dial code, opens the
/// country sheet) and the national number.
class AuthPhoneField extends StatelessWidget {
  const AuthPhoneField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.country,
    this.onCountryChanged,
    this.onSubmitted,
    this.hasError = false,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// Null is Sweden.
  final PhoneCountry? country;

  /// Null shows the dial code without the picker.
  final ValueChanged<PhoneCountry>? onCountryChanged;
  final ValueChanged<String>? onSubmitted;
  final bool hasError;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final current = country ?? PhoneCountries.sweden;
    final onChanged = onCountryChanged;
    // Three underlined parts: flag with a chevron, the dial code, the
    // number.
    final code = <Widget>[
      _CountryButton(
        country: current,
        onTap: onChanged == null
            ? null
            : () async {
                final picked = await showPhoneCountryPicker(
                  context,
                  selected: current,
                );
                if (picked != null && picked.iso != current.iso) {
                  onChanged(picked);
                }
              },
      ),
      const SizedBox(width: 14),
      _Underlined(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            current.dialLabel,
            key: const ValueKey('auth-phone-dial'),
            style: AuthText.of(context).input(),
          ),
        ),
      ),
    ];
    final number = AuthInputShell(
      focusNode: focusNode,
      hasError: hasError,
      // Owner G1-B6: a screen reader says what the field is for
      // (not only the example number).
      child: Semantics(
        label: tr.authPhoneFieldLabel(current.dialLabel),
        child: TextField(
          key: const ValueKey('auth-phone-field'),
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [
            // Before the filter drops the '+'.
            NationalNumberFormatter(country: current, onCountry: onChanged),
            FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
            LengthLimitingTextInputFormatter(18),
          ],
          onSubmitted: onSubmitted,
          style: AuthText.of(context).input().copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          cursorColor: AuthPalette.of(context).ink,
          decoration: InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            hintText: phoneHintOf(current),
            hintStyle: AuthText.of(context).input().copyWith(
              color: AuthPalette.of(context).hint,
              fontWeight: FontWeight.w400,
            ),
            semanticCounterText: '',
          ),
        ),
      ),
    );
    if (!isLargeText(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ...code,
          const SizedBox(width: 14),
          Expanded(child: number),
        ],
      );
    }
    final (width, scaler) = _numberRoom(context, current);
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: code,
        ),
        SizedBox(
          width: width,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: number,
          ),
        ),
      ],
    );
  }

  /// Large text: how wide the number is and its text size. It stays beside
  /// the dial code while a whole number fits there; else it takes its own
  /// line below, and only there its text size is held so that every digit
  /// is in view. (No LayoutBuilder: the page measures the card first. The
  /// card is as wide as the screen.)
  static (double, TextScaler) _numberRoom(
    BuildContext context,
    PhoneCountry c,
  ) {
    final phone = MediaQuery.textScalerOf(context);
    double widthOf(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: AuthText.of(context).input()),
        textDirection: TextDirection.ltr,
        textScaler: phone,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final hint = phoneHintOf(c);
    // Two points of padding on each side and the cursor.
    final need = widthOf(hint.isEmpty ? '00 000 00 00' : hint) * 1.06 + 8;
    final room =
        MediaQuery.sizeOf(context).width - 2 * AuthScaffold.cardSidePadding;
    final beside =
        room - _CountryButton.width - 14 - widthOf(c.dialLabel) - 12 - 14 - 1;
    if (need <= beside) return (beside, phone);
    final factor = phone.scale(16) / 16;
    return (
      room,
      need <= room ? phone : phone.clamp(maxScaleFactor: factor * room / need),
    );
  }
}

/// A resting underline under a static part of the phone row.
class _Underlined extends StatelessWidget {
  const _Underlined({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Job 35: from text 1.6 the line grows with the dial code.
    final large = isLargeText(context);
    return Container(
      height: large ? null : 52,
      constraints: large ? const BoxConstraints(minHeight: 52) : null,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AuthPalette.of(context).underline,
            width: 1.2,
          ),
        ),
      ),
      child: child,
    );
  }
}

class _CountryButton extends StatelessWidget {
  const _CountryButton({required this.country, required this.onTap});

  final PhoneCountry country;
  final VoidCallback? onTap;

  /// Flag, chevron and the air around them.
  static const width = 58.0;

  @override
  Widget build(BuildContext context) {
    final name = country.nameIn(DriverAppTexts.language);
    return Semantics(
      button: onTap != null,
      label: tr.authPhoneCountryCode(name, country.dialLabel),
      hint: onTap == null ? null : tr.authChangeCountryCode,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('auth-phone-country'),
          onTap: onTap,
          child: _Underlined(
            child: Container(
              constraints: const BoxConstraints(minWidth: 48),
              padding: const EdgeInsets.fromLTRB(2, 0, 6, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CountryFlag(country.iso),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: AuthPalette.of(context).muted,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quiet grey note with an icon, for reassurance copy.
class AuthNote extends StatelessWidget {
  const AuthNote({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AuthPalette.of(context).noteGround,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AuthPalette.of(context).ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AuthText.of(context).urbanist(
                size: 12.5,
                height: 1.4,
                color: AuthPalette.of(context).noteText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline error under a control. Announced to screen readers when it appears.
class AuthErrorText extends StatelessWidget {
  const AuthErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.error_outline_rounded,
                size: 16,
                color: AuthPalette.of(context).error,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                message,
                key: const ValueKey('auth-error'),
                style: AuthText.of(context).urbanist(
                  size: 12.5,
                  height: 1.4,
                  color: AuthPalette.of(context).error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
