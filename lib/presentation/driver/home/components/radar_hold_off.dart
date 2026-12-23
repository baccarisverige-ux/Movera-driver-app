import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/widgets/movera_radar_orb.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// Q19: a long press on the Radar (the island's "Finding trips" or the
/// radar button) asks first. True: the driver chose Go offline.
Future<bool> showGoOfflineConfirm(BuildContext context) async {
  final off = await showDialog<bool>(
    context: context,
    builder: (context) => MoveraDialogTheme(
      child: AlertDialog(
        key: const ValueKey<String>('go-offline-confirm'),
        title: WholeWordsText(tr.goOfflineQuestion),
        content: Text(tr.youStopGettingTripOffersUntil),
        actions: [
          TextButton(
            key: const ValueKey<String>('go-offline-stay'),
            onPressed: () => popOwned(context, false),
            child: Text(tr.stayOnline),
          ),
          FilledButton(
            key: const ValueKey<String>('go-offline-yes'),
            onPressed: () => popOwned(context, true),
            child: Text(tr.goOffline),
          ),
        ],
        // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
        scrollable: isLargeText(context),
      ),
    ),
  );
  return off == true;
}

/// Wraps the online radar while the Home sheet is open: holding it for
/// [holdFor] fills a green ring around it, gives one vibration and calls
/// [onConfirmed] (on Home: "Go offline?"). Letting go early, or dragging,
/// undoes the ring.
class RadarHoldOff extends StatefulWidget {
  const RadarHoldOff({
    super.key,
    required this.child,
    required this.onConfirmed,
    this.holdFor = const Duration(milliseconds: 1000),
    this.size = 104,
    this.semanticsLabel,
    this.holdKey = const ValueKey<String>('home-radar-hold-off'),
    this.tapGoes = false,
    this.ownHaptics = true,
    this.tapHint = true,
    this.onTap,
    this.tapMax = const Duration(milliseconds: 500),
    this.onHoldStart,
    this.onHoldEnd,
  });

  /// Job 0.18.176 (owner 2026-11-28): the finger is down and the ring
  /// starts. Home parks new offers on the phone until [onHoldEnd].
  final VoidCallback? onHoldStart;

  /// Called exactly once after each [onHoldStart]: true when the hold
  /// filled (before [onConfirmed]), false when it was let go early,
  /// cancelled (finger moved off, app to background), disposed, or a
  /// watchdog ran out ([holdFor] + 500 ms). Never a stuck pause.
  final ValueChanged<bool>? onHoldEnd;

  /// How long after touching a finger-up still counts as a tap for
  /// [onTap] (owner 2026-11-28: 0.5 s).
  final Duration tapMax;

  /// Called on a tap (finger up within [tapMax]), when set: the
  /// sheet-down "Trip found · Tap for all" face opens the trip list
  /// (owner 2026-11-28). Null: [tapGoes] / [tapHint] decide.
  final VoidCallback? onTap;

  /// False: a short tap (let go before the hold fills) does nothing at
  /// all, no hint (Home with the sheet up, owner 2026-11-28). True (the
  /// trip dock): a tap shows the "Hold to go offline" hint.
  final bool tapHint;

  /// False when [onConfirmed] plays its own haptic (Home: going offline
  /// does, OnlineSwitchSound): no press click and no completion vibration
  /// here, so the driver feels one (follow-up 2026-11-26).
  final bool ownHaptics;

  /// Owner 2026-11-26 (Home): a plain tap also calls [onConfirmed], no
  /// hold needed. Off (the trip dock): a tap shows the "Hold" hint.
  final bool tapGoes;

  final Widget child;
  final VoidCallback onConfirmed;
  final Duration holdFor;
  final double size;

  /// What a screen reader says, e.g. "Hold to stop next trips".
  /// "Hold to go offline" by default.
  final String? semanticsLabel;
  final Key holdKey;

  @override
  State<RadarHoldOff> createState() => _RadarHoldOffState();
}

class _RadarHoldOffState extends State<RadarHoldOff>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // Job 0.18.176: to the background mid-hold ends it (never stuck).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _holding && !_fired) {
      _holdEnd(false);
      _hold.reverse();
    }
  }

  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: widget.holdFor,
    reverseDuration: const Duration(milliseconds: 220),
  )..addStatusListener(_onStatus);

  bool _fired = false;
  bool _tapOver = false;
  Timer? _tapTimer;
  bool _holding = false;
  Timer? _holdWatchdog;

  void _holdStart() {
    if (_holding) _holdEnd(false);
    _holding = true;
    _holdWatchdog?.cancel();
    _holdWatchdog = Timer(
      widget.holdFor + const Duration(milliseconds: 500),
      () => _holdEnd(false),
    );
    widget.onHoldStart?.call();
  }

  void _holdEnd(bool completed) {
    _holdWatchdog?.cancel();
    _holdWatchdog = null;
    if (!_holding) return;
    _holding = false;
    widget.onHoldEnd?.call(completed);
  }

  void _down() {
    _tapOver = false;
    _tapTimer?.cancel();
    _tapTimer = Timer(widget.tapMax, () => _tapOver = true);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _fired) {
      return;
    }
    _fired = true;
    if (widget.ownHaptics) HapticFeedback.heavyImpact();
    _holdEnd(true);
    widget.onConfirmed();
  }

  void _press() {
    _fired = false;
    if (widget.ownHaptics) HapticFeedback.selectionClick();
    _holdStart();
    _hold.forward();
  }

  // Also after a full hold: if the driver stays (Q19 "Stay online") the
  // ring empties and the next hold asks again.
  // Owner 2026-11-10: a tap (let go before the hold fills) shows a short
  // "Hold to go offline" hint so drivers know how to go offline.
  void _release() {
    if (!_fired) _holdEnd(false);
    if (!_fired) {
      if (widget.onTap != null) {
        // A tap is a finger up within [tapMax] of touching (owner
        // 2026-11-28: 0.5 s, same sheet up and down); a hold given up
        // later opens nothing and stays online.
        if (!_tapOver) widget.onTap!();
      } else if (widget.tapGoes) {
        _fired = true;
        widget.onConfirmed();
      } else if (widget.tapHint) {
        _showHint();
      }
    }
    _hold.reverse();
  }

  void _showHint() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey<String>('hold-to-go-offline-hint'),
          content: Text(tr.holdToGoOffline),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _holdEnd(false);
    _tapTimer?.cancel();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticsLabel ?? tr.holdToGoOffline,
      onLongPress: widget.onConfirmed,
      onTap: widget.onTap,
      child: Listener(
        onPointerDown: (_) => _down(),
        child: GestureDetector(
          key: widget.holdKey,
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(),
          onTapUp: (_) => _release(),
          onTapCancel: () {
            if (!_fired) _holdEnd(false);
            _hold.reverse();
          },
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                widget.child,
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _hold,
                    builder: (context, _) => _hold.value == 0
                        ? const SizedBox.shrink()
                        : CustomPaint(
                            size: Size.square(widget.size + 8),
                            painter: _HoldRingPainter(_hold.value),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldRingPainter extends CustomPainter {
  _HoldRingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      progress * 2 * math.pi,
      false,
      Paint()
        ..color = MoveraRadarOrb.offerAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_HoldRingPainter old) => old.progress != progress;
}
