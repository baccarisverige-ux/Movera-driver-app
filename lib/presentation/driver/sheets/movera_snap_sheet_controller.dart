import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:movera/widgets/movera_sheet_metrics.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

/// Shared finger-follow + SpringSimulation snap for Home and Active Ride.
class MoveraSnapSheetController {
  MoveraSnapSheetController({
    required this.panel,
    required TickerProvider vsync,
    this.reduceMotion,
    this.panelShown,
  }) : _vsync = vsync;

  final bool Function()? reduceMotion;

  /// Whether the panel is on screen now. `PanelController.isAttached` stays
  /// true after its panel is disposed (sliding_up_panel 2.0.0+1), so a screen
  /// that can take its panel away says so here (crash report 2026-12-13).
  final bool Function()? panelShown;
  final PanelController panel;
  final TickerProvider _vsync;
  double rangePx = 1;
  AnimationController? _spring;
  double? _target;

  double get position => _panelReady ? panel.panelPosition : 0;

  bool get isAttached => _panelReady;

  bool get _panelReady => panel.isAttached && (panelShown?.call() ?? true);

  bool get isSpringing => _spring != null;

  /// The running animation's panel speed in position units per second
  /// (what [keepHeight] carries over), 0 at rest.
  @visibleForTesting
  double get panelVelocity =>
      _spring == null ? 0 : (_positionVelocity?.call() ?? _spring!.velocity);

  /// The running animation's own value and speed (its controller units).
  @visibleForTesting
  (double, double)? get rawForTest =>
      _spring == null ? null : (_spring!.value, _spring!.velocity);

  /// Whether the running animation must not bounce (false at rest).
  @visibleForTesting
  bool get noOvershootForTest => _noOvershoot;

  void stopSpring() {
    _spring?.dispose();
    _spring = null;
    _noOvershoot = false;
    _positionVelocity = null;
  }

  /// SlidingUpPanel still starts a 410ms decelerate fling when
  /// `panelSnapping` is false. Assigning position stops that controller
  /// so our spring owns the settle.
  void stopPanelAnimation() {
    if (!_panelReady) {
      stopSpring();
      return;
    }
    panel.panelPosition = panel.panelPosition.clamp(0.0, 1.0);
  }

  /// [noOvershoot] keeps a fast release's speed but never lets it carry
  /// the sheet past [target] and back (no bounce at a stop). [spring]: a
  /// softer one than the app's own.
  Future<void> springTo(
    double target, {
    double velocityPxPerSec = 0,
    bool noOvershoot = false,
    SpringDescription? spring,
  }) async {
    stopSpring();
    if (!_panelReady) {
      return;
    }
    target = target.clamp(0.0, 1.0);
    stopPanelAnimation();
    if (reduceMotion?.call() == true) {
      stopSpring();
      panel.panelPosition = target;
      return;
    }
    final start = panel.panelPosition;
    if ((start - target).abs() < 0.003) {
      panel.panelPosition = target;
      return;
    }

    stopSpring();
    final controller = AnimationController.unbounded(vsync: _vsync);
    _spring = controller;
    var velocity = rangePx <= 0 ? 0.0 : -velocityPxPerSec / rangePx;
    if (noOvershoot) {
      // A spring at least critically damped crosses its target only when
      // it heads there faster than its natural frequency times the gap.
      final spring = MoveraSheetMetrics.spring;
      final limit =
          math.sqrt(spring.stiffness / spring.mass) * (target - start).abs();
      if (velocity * (target - start) > 0 && velocity.abs() > limit) {
        velocity = velocity.sign * limit;
      }
    }
    _target = target;
    _noOvershoot = noOvershoot;
    // An unbounded spring's value is the panel position: its speed is too.
    _positionVelocity = () => controller.velocity;
    final simulation = SpringSimulation(
      spring ?? MoveraSheetMetrics.spring,
      start,
      target,
      velocity,
    );
    controller.addListener(() {
      if (!_panelReady) {
        stopSpring();
        return;
      }
      panel.panelPosition = controller.value.clamp(0.0, 1.0);
    });
    try {
      await controller.animateWith(simulation).orCancel;
      if (kDebugMode) {
        debugPrint(
          'SHEET spring-end position=$position target=$target velocity=$velocityPxPerSec',
        );
      }
    } on TickerCanceled {
      // A new drag or disposal owns the panel now.
    } finally {
      if (identical(_spring, controller)) {
        controller.dispose();
        _spring = null;
        _noOvershoot = false;
        _positionVelocity = null;
      }
    }
  }

  /// Owner 2026-11-26: the radar switch brings the sheet down in one
  /// smooth ease-out, no stop on the way and no bounce. Reduce motion:
  /// it is there at once.
  Future<void> easeTo(
    double target, {
    Duration duration = const Duration(milliseconds: 550),
    Curve curve = Curves.easeOutCubic,
  }) async {
    stopSpring();
    if (!_panelReady) {
      return;
    }
    target = target.clamp(0.0, 1.0);
    stopPanelAnimation();
    final start = panel.panelPosition;
    if (reduceMotion?.call() == true || (start - target).abs() < 0.003) {
      panel.panelPosition = target;
      return;
    }
    final controller = AnimationController(vsync: _vsync, duration: duration);
    _spring = controller;
    _target = target;
    _noOvershoot = true;
    final path = Tween<double>(
      begin: start,
      end: target,
    ).chain(CurveTween(curve: curve));
    // Follow-up 2026-11-26: this controller runs 0..1 over [duration], so
    // the panel's speed is the path's slope times the controller's speed.
    _positionVelocity = () {
      // Cubic curves are solved to about 0.001, so the slope is taken
      // over a wider, centred step.
      const step = 0.02;
      final t = controller.value.clamp(step, 1.0 - step);
      final slope =
          (path.transform(t + step) - path.transform(t - step)) / (2 * step);
      return slope * controller.velocity;
    };
    controller.addListener(() {
      if (!_panelReady) {
        stopSpring();
        return;
      }
      panel.panelPosition = path.transform(controller.value).clamp(0.0, 1.0);
    });
    try {
      await controller.forward().orCancel;
    } on TickerCanceled {
      // A new drag or disposal owns the panel now.
    } finally {
      if (identical(_spring, controller)) {
        controller.dispose();
        _spring = null;
        // Follow-up 2026-11-26: the ease's no-bounce does not stay behind.
        _noOvershoot = false;
        _positionVelocity = null;
      }
    }
  }

  bool _noOvershoot = false;

  /// The running animation's panel speed (position units per second).
  double Function()? _positionVelocity;

  /// The sheet's travel changed to [newRangePx] (its content was measured
  /// again). Keeps the sheet's height on screen instead of letting it jump,
  /// then goes on to the matching stop: [mapStop] turns an old stop (a
  /// running spring's target, or where the sheet rests) into the new one,
  /// or returns null for a position that is not a stop. [settle] false
  /// (a finger on the sheet) only keeps the height.
  void keepHeight(
    double newRangePx, {
    required double? Function(double oldStop) mapStop,
    bool settle = true,
  }) {
    final oldRange = rangePx;
    rangePx = newRangePx;
    if (!_panelReady) {
      stopSpring();
      return;
    }
    if (oldRange <= 1 || newRangePx <= 1) {
      return;
    }
    final spring = _spring;
    final target = _target;
    final noOvershoot = spring != null && _noOvershoot;
    final velocityPx = spring == null ? 0.0 : panelVelocity * oldRange;
    if ((newRangePx - oldRange).abs() < 0.5) {
      // Same travel, but the stop a running spring heads for moved.
      final moved = spring == null || target == null ? null : mapStop(target);
      if (moved != null && (moved - target!).abs() > 0.001) {
        unawaited(
          springTo(
            moved,
            velocityPxPerSec: -velocityPx,
            noOvershoot: noOvershoot,
          ),
        );
      }
      return;
    }
    // The panel's own open/close animation runs to its end.
    if (spring == null && panel.isPanelAnimating) {
      return;
    }
    final oldPosition = panel.panelPosition;
    stopSpring();
    final position = (oldPosition * oldRange / newRangePx).clamp(0.0, 1.0);
    panel.panelPosition = position;
    if (spring != null && target != null) {
      final next = mapStop(target) ?? target;
      // Speed away from the new stop would only carry past it and back.
      final toward = velocityPx * (next - position) > 0;
      unawaited(
        springTo(
          next,
          velocityPxPerSec: toward ? -velocityPx : 0,
          noOvershoot: noOvershoot,
        ),
      );
      return;
    }
    final stop = settle ? mapStop(oldPosition) : null;
    if (stop != null) {
      unawaited(springTo(stop, noOvershoot: true));
    }
  }

  Future<void> snapToNearest({
    required double snapPoint,
    required double velocityPxPerSec,
  }) {
    final target = MoveraSheetMetrics.targetPosition(
      position: position,
      velocityPxPerSec: velocityPxPerSec,
      snap: snapPoint,
    );
    return springTo(target, velocityPxPerSec: velocityPxPerSec);
  }

  void dispose() => stopSpring();
}
