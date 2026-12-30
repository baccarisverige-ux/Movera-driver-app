import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// v0.18.178, now only the demo's Add vehicle: the black and white look
/// (owner 2026-11-28): white ground, black text, thin light-grey borders,
/// black selected chip, full-width black button (light grey while off).
abstract final class CarFormStyle {
  static const ink = Color(0xFF000000);
  static const border = Color(0xFFE3E3E3);
  static const chipBorder = Color(0xFFD6D6D6);
  static const hint = Color(0xFF6B6B6B);
  static const disabled = Color(0xFFE6E6E6);
  static const disabledText = Color(0xFF8A8A8A);

  static TextStyle label(BuildContext context) => AuthText.urbanist(
    size: 14,
    weight: FontWeight.w600,
    color: AuthPalette.of(context).carInk,
  );
  static TextStyle text(BuildContext context) =>
      AuthText.urbanist(size: 15, color: AuthPalette.of(context).carInk);
  static TextStyle hintText(BuildContext context) => AuthText.urbanist(
    size: 13.5,
    height: 1.4,
    color: AuthPalette.of(context).carHint,
  );

  static OutlineInputBorder _b(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: w),
  );

  static InputDecoration decoration(
    BuildContext context, {
    String? hint,
    Widget? suffix,
  }) => _decoration(AuthPalette.of(context), hint: hint, suffix: suffix);

  static InputDecoration _decoration(
    AuthPalette p, {
    String? hint,
    Widget? suffix,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: AuthText.urbanist(size: 15, color: p.carHint),
    filled: true,
    fillColor: p.card,
    isDense: true,
    suffixIcon: suffix,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: _b(p.carBorder),
    enabledBorder: _b(p.carBorder),
    disabledBorder: _b(p.carBorder),
    focusedBorder: _b(p.carInk, 1.4),
  );
}

/// Full-width black call to action, #E6E6E6 with grey text while off.
class CarFormButton extends StatelessWidget {
  const CarFormButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  // Job 35: from text 1.6 the button grows with its words.
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return HeightOrMore(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: p.carInk,
          foregroundColor: p.onButton,
          disabledBackgroundColor: p.carDisabled,
          disabledForegroundColor: p.carDisabledText,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: busy
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: p.onButton,
                ),
              )
            : KeepWordsText(
                label,
                textAlign: TextAlign.center,
                style: AuthText.urbanist(
                  size: 16,
                  weight: FontWeight.w700,
                  color: onPressed == null ? p.carDisabledText : p.onButton,
                ),
              ),
      ),
    );
  }
}

/// Fuel chip: selected = black with white text; others white + grey border.
class CarFuelChip extends StatelessWidget {
  const CarFuelChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      selectedColor: p.carInk,
      backgroundColor: p.card,
      labelStyle: AuthText.urbanist(
        size: 13,
        weight: FontWeight.w600,
        color: selected ? p.onButton : p.carInk,
      ),
      side: BorderSide(color: selected ? p.carInk : p.carChip),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

enum CarPickKind { make, model }

sealed class _Pick {
  const _Pick();
}

class _Picked extends _Pick {
  const _Picked(this.option);
  final CarOption option;
}

class _Typed extends _Pick {
  const _Typed(this.text);
  final String text;
}

class _OtherEmpty extends _Pick {
  const _OtherEmpty();
}

/// Märke / Modell: with a list ([options] not null) a tap opens the picker;
/// without one (catalogue not loaded, or the make was typed) a plain text
/// field. [id] is the catalogue id picked, null when typed (Annat).
///
/// Close rule (owner 2026-11-28, GM condition 1): closing the sheet (✕,
/// swipe down, back) or keyboard Klar while the list shows at least one
/// match changes nothing; only when NOTHING matches is the typed text saved
/// as is. Empty search + close = unchanged. A row is chosen only by a tap.
class CarNameField extends StatefulWidget {
  const CarNameField({
    super.key,
    required this.fieldKey,
    required this.kind,
    required this.controller,
    required this.id,
    required this.options,
    this.enabled = true,
    this.hint,
    this.label,
    this.attribution,
    this.capitalization = TextCapitalization.words,
  });

  final String fieldKey;
  final CarPickKind kind;
  final TextEditingController controller;
  final ValueNotifier<String?> id;
  final List<CarOption>? options;
  final bool enabled;
  final String? hint;

  /// The label in the field: the row of the new design (Add car, wadd1).
  /// Null: the old field with a border (the demo's Add vehicle).
  final String? label;
  final String? attribution;
  final TextCapitalization capitalization;

  @override
  State<CarNameField> createState() => _CarNameFieldState();
}

class _CarNameFieldState extends State<CarNameField> {
  bool _typing = false;
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CarNameField old) {
    super.didUpdateWidget(old);
    if (old.options != widget.options) _typing = false;
  }

  Future<void> _open() async {
    final options = widget.options;
    if (options == null || !widget.enabled) return;
    final query = ValueNotifier<String>('');
    final pick = await showModalBottomSheet<_Pick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: moveraSheetBarrier,
      elevation: 0,
      builder: (_) => MoveraSheet(
        title: widget.kind == CarPickKind.make
            ? tr.carPickMake
            : tr.carPickModel,
        closeKey: const ValueKey('car-picker-close'),
        child: CarPickerSheet(
          kind: widget.kind,
          options: options,
          query: query,
          attribution: widget.attribution,
        ),
      ),
    );
    if (!mounted) return;
    switch (pick) {
      case _Picked(:final option):
        widget.controller.text = option.name;
        widget.id.value = option.id;
      case _Typed(:final text):
        widget.controller.text = text;
        widget.id.value = null;
      case _OtherEmpty():
        setState(() => _typing = true);
        _focus.requestFocus();
      case null:
        final q = query.value.trim();
        if (q.isNotEmpty && filterCars(options, q).isEmpty) {
          widget.controller.text = q;
          widget.id.value = null;
        }
    }
    query.dispose();
  }

  /// The label and the value on a band; a tap opens the sheet.
  Widget _row(String label) {
    if (widget.options != null && !_typing) {
      return MoveraFieldRow(
        key: ValueKey(widget.fieldKey),
        label: label,
        value: widget.controller.text.trim(),
        onTap: widget.enabled ? _open : null,
        trailing: const MoveraStrokeIcon.chevron(),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoveraField(
          key: ValueKey(widget.fieldKey),
          label: label,
          controller: widget.controller,
          focusNode: _focus,
          enabled: widget.enabled,
          textCapitalization: widget.capitalization,
          hintText: widget.hint,
          onChanged: (_) => widget.id.value = null,
        ),
        if (widget.options != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 3.6, bottom: 4),
            child: MoveraTextButton(
              key: ValueKey('${widget.fieldKey}-back-to-list'),
              label: tr.carBackToList,
              onTap: () {
                setState(() => _typing = false);
                _open();
              },
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.label case final label?) return _row(label);
    if (widget.options == null || _typing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: ValueKey(widget.fieldKey),
            controller: widget.controller,
            focusNode: _focus,
            enabled: widget.enabled,
            textCapitalization: widget.capitalization,
            style: CarFormStyle.text(context),
            cursorColor: AuthPalette.of(context).carInk,
            decoration: CarFormStyle.decoration(context, hint: widget.hint),
            onChanged: (_) => widget.id.value = null,
          ),
          if (widget.options != null)
            TextButton(
              key: ValueKey('${widget.fieldKey}-back-to-list'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(top: 4),
                foregroundColor: AuthPalette.of(context).carInk,
              ),
              onPressed: () {
                setState(() => _typing = false);
                _open();
              },
              child: Text(
                tr.carBackToList,
                style: AuthText.urbanist(
                  size: 13,
                  weight: FontWeight.w600,
                  color: AuthPalette.of(context).carInk,
                ).copyWith(decoration: TextDecoration.underline),
              ),
            ),
        ],
      );
    }
    final text = widget.controller.text.trim();
    return InkWell(
      key: ValueKey(widget.fieldKey),
      onTap: widget.enabled ? _open : null,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        isEmpty: text.isEmpty,
        decoration: CarFormStyle.decoration(
          context,
          hint: widget.hint,
          suffix: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: widget.enabled
                ? AuthPalette.of(context).carInk
                : AuthPalette.of(context).carHint,
          ),
        ),
        child: Text(text, style: CarFormStyle.text(context)),
      ),
    );
  }
}

/// In the bottom sheet "Välj märke" / "Välj modell": search, the list, and
/// ALWAYS the bottom row "Annat – skriv själv" (empty search) or
/// 'Använd ”{query}”' (with text). [query] tells the field what was typed
/// when the sheet is closed without a pick.
class CarPickerSheet extends StatefulWidget {
  const CarPickerSheet({
    super.key,
    required this.kind,
    required this.options,
    required this.query,
    this.attribution,
  });

  final CarPickKind kind;
  final List<CarOption> options;
  final ValueNotifier<String> query;
  final String? attribution;

  @override
  State<CarPickerSheet> createState() => _CarPickerSheetState();
}

class _CarPickerSheetState extends State<CarPickerSheet> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // The keyboard is up at once, as before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final make = widget.kind == CarPickKind.make;
    final q = _search.text.trim();
    final shown = filterCars(widget.options, q);
    // As high as before: 86 % of the screen with the sheet's title and the
    // keyboard; the list scrolls under the search field.
    final media = MediaQuery.of(context);
    final height = math.max(
      160.0,
      media.size.height * .86 - 67.8 - media.viewInsets.bottom,
    );
    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoveraBand(
            children: [
              MoveraField(
                key: const ValueKey('car-picker-search'),
                label: make ? tr.carSearchMake : tr.carSearchModel,
                controller: _search,
                focusNode: _focus,
                textInputAction: TextInputAction.done,
                onChanged: (v) {
                  widget.query.value = v;
                  setState(() {});
                },
                // Klar: the same as closing (the close rule decides).
                onSubmitted: (_) => Navigator.of(context).pop(),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                const SizedBox(height: 14.3),
                if (shown.isNotEmpty) ...[
                  MoveraSection(make ? tr.carMakesHeader : tr.carModelsHeader),
                  const SizedBox(height: 6.5),
                  MoveraBand(
                    separator: MoveraSeparator.text,
                    children: [
                      for (final o in shown)
                        MoveraRow(
                          key: ValueKey('car-option-${o.id}'),
                          title: o.name,
                          chevron: false,
                          onTap: () => Navigator.of(context).pop(_Picked(o)),
                        ),
                    ],
                  ),
                ],
                if (q.isNotEmpty && shown.isEmpty)
                  MoveraNotice(
                    key: const ValueKey('car-no-match'),
                    make ? tr.carNoMakeMatch(q) : tr.carNoModelMatch(q),
                  ),
                const SizedBox(height: 14.3),
                MoveraBand(
                  children: [
                    MoveraRow(
                      key: const ValueKey('car-other'),
                      title: q.isEmpty ? tr.carOtherTypeIt : tr.carUseTyped(q),
                      subtitle: q.isNotEmpty
                          ? tr.carSavedAsTyped
                          : (make ? tr.carOtherMakeHelp : tr.carOtherModelHelp),
                      tone: MoveraTone.blue,
                      chevron: false,
                      onTap: () => Navigator.of(
                        context,
                      ).pop(q.isEmpty ? const _OtherEmpty() : _Typed(q)),
                    ),
                  ],
                ),
                if (widget.attribution?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 14.3),
                  MoveraInset(
                    child: KeepWordsText(
                      widget.attribution!,
                      textKey: const ValueKey('car-attribution'),
                      style: MoveraPageText.style(
                        11,
                        color: MoveraTokens.of(context).textSecond,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
