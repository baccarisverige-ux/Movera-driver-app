import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';

/// v0.18.178 black and white look of the whole "Lägg till bil" screen
/// (owner 2026-11-28): white ground, black text, thin light-grey borders,
/// black selected chip, full-width black button (light grey while off).
abstract final class CarFormStyle {
  static const ink = Color(0xFF000000);
  static const border = Color(0xFFE3E3E3);
  static const chipBorder = Color(0xFFD6D6D6);
  static const hint = Color(0xFF6B6B6B);
  static const disabled = Color(0xFFE6E6E6);
  static const disabledText = Color(0xFF8A8A8A);

  static TextStyle label() =>
      AuthText.urbanist(size: 14, weight: FontWeight.w600, color: ink);
  static TextStyle text() => AuthText.urbanist(size: 15, color: ink);
  static TextStyle hintText() =>
      AuthText.urbanist(size: 13.5, height: 1.4, color: hint);

  static OutlineInputBorder _b(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: w),
  );

  static InputDecoration decoration({String? hint, Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: AuthText.urbanist(size: 15, color: CarFormStyle.hint),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: _b(border),
        enabledBorder: _b(border),
        disabledBorder: _b(border),
        focusedBorder: _b(ink, 1.4),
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
  Widget build(BuildContext context) => HeightOrMore(
    width: double.infinity,
    height: 52,
    child: FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: CarFormStyle.ink,
        foregroundColor: Colors.white,
        disabledBackgroundColor: CarFormStyle.disabled,
        disabledForegroundColor: CarFormStyle.disabledText,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Colors.white,
              ),
            )
          : KeepWordsText(
              label,
              textAlign: TextAlign.center,
              style: AuthText.urbanist(
                size: 16,
                weight: FontWeight.w700,
                color: onPressed == null
                    ? CarFormStyle.disabledText
                    : Colors.white,
              ),
            ),
    ),
  );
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
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: onSelected,
    showCheckmark: false,
    selectedColor: CarFormStyle.ink,
    backgroundColor: Colors.white,
    labelStyle: AuthText.urbanist(
      size: 13,
      weight: FontWeight.w600,
      color: selected ? Colors.white : CarFormStyle.ink,
    ),
    side: BorderSide(
      color: selected ? CarFormStyle.ink : CarFormStyle.chipBorder,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  );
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
    this.attribution,
    this.capitalization = TextCapitalization.words,
    this.label,
  });

  /// Driver new design (P3, wadd1.png): with a label, the field has the
  /// shared look ([MoveraFieldRow] to pick, [MoveraField] to type) and is a
  /// child of a band. Without one, the look of the other forms, unchanged.
  final String? label;

  final String fieldKey;
  final CarPickKind kind;
  final TextEditingController controller;
  final ValueNotifier<String?> id;
  final List<CarOption>? options;
  final bool enabled;
  final String? hint;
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => CarPickerSheet(
        kind: widget.kind,
        options: options,
        query: query,
        attribution: widget.attribution,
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

  @override
  Widget build(BuildContext context) {
    if (widget.label case final label?) return _shared(label);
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
            style: CarFormStyle.text(),
            cursorColor: CarFormStyle.ink,
            decoration: CarFormStyle.decoration(hint: widget.hint),
            onChanged: (_) => widget.id.value = null,
          ),
          if (widget.options != null)
            TextButton(
              key: ValueKey('${widget.fieldKey}-back-to-list'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(top: 4),
                foregroundColor: CarFormStyle.ink,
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
                  color: CarFormStyle.ink,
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
          hint: widget.hint,
          suffix: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: widget.enabled ? CarFormStyle.ink : CarFormStyle.hint,
          ),
        ),
        child: Text(text, style: CarFormStyle.text()),
      ),
    );
  }

  /// wadd1.png: the same field in the shared look.
  Widget _shared(String label) {
    if (widget.options == null || _typing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
              padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: MoveraTextButton(
                  key: ValueKey('${widget.fieldKey}-back-to-list'),
                  label: tr.carBackToList,
                  onTap: () {
                    setState(() => _typing = false);
                    _open();
                  },
                ),
              ),
            ),
        ],
      );
    }
    final text = widget.controller.text.trim();
    return MoveraFieldRow(
      key: ValueKey(widget.fieldKey),
      label: label,
      value: text.isEmpty ? (widget.hint ?? '') : text,
      placeholder: text.isEmpty,
      onTap: widget.enabled ? _open : null,
      trailing: widget.enabled
          ? null
          : const MoveraStrokeIcon.chevron(color: MoveraPageColors.off),
    );
  }
}

/// The bottom sheet "Välj märke" / "Välj modell": search, the list, and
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

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final make = widget.kind == CarPickKind.make;
    final q = _search.text.trim();
    final shown = filterCars(widget.options, q);
    final height = MediaQuery.sizeOf(context).height * 0.86;
    return SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      make ? tr.carPickMake : tr.carPickModel,
                      style: AuthText.urbanist(
                        size: 18,
                        weight: FontWeight.w700,
                        color: CarFormStyle.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('car-picker-close'),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: CarFormStyle.ink,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
              child: TextField(
                key: const ValueKey('car-picker-search'),
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.done,
                style: CarFormStyle.text(),
                cursorColor: CarFormStyle.ink,
                decoration:
                    CarFormStyle.decoration(
                      hint: make ? tr.carSearchMake : tr.carSearchModel,
                    ).copyWith(
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: CarFormStyle.hint,
                      ),
                    ),
                onChanged: (v) {
                  widget.query.value = v;
                  setState(() {});
                },
                // Klar: the same as closing (the close rule decides).
                onSubmitted: (_) => Navigator.of(context).pop(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  if (shown.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 6, 0, 4),
                      child: Text(
                        make ? tr.carMakesHeader : tr.carModelsHeader,
                        style: AuthText.urbanist(
                          size: 12,
                          weight: FontWeight.w700,
                          color: CarFormStyle.hint,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  for (final o in shown)
                    InkWell(
                      key: ValueKey('car-option-${o.id}'),
                      onTap: () => Navigator.of(context).pop(_Picked(o)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: CarFormStyle.border),
                          ),
                        ),
                        child: Text(o.name, style: CarFormStyle.text()),
                      ),
                    ),
                  if (q.isNotEmpty && shown.isEmpty)
                    Padding(
                      key: const ValueKey('car-no-match'),
                      padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
                      child: Text(
                        make ? tr.carNoMakeMatch(q) : tr.carNoModelMatch(q),
                        style: CarFormStyle.text(),
                      ),
                    ),
                  const SizedBox(height: 12),
                  _OtherRow(
                    title: q.isEmpty ? tr.carOtherTypeIt : tr.carUseTyped(q),
                    help: q.isNotEmpty
                        ? tr.carSavedAsTyped
                        : (make ? tr.carOtherMakeHelp : tr.carOtherModelHelp),
                    onTap: () => Navigator.of(
                      context,
                    ).pop(q.isEmpty ? const _OtherEmpty() : _Typed(q)),
                  ),
                  if (widget.attribution != null &&
                      widget.attribution!.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      widget.attribution!,
                      key: const ValueKey('car-attribution'),
                      style: AuthText.urbanist(
                        size: 11,
                        color: CarFormStyle.hint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OtherRow extends StatelessWidget {
  const _OtherRow({
    required this.title,
    required this.help,
    required this.onTap,
  });

  final String title;
  final String help;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: const ValueKey('car-other'),
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CarFormStyle.ink),
      ),
      child: Row(
        children: [
          const Icon(Icons.edit_outlined, color: CarFormStyle.ink, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AuthText.urbanist(
                    size: 15,
                    weight: FontWeight.w700,
                    color: CarFormStyle.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(help, style: CarFormStyle.hintText()),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
