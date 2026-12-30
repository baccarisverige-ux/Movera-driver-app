import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_icons.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The 53 x 31 pt switch. [onChanged] null = pale, does nothing.
class MoveraSwitch extends StatelessWidget {
  const MoveraSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  /// What it switches, for a screen reader.
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    final still = MediaQuery.disableAnimationsOf(context);
    void flip() => change?.call(!value);
    return Semantics(
      container: true,
      label: label,
      toggled: value,
      enabled: change != null,
      onTap: change == null ? null : flip,
      child: ExcludeSemantics(
        child: FocusableActionDetector(
          enabled: change != null,
          mouseCursor: change == null
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => flip(),
            ),
          },
          child: Builder(
            builder: (context) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: change == null ? null : flip,
              onHorizontalDragEnd: change == null
                  ? null
                  : (drag) {
                      final to = (drag.primaryVelocity ?? 0) > 0;
                      if (drag.primaryVelocity != 0 && to != value) change(to);
                    },
              child: Opacity(
                opacity: change == null ? .45 : 1,
                // 44 pt to touch; the row keeps its height.
                child: SizedBox(
                  width: 53.4,
                  height: 44,
                  child: Center(
                    child: AnimatedContainer(
                      duration: still
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      width: 53.4,
                      height: 31.3,
                      padding: const EdgeInsets.all(2.6),
                      alignment: value
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: value
                            ? MoveraTokens.of(context).brand
                            : MoveraTokens.of(context).switchOff,
                        borderRadius: BorderRadius.circular(16),
                        border: Focus.of(context).hasPrimaryFocus
                            ? Border.all(color: MoveraTokens.of(context).text)
                            : null,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: MoveraTokens.of(context).onBrand,
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              offset: Offset(0, 1),
                              blurRadius: 3.2,
                            ),
                          ],
                        ),
                        child: SizedBox.square(dimension: 26.1),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The blue slider with the white knob; the line runs from edge to edge of
/// the room it has.
class MoveraSlider extends StatelessWidget {
  const MoveraSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.semanticFormatterCallback,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final SemanticFormatterCallback? semanticFormatterCallback;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        // The 2024 look has its own thumb and gaps.
        // ignore: deprecated_member_use
        year2023: true,
        trackHeight: 4.6,
        activeTrackColor: k.brand,
        inactiveTrackColor: k.track,
        disabledActiveTrackColor: k.brand.withValues(alpha: .45),
        disabledInactiveTrackColor: k.track,
        thumbColor: k.onBrand,
        disabledThumbColor: k.onBrand,
        overlayColor: Colors.transparent,
        trackShape: const _EdgeToEdgeTrack(),
        thumbShape: const _Knob(),
        overlayShape: SliderComponentShape.noOverlay,
        padding: EdgeInsets.zero,
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: SizedBox(
        height: 44,
        child: Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: label,
          semanticFormatterCallback: semanticFormatterCallback,
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ),
    );
  }
}

class _EdgeToEdgeTrack extends RoundedRectSliderTrackShape {
  const _EdgeToEdgeTrack();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) => super.paint(
    context,
    offset,
    parentBox: parentBox,
    sliderTheme: sliderTheme,
    enableAnimation: enableAnimation,
    textDirection: textDirection,
    thumbCenter: thumbCenter,
    secondaryOffset: secondaryOffset,
    isDiscrete: isDiscrete,
    isEnabled: isEnabled,
    additionalActiveTrackHeight: additionalActiveTrackHeight,
  );
}

class _Knob extends SliderComponentShape {
  const _Knob();

  static const _radius = 13.03;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas
      ..drawCircle(
        center.translate(0, 1.3),
        _radius,
        Paint()
          ..color = const Color(0x47141E32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.9),
      )
      ..drawCircle(center, _radius, Paint()..color = sliderTheme.thumbColor!);
  }
}

/// grey: the light grey one beside a blue one (Ride completed's Call rider).
enum MoveraButtonKind { blue, white, red, grey }

/// The big round button, as wide as its room. [onTap] null = pale.
class MoveraButton extends StatelessWidget {
  const MoveraButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = MoveraButtonKind.blue,
    this.icon,
    this.busy = false,
    this.height = 45.6,
  });

  /// The white one ("Test voice", "Not now").
  const MoveraButton.white({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.busy = false,
    this.height = 44,
  }) : kind = MoveraButtonKind.white;

  /// The red one ("Call 112", "Delete account").
  const MoveraButton.red({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.busy = false,
    this.height = 48.9,
  }) : kind = MoveraButtonKind.red;

  /// The light grey one beside a blue one ("Call rider", wdone7).
  const MoveraButton.grey({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.busy = false,
    this.height = 50,
  }) : kind = MoveraButtonKind.grey;

  final String label;
  final VoidCallback? onTap;
  final MoveraButtonKind kind;
  final MoveraIcon? icon;

  /// A small turning ring before the words; the button does nothing.
  final bool busy;

  /// The least height: it grows with large text.
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final white = kind == MoveraButtonKind.white;
    final fill = switch (kind) {
      MoveraButtonKind.blue => k.brand,
      MoveraButtonKind.white => k.surfaceRaised,
      // The red button is Call 112's: fixed, the same in both modes.
      MoveraButtonKind.red => MoveraSafetyColors.call112,
      MoveraButtonKind.grey => k.greyButton,
    };
    final grey = kind == MoveraButtonKind.grey;
    final ink = white || grey
        ? k.text
        : kind == MoveraButtonKind.red
        ? MoveraSafetyColors.onCall112
        : k.onBrand;
    return FilledButton(
      onPressed: busy ? null : onTap,
      style: FilledButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: ink,
        disabledBackgroundColor: white || grey
            ? fill
            : Color.alphaBlend(fill.withValues(alpha: .45), k.surfaceRaised),
        disabledForegroundColor: white || grey ? k.textMuted : ink,
        elevation: 0,
        minimumSize: Size(double.infinity, height),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: StadiumBorder(
          side: white
              ? BorderSide(color: k.whiteButtonLine, width: .98)
              : BorderSide.none,
        ),
        textStyle: MoveraPageText.button.copyWith(
          fontSize: switch (kind) {
            MoveraButtonKind.blue => 16.3,
            MoveraButtonKind.white => 15,
            MoveraButtonKind.red => 16.9,
            MoveraButtonKind.grey => 16.3,
          },
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy) ...[
            SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: ink),
            ),
            const SizedBox(width: 8.5),
          ] else if (icon != null) ...[
            MoveraPageIcon(
              icon!,
              size: grey ? 20 : 22.2,
              color: grey ? k.greyButtonIcon : ink,
            ),
            const SizedBox(width: 8.5),
          ],
          Flexible(child: KeepWordsText(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// The small blue pill ("Pay", "Join"); 33 pt to see, 48 pt to touch.
class MoveraPillButton extends StatelessWidget {
  const MoveraPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = MoveraButtonKind.blue,
  });

  final String label;
  final VoidCallback? onTap;
  final MoveraButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: switch (kind) {
          MoveraButtonKind.blue => k.brand,
          MoveraButtonKind.white => k.surface,
          MoveraButtonKind.red => MoveraSafetyColors.call112,
          MoveraButtonKind.grey => k.greyButton,
        },
        foregroundColor:
            kind == MoveraButtonKind.white || kind == MoveraButtonKind.grey
            ? k.text
            : kind == MoveraButtonKind.red
            ? MoveraSafetyColors.onCall112
            : k.onBrand,
        elevation: 0,
        minimumSize: const Size(44, 32.6),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        shape: const StadiumBorder(),
        textStyle: MoveraPageText.style(14, weight: FontWeight.w600),
      ),
      child: KeepWordsText(label, textAlign: TextAlign.center),
    );
  }
}

/// One of a few choices next to each other (Petrol, Diesel, Hybrid).
class MoveraChoiceChip extends StatelessWidget {
  const MoveraChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: selected
            ? MoveraTokens.of(context).brand
            : MoveraTokens.of(context).surface,
        foregroundColor: selected
            ? MoveraTokens.of(context).onBrand
            : MoveraTokens.of(context).text,
        elevation: 0,
        minimumSize: const Size(44, 32.6),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        shape: const StadiumBorder(),
        textStyle: MoveraPageText.style(14, weight: FontWeight.w500),
      ),
      child: Text(label),
    ),
  );
}

/// A blue line of text to press ("Could not load. Try again").
class MoveraTextButton extends StatelessWidget {
  const MoveraTextButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
  });

  final String label;
  final VoidCallback? onTap;

  /// [MoveraTokens.brandText] when not given.
  final Color? color;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: color ?? MoveraTokens.of(context).brandText,
      disabledForegroundColor: MoveraTokens.of(context).textMuted,
      minimumSize: const Size(44, 44),
      textStyle: MoveraPageText.style(14.3, weight: FontWeight.w500),
    ),
    child: KeepWordsText(label, textAlign: TextAlign.center),
  );
}

/// A field of a [MoveraBand] (separator: [MoveraSeparator.full]): the label
/// over the words. Blue label while typing, red with an error (its text
/// under the words), pale when [enabled] is false. For a field that opens a
/// list, use [MoveraFieldRow].
class MoveraField extends StatelessWidget {
  const MoveraField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.focusNode,
    this.enabled = true,
    this.readOnly = false,
    this.errorText,
    this.helperText,
    this.hintText,
    this.validator,
    this.autovalidateMode,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints,
    this.autocorrect = true,
    this.obscureText = false,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.onSubmitted,
    this.onSaved,
    this.onTap,
    this.suffix,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final bool enabled;
  final bool readOnly;
  final String? errorText;
  final String? helperText;
  final String? hintText;
  final FormFieldValidator<String>? validator;
  final AutovalidateMode? autovalidateMode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final bool autocorrect;
  final bool obscureText;
  final int? maxLength;
  final int? maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldSetter<String>? onSaved;
  final VoidCallback? onTap;
  final Widget? suffix;

  static const padding = EdgeInsets.fromLTRB(15.64, 11, 15.64, 11.7);

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    // The label floats at 75 % of its size.
    TextStyle labelStyle(Color color) =>
        MoveraPageText.style(13.03 / .75, color: color, line: 17 / .75);
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      focusNode: focusNode,
      enabled: enabled,
      readOnly: readOnly,
      validator: validator,
      autovalidateMode: autovalidateMode,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      autocorrect: autocorrect,
      obscureText: obscureText,
      maxLength: maxLength,
      maxLines: maxLines,
      minLines: minLines,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      onSaved: onSaved,
      onTap: onTap,
      cursorColor: k.brand,
      style: MoveraPageText.style(
        17.6,
        weight: FontWeight.w500,
        color: enabled ? k.text : k.textMuted,
        line: 23.5,
      ),
      decoration: InputDecoration(
        labelText: label,
        errorText: errorText,
        helperText: helperText,
        hintText: hintText,
        errorMaxLines: 4,
        helperMaxLines: 4,
        suffixIcon: suffix,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => labelStyle(
            states.contains(WidgetState.error)
                ? k.danger
                : states.contains(WidgetState.focused)
                ? k.brandText
                : k.textSecond,
          ),
        ),
        hintStyle: MoveraPageText.style(17.6, color: k.textSecond),
        errorStyle: MoveraPageText.style(13, color: k.danger),
        helperStyle: MoveraPageText.second.copyWith(color: k.textSecond),
        contentPadding: padding,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
      ),
    );
  }
}

/// The same look for a value that is picked from a list ("Make  Toyota  >").
class MoveraFieldRow extends StatelessWidget {
  const MoveraFieldRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.errorText,
    this.trailing,
    this.placeholder = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final String? errorText;
  final Widget? trailing;

  /// [value] is only a hint ("Choose"): grey.
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final body = Padding(
      padding: MoveraField.padding,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KeepWordsText(
                  label,
                  style: MoveraPageText.second.copyWith(
                    color: errorText == null ? k.textSecond : k.danger,
                  ),
                ),
                const SizedBox(height: 2.6),
                KeepWordsText(
                  value,
                  style: MoveraPageText.style(
                    17.6,
                    weight: placeholder ? FontWeight.w400 : FontWeight.w500,
                    line: 23.5,
                    color: placeholder ? k.textSecond : k.text,
                  ),
                ),
                if (errorText != null)
                  Text(
                    errorText!,
                    style: MoveraPageText.style(13, color: k.danger),
                  ),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else if (onTap != null)
            const MoveraStrokeIcon.chevron(),
        ],
      ),
    );
    if (onTap == null) return body;
    return Semantics(
      container: true,
      button: true,
      child: InkWell(onTap: onTap, child: body),
    );
  }
}
