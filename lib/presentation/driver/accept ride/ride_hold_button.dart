import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';

/// Start trip and Finish trip (owner 2026-12-23, hold-pro.mp4): the driver
/// keeps his finger on the button. It sinks a little and turns white from
/// below; the blue fills it from the side in 1.5 seconds. Only then
/// [onDone] runs: once for one finger, never again before it has ended. A
/// short touch, or a finger that slips off, does nothing and says [hint].
///
/// A screen reader, a keyboard and switch control do not hold: they press,
/// with the question of before where [askFirst] is set.
class RideHoldButton extends StatefulWidget {
  const RideHoldButton({
    super.key,
    required this.label,
    required this.hint,
    required this.onDone,
    this.askFirst = true,
    this.tapOnly = false,
  });

  final String label, hint;
  final Future<void> Function() onDone;
  final bool askFirst;

  /// Where the rider's code is needed: a normal tap opens the code.
  final bool tapOnly;

  static const white = Duration(milliseconds: 200);
  static const fill = Duration(milliseconds: 1500);

  @override
  State<RideHoldButton> createState() => _RideHoldButtonState();
}

class _RideHoldButtonState extends State<RideHoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold =
      AnimationController(
        vsync: this,
        duration: RideHoldButton.white + RideHoldButton.fill,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) unawaited(_run(held: true));
      });

  int? _pointer;
  bool _holding = false, _running = false, _slow = false, _hinted = false;
  Timer? _hintTimer, _slowTimer;

  @override
  void didUpdateWidget(RideHoldButton old) {
    super.didUpdateWidget(old);
    // Another step: a finger that is still down belongs to the old one.
    if (old.label != widget.label || old.tapOnly != widget.tapOnly) {
      _hintTimer?.cancel();
      _hinted = false;
      if (_holding) {
        _holding = false;
        _hold.animateBack(0, duration: const Duration(milliseconds: 250));
      }
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _slowTimer?.cancel();
    _hold.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    if (_running || widget.tapOnly) return;
    HapticFeedback.lightImpact();
    _hintTimer?.cancel();
    setState(() {
      _holding = true;
      _hinted = false;
    });
    _hold.forward(from: 0);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer || !_holding || !mounted) return;
    final box = context.findRenderObject();
    if (box is RenderBox &&
        !(Offset.zero & box.size)
            .inflate(24)
            .contains(box.globalToLocal(event.position))) {
      _letGo();
    }
  }

  void _up(PointerEvent event) {
    // The finger may leave after the button did (another step, a cancel).
    if (event.pointer != _pointer || !mounted) return;
    _pointer = null;
    if (_holding) _letGo(hint: event is PointerUpEvent);
  }

  void _letGo({bool hint = true}) {
    _holding = false;
    _hold.animateBack(0, duration: const Duration(milliseconds: 250));
    if (hint) {
      _hinted = true;
      _hintTimer = Timer(const Duration(milliseconds: 1700), () {
        if (mounted) setState(() => _hinted = false);
      });
    }
    if (mounted) setState(() {});
  }

  Future<void> _run({bool held = false}) async {
    if (_running || (held && !_holding)) return;
    _slowTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _slow = true);
    });
    setState(() {
      _running = true;
      _holding = false;
    });
    HapticFeedback.heavyImpact();
    try {
      await widget.onDone();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr.actionCouldNotBeCompletedPlease)),
        );
      }
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        _hold.value = 0;
        setState(() => _running = _slow = false);
      }
    }
  }

  Future<void> _press() async {
    if (_running) return;
    if (widget.askFirst && !widget.tapOnly) {
      final yes = await showMoveraConfirm(
        context,
        title: widget.label,
        body: tr.confirmThisTripActionQuestion,
        cancel: tr.cancel,
        confirm: tr.confirm,
      );
      if (!mounted || yes != true) return;
    }
    await _run();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: !_running,
      excludeSemantics: true,
      label: widget.label,
      onTap: _running ? null : _press,
      child: FocusableActionDetector(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              unawaited(_press());
              return null;
            },
          ),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: GestureDetector(
            excludeFromSemantics: true,
            onTap: widget.tapOnly ? () => unawaited(_press()) : null,
            child: AnimatedScale(
              scale: _holding && !still ? .97 : 1,
              duration: const Duration(milliseconds: 150),
              child: SizedBox(
                height: RideSheet.buttonHeight,
                width: double.infinity,
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) => _layers(context, still),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layers(BuildContext context, bool still) {
    final seconds = _hold.value * 1.7;
    final whiteIn = (seconds / .2).clamp(0.0, 1.0);
    final x = ((seconds - .2) / 1.5).clamp(0.0, 1.0);
    // Reduced motion: white at once; the blue still shows how long.
    final white = _running
        ? 0.0
        : still
        ? (_holding ? 1.0 : 0.0)
        : 1 - math.pow(1 - whiteIn, 3).toDouble();
    final blue = _running ? 0.0 : .35 * x * x + .65 * x;
    final text = _holding
        ? tr.rideHoldKeep
        : _hinted
        ? widget.hint
        : widget.label;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget layer(Color color, Color words) => ColoredBox(
      color: color,
      child: Center(
        child: _slow && words == Colors.white
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : RideButtonLabel(text, color: words),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          if (white > .02)
            BoxShadow(
              color: Color.fromRGBO(30, 50, 90, .24 * white),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          fit: StackFit.expand,
          children: [
            layer(RideSheet.blue, Colors.white),
            if (white > 0)
              ClipRect(
                clipper: _FromBelow(white),
                child: ExcludeSemantics(
                  child: layer(Colors.white, RideSheet.blue),
                ),
              ),
            if (blue > 0)
              ClipPath(
                key: const ValueKey<String>('ride-hold-fill'),
                clipper: _FromSide(blue, rtl: rtl),
                child: ExcludeSemantics(
                  child: layer(RideSheet.blue, Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FromBelow extends CustomClipper<Rect> {
  const _FromBelow(this.part);

  final double part;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, size.height * (1 - part), size.width, size.height);

  @override
  bool shouldReclip(_FromBelow old) => old.part != part;
}

/// The blue, with a round front; from the right in a right-to-left
/// language.
class _FromSide extends CustomClipper<Path> {
  const _FromSide(this.part, {required this.rtl});

  final double part;
  final bool rtl;

  @override
  Path getClip(Size size) {
    final width = size.width * part;
    final front = Radius.circular(width < 50 ? 12 : 25);
    const back = Radius.circular(25);
    return Path()..addRRect(
      rtl
          ? RRect.fromLTRBAndCorners(
              size.width - width,
              0,
              size.width,
              size.height,
              topLeft: front,
              bottomLeft: front,
              topRight: back,
              bottomRight: back,
            )
          : RRect.fromLTRBAndCorners(
              0,
              0,
              width,
              size.height,
              topLeft: back,
              bottomLeft: back,
              topRight: front,
              bottomRight: front,
            ),
    );
  }

  @override
  bool shouldReclip(_FromSide old) => old.part != part || old.rtl != rtl;
}

/// The words of a button: one line, drawn smaller where they do not fit.
class RideButtonLabel extends StatelessWidget {
  const RideButtonLabel(this.text, {super.key, this.color = Colors.white});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.8),
        style: RideSheet.label.copyWith(color: color),
      ),
    ),
  );
}

/// The blue button of the lower part with a normal tap: I've arrived,
/// Arrive at the stop, Collect cash.
class RideTapButton extends StatelessWidget {
  const RideTapButton({
    super.key,
    this.buttonKey,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.semanticsHint,
  });

  final Key? buttonKey;
  final String label;
  final VoidCallback onPressed;
  final bool busy;
  final String? semanticsHint;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: RideSheet.buttonHeight,
    child: FilledButton(
      key: buttonKey,
      onPressed: busy ? null : onPressed,
      style: const ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(RideSheet.blue),
        foregroundColor: WidgetStatePropertyAll(Colors.white),
        elevation: WidgetStatePropertyAll(0),
        padding: WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(StadiumBorder()),
      ),
      child: busy
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: Colors.white,
              ),
            )
          : Semantics(hint: semanticsHint, child: RideButtonLabel(label)),
    ),
  );
}

/// "Trip started" with its check mark, in the button's place.
class RideDoneButton extends StatelessWidget {
  const RideDoneButton({super.key, required this.label});

  final String label;

  /// How long it stays before the sheet closes.
  static const stays = Duration(milliseconds: 750);

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: label,
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 400),
      builder: (context, t, _) => Transform.scale(
        scale: 1 + .03 * math.sin(math.min(1, t * 1.15) * math.pi),
        child: Container(
          height: RideSheet.buttonHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            color: RideSheet.blue,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Opacity(
            opacity: math.min(1, t * 1.8),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(width: 10),
                    CustomPaint(
                      size: const Size.square(22),
                      painter: _Check(t),
                    ),
                    RideButtonLabel(label),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Check extends CustomPainter {
  const _Check(this.part);

  final double part;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 26;
    final way =
        (Path()
              ..moveTo(5 * k, 14 * k)
              ..lineTo(11 * k, 20 * k)
              ..lineTo(21.5 * k, 7 * k))
            .computeMetrics()
            .first;
    canvas.drawPath(
      way.extractPath(0, way.length * part),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.3 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Check old) => old.part != part;
}
