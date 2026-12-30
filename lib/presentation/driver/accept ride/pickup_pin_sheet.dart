import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:flutter/services.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/widgets/large_text.dart';

/// Contract v0.18.8 (owner G6 decision 2) and v0.18.175 (owner FINAL PIN UX
/// 2026-11-29, decisions/session-2026-11-06.md end): before "Start trip" on
/// a trip with `pinRequired`, the whole sheet slides up into the PIN entry:
/// 4 large boxes and the number keyboard. The 4th digit sends the code
/// ([submit] = verify, board, start); the entry closes with true once it was
/// right. A wrong code shakes, clears and lets him retry. ✕, a swipe down
/// and the system back always close it (false): he is back on the waiting
/// sheet, nothing started. [first] is a refusal already known (a lock, a
/// `pin_required` from the slide). The driver never sees the code itself.
Future<bool> showPickupPinSheet(
  BuildContext context, {
  required Future<PickupPinOutcome> Function(String pin) submit,
  PickupPinOutcome? first,
}) async {
  final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final top = DriverPageTop.heightOf(context);
  final done = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr.cancel,
    barrierColor: const Color(0x59000000),
    transitionDuration: reduce
        ? Duration.zero
        : const Duration(milliseconds: 320),
    pageBuilder: (sheetContext, _, _) =>
        PickupPinSheet(submit: submit, first: first),
    transitionBuilder: (context, animation, _, child) {
      final curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return DriverPageTop.keepFree(
        top,
        SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curve),
          child: child,
        ),
      );
    },
  );
  return done ?? false;
}

class PickupPinSheet extends StatelessWidget {
  const PickupPinSheet({super.key, required this.submit, this.first});

  final Future<PickupPinOutcome> Function(String pin) submit;
  final PickupPinOutcome? first;

  static const double heightFactor = 0.92;

  void _close(BuildContext context) => Navigator.of(context).pop(false);

  /// The code was right. The safety toolkit may lie on top by now: it stays,
  /// and only this entry leaves.
  void _done(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      Navigator.of(context).pop(true);
    } else if (route.isActive) {
      Navigator.of(context).removeRoute(route, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: GestureDetector(
        // Swipe down anywhere on the entry closes it.
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 250) _close(context);
        },
        child: Material(
          key: const ValueKey('pickup-pin-screen'),
          color: MoveraTokens.of(context).surfaceRaised,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: SizedBox(
            width: double.infinity,
            height: media.size.height * heightFactor,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Stays while the rest scrolls (large text over the
                    // keyboard): one tap leads back to the ride.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
                      child: Row(
                        children: [
                          const Spacer(),
                          Container(
                            key: const ValueKey('pickup-pin-handle'),
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(left: 48),
                            decoration: BoxDecoration(
                              color: MoveraTokens.of(context).waitLine,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            key: const ValueKey('pickup-pin-close'),
                            tooltip: tr.cancel,
                            onPressed: () => _close(context),
                            icon: const Icon(Icons.close_rounded, size: 26),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: PickupPinField(
                          submit: submit,
                          first: first,
                          autofocus: true,
                          onDone: () => _done(context),
                        ),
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

/// The rider's code: 4 large boxes over a hidden number field, the error
/// line under them. The 4th digit sends [submit]; [onDone] runs once right.
class PickupPinField extends StatefulWidget {
  const PickupPinField({
    super.key,
    required this.submit,
    required this.onDone,
    this.first,
    this.autofocus = false,
  });

  final Future<PickupPinOutcome> Function(String pin) submit;
  final VoidCallback onDone;
  final PickupPinOutcome? first;
  final bool autofocus;

  @override
  State<PickupPinField> createState() => _PickupPinFieldState();
}

class _PickupPinFieldState extends State<PickupPinField>
    with SingleTickerProviderStateMixin {
  final _field = TextEditingController();
  final _focus = FocusNode();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  PickupPinOutcome? _outcome;
  bool _sending = false;
  DateTime? _lockedUntil;
  Timer? _unlock;

  @override
  void initState() {
    super.initState();
    _show(widget.first);
    _field.addListener(() {
      setState(() {});
      // Owner 2026-11-29: the ride starts as soon as 4 digits are typed.
      if (PickupPinOutcome.valid(_field.text)) _send();
    });
  }

  @override
  void dispose() {
    _unlock?.cancel();
    _shake.dispose();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _locked =>
      _outcome?.result == PickupPinResult.blocked ||
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  void _show(PickupPinOutcome? outcome) {
    _outcome = outcome == null || outcome.result == PickupPinResult.required
        ? null
        : outcome;
    _unlock?.cancel();
    _lockedUntil = null;
    if (outcome?.result == PickupPinResult.locked) {
      final wait = outcome!.lockedFor ?? const Duration(minutes: 5);
      _lockedUntil = DateTime.now().add(wait);
      // The field opens again when the lock is over.
      _unlock = Timer(wait, () {
        if (!mounted) return;
        setState(() {
          _lockedUntil = null;
          _outcome = null;
        });
      });
    }
  }

  Future<void> _send() async {
    final pin = _field.text;
    if (_sending || _locked || !PickupPinOutcome.valid(pin)) return;
    setState(() => _sending = true);
    final outcome = await widget.submit(pin);
    if (!mounted) return;
    if (outcome.ok) {
      _focus.unfocus();
      widget.onDone();
      return;
    }
    setState(() {
      _sending = false;
      _field.clear();
      _show(outcome);
    });
    if (outcome.result == PickupPinResult.wrong &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      HapticFeedback.heavyImpact();
      unawaited(_shake.forward(from: 0));
    }
    if (!_locked) _focus.requestFocus();
  }

  /// The four boxes need 4 x 64 + 3 x 12 points. On a narrower phone (320
  /// wide) boxes and gaps shrink together so the row fits, centred; at 360
  /// and wider nothing changes (L-PIN-BOX-WIDE).
  static const double _boxWidth = 64;
  static const double _gap = 12;
  static const double _rowWidth = 4 * _boxWidth + 3 * _gap;

  static Widget _dot(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      color: MoveraTokens.of(context).waitInk,
      fontSize: 34,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _box(int i, double width) {
    final text = _field.text;
    final filled = i < text.length;
    final current = i == text.length && _focus.hasFocus && !_locked;
    final error = _outcome?.result == PickupPinResult.wrong;
    return Container(
      key: ValueKey('pickup-pin-box-$i'),
      width: width,
      height: 76,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).waitGround,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: error
              ? MoveraTokens.of(context).waitRed
              : current
              ? MoveraTokens.of(context).waitInk
              : MoveraTokens.of(context).waitLine,
          width: current || error ? 2 : 1,
        ),
      ),
      // Job 7: with the largest text the dot is drawn smaller to stay whole
      // in its box; where it fits (normal text) nothing changes. An empty
      // box keeps its plain empty text.
      child: filled
          ? FittedBox(fit: BoxFit.scaleDown, child: _dot(context, '•'))
          : _dot(context, ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _outcome?.text;
    final hasError = error != null && error.isNotEmpty;
    return Column(
      key: const ValueKey('pickup-pin-block'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _wholeWordsText(
          tr.g6PinTitle,
          style: TextStyle(
            color: MoveraTokens.of(context).waitInk,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr.g6PinAsk,
          style: TextStyle(
            color: MoveraTokens.of(context).waitMuted,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 28),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              math.sin(_shake.value * math.pi * 6) * 10 * (1 - _shake.value),
              0,
            ),
            child: child,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _locked ? null : _focus.requestFocus,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // The real field: invisible, it brings the number keyboard.
                Opacity(
                  opacity: 0,
                  child: SizedBox(
                    height: 76,
                    child: TextField(
                      key: const ValueKey('pickup-pin-field'),
                      controller: _field,
                      focusNode: _focus,
                      autofocus: widget.autofocus,
                      enabled: !_locked && !_sending,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      showCursor: false,
                      enableInteractiveSelection: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final fit = math.min(
                        1.0,
                        constraints.maxWidth / _rowWidth,
                      );
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            if (i > 0) SizedBox(width: _gap * fit),
                            _box(i, _boxWidth * fit),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // From text 1.6 the box grows: a refusal is read to its end.
        HeightOrMore(
          height: 44,
          child: _sending
              ? const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : Text(
                  hasError ? error : tr.g6PinFourDigits,
                  textAlign: TextAlign.center,
                  maxLines: isLargeText(context) ? null : 3,
                  style: TextStyle(
                    color: hasError
                        ? MoveraTokens.of(context).waitRed
                        : MoveraTokens.of(context).waitMuted,
                    fontSize: 15,
                    fontWeight: hasError ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
        ),
      ],
    );
  }
}

/// L-CASH-AMOUNT-LARGE-TEXT (job 7): a title that never breaks inside a
/// word. Where every word fits the width (normal text) it is the same
/// Text; where the longest word would not fit, the text size is held just
/// so far that it does.
Widget _wholeWordsText(
  String text, {
  Key? key,
  required TextStyle style,
  TextAlign? textAlign,
}) => LayoutBuilder(
  builder: (context, box) {
    Widget plain() => Text(text, key: key, style: style, textAlign: textAlign);
    if (!box.hasBoundedWidth) return plain();
    final scaler = MediaQuery.textScalerOf(context);
    final full = DefaultTextStyle.of(context).style.merge(style);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: full),
        textScaler: scaler,
        textDirection: direction,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    if (widest <= box.maxWidth) return plain();
    final held = scaler.scale(1) * box.maxWidth / widest * 0.98;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: math.max(1.0, held),
      child: plain(),
    );
  },
);
