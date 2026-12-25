import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';

/// The numbers of the approved film (owner 2026-12-25, Rules repo,
/// plan/pictures/rider-account/pull-up-end-6-ressort-small.cjs). It is drawn
/// on a phone 480 wide that stands for an iPhone of 402 points.
abstract final class PullUpFilm {
  static const double scale = 402 / 480;
  static const double most = 172 * scale;
  static const double give = 185 * scale;

  /// The pull at which it goes back by itself.
  static const double full = 140 * scale;

  /// The firm vibration, then the way back.
  static const Duration hold = Duration(milliseconds: 150);
  static const Duration back = Duration(seconds: 1);

  /// How far the content follows a finger that went [finger] up.
  static double pull(double finger) => most * (1 - math.exp(-finger / give));

  static double fingerFor(double pull) => -give * math.log(1 - pull / most);

  /// How full the ring is, 0 to 1.
  static double fill(double pull) =>
      ((pull / scale - 34) / 106).clamp(0.0, 1.0);

  /// The way back of [from], [t] seconds after it began: it swings a few
  /// points past the end (below 0) and comes to rest.
  static double backFrom(double from, double t) =>
      t >= 1 ? 0 : from * math.exp(-7 * t) * math.cos(7 * t);
}

/// Around a part where [PullUpEnd] is off (offer cards), or only on while
/// [open] says so (a sheet that can still open further opens first).
class PullUpEndGate extends InheritedWidget {
  const PullUpEndGate({
    super.key,
    this.open,
    this.covered = 0,
    required super.child,
  });

  /// Null: always off.
  final bool Function()? open;

  /// How much of the bottom a bar with buttons lies over: the ring stands
  /// above it.
  final double covered;

  @override
  bool updateShouldNotify(PullUpEndGate old) => false;
}

/// Pulling further up at the end of a page, a list or a sheet: the content
/// follows with more and more resistance, a small ring under it fills with a
/// spring inside, and at the maximum it goes back by itself. It does nothing
/// else.
///
/// The scroll position never passes its end: only the picture moves, as in
/// Flutter's own stretch, so nothing that reads the position sees this.
/// `MoveraScrollBehavior` puts it around every scroll view; it stays still
/// in a horizontal one, a wheel, a list inside a list, a text field and
/// under a [PullUpEndGate].
class PullUpEnd extends StatefulWidget {
  const PullUpEnd({super.key, required this.child});

  final Widget child;

  /// Lower than this there is no room for the ring.
  static const double leastHeight = 120;

  @override
  State<PullUpEnd> createState() => _PullUpEndState();
}

class _PullUpEndState extends State<PullUpEnd>
    with SingleTickerProviderStateMixin {
  final GlobalKey _box = GlobalKey();
  late final Ticker _ticker = createTicker(_tick);

  double _finger = 0, _pull = 0, _from = 0;
  int _steps = 0;

  /// Seconds since the maximum; below 0: not reached.
  double _since = -1;

  /// The maximum was reached: nothing more until a new touch.
  bool _done = false;
  final Set<int> _down = {};

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  PullUpEndGate? get _gate =>
      context.getInheritedWidgetOfExactType<PullUpEndGate>();

  /// The scroll view this stands in.
  ScrollableState? get _own =>
      context.findAncestorStateOfType<ScrollableState>();

  bool get _applies {
    final own = _own;
    if (own == null ||
        axisDirectionToAxis(own.axisDirection) != Axis.vertical) {
      return false;
    }
    final controller = own.widget.controller;
    if (controller is FixedExtentScrollController ||
        controller is PageController) {
      return false;
    }
    final position = own.position;
    if (!position.physics.allowUserScrolling ||
        !position.hasContentDimensions ||
        !position.hasViewportDimension ||
        position.viewportDimension - (_gate?.covered ?? 0) <
            PullUpEnd.leastHeight) {
      return false;
    }
    final gate = _gate;
    if (gate != null && !(gate.open?.call() ?? false)) return false;
    // A list inside a list: the outer one has the end.
    var outer = own.context.findAncestorStateOfType<ScrollableState>();
    while (outer != null) {
      if (axisDirectionToAxis(outer.axisDirection) == Axis.vertical &&
          outer.position.physics.allowUserScrolling) {
        return false;
      }
      outer = outer.context.findAncestorStateOfType<ScrollableState>();
    }
    return true;
  }

  /// All of it is on the screen, and the scroll view takes no finger itself.
  bool get _short {
    final position = _own?.position;
    return position != null &&
        !position.physics.shouldAcceptUserOffset(position) &&
        _applies;
  }

  void _move(double up) {
    if (_done || (_pull == 0 && up <= 0) || !_applies) return;
    if (_ticker.isActive) {
      // Caught on its way back.
      _ticker.stop();
      _finger = math.max(0, PullUpFilm.fingerFor(_pull));
    }
    _finger = math.max(0, _finger + up);
    final pull = PullUpFilm.pull(_finger);
    final steps = (PullUpFilm.fill(pull) * 4).floor();
    if (pull >= PullUpFilm.full) {
      HapticFeedback.mediumImpact();
      _done = true;
      _since = 0;
      _from = PullUpFilm.full;
      _still ? _rest() : _ticker.start();
      _show(PullUpFilm.full);
      return;
    }
    if (steps > _steps) HapticFeedback.selectionClick();
    _steps = steps;
    _show(pull);
  }

  void _release() {
    if (_pull == 0 || _ticker.isActive) return;
    if (_still) return _rest();
    _from = _pull;
    _since = -1;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    var at = elapsed;
    if (_since >= 0) {
      _since = elapsed.inMicroseconds / 1e6;
      at -= PullUpFilm.hold;
    }
    if (at >= PullUpFilm.back) return _rest();
    _show(
      at <= Duration.zero
          ? _from
          : PullUpFilm.backFrom(_from, at.inMicroseconds / 1e6),
    );
  }

  void _rest() {
    _ticker.stop();
    _finger = 0;
    _steps = 0;
    _since = -1;
    _show(0);
  }

  void _show(double pull) {
    _pull = pull;
    if (_box.currentContext?.findRenderObject() case final _RenderPull box) {
      // Reduced motion: nothing moves; the vibrations stay.
      box.show(_still ? 0 : pull, _since, _gate?.covered ?? 0);
    }
  }

  void _pointerDown(PointerDownEvent event) {
    if (_down.isEmpty) {
      if (!_ticker.isActive) _done = false;
    }
    _down.add(event.pointer);
  }

  void _pointerUp(PointerEvent event) {
    _down.remove(event.pointer);
    if (_down.isNotEmpty) return;
    _release();
  }

  bool _heard(Notification notification) {
    if (notification is OverscrollIndicatorNotification &&
        notification.depth == 0 &&
        _applies) {
      // Android's own stretch keeps the top; the end is ours.
      final atEnd = notification.leading == _endIsLeading;
      if (atEnd) notification.disallowIndicator();
      return false;
    }
    if (notification is! ScrollNotification || notification.depth != 0) {
      return false;
    }
    final sign = _endIsLeading ? -1 : 1;
    switch (notification) {
      case ScrollStartNotification(dragDetails: _?) when !_ticker.isActive:
        _done = _done && _down.isNotEmpty;
      case OverscrollNotification(dragDetails: _?):
        _move(notification.overscroll * sign);
      case ScrollUpdateNotification(dragDetails: _?, :final scrollDelta?)
          when _pull > 0 && !_ticker.isActive && scrollDelta * sign < 0:
        // The finger goes down again: first the pull, then the list. Before
        // its layout, so that this is never seen.
        _own?.position.correctBy(-scrollDelta);
        _move(scrollDelta * sign);
      case ScrollEndNotification():
        _release();
    }
    return false;
  }

  /// A chat is upside down: its end on the screen is where it starts.
  bool get _endIsLeading => _own?.axisDirection == AxisDirection.up;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: _heard,
    child: Listener(
      onPointerDown: _pointerDown,
      onPointerUp: _pointerUp,
      onPointerCancel: _pointerUp,
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          _UpDrag: GestureRecognizerFactoryWithHandlers<_UpDrag>(
            () => _UpDrag(() => _short, debugOwner: this),
            (drag) => drag
              ..supportedDevices = ScrollConfiguration.of(context).dragDevices
              ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
              ..onUpdate = ((details) => _move(-details.delta.dy))
              ..onEnd = ((_) => _release())
              ..onCancel = _release,
          ),
        },
        child: _Pull(key: _box, child: widget.child),
      ),
    ),
  );
}

/// Wins only when the finger goes up, so that a sheet with little in it is
/// still pulled down to close.
class _UpDrag extends VerticalDragGestureRecognizer {
  _UpDrag(this._wanted, {super.debugOwner});

  final bool Function() _wanted;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      super.isPointerAllowed(event) && _wanted();

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind kind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved < -computeHitSlop(kind, gestureSettings);
}

class _Pull extends SingleChildRenderObjectWidget {
  const _Pull({super.key, super.child});

  @override
  _RenderPull createRenderObject(BuildContext context) => _RenderPull();
}

/// The content [_up] higher, and the ring in the room under it. Below 0 (the
/// swing at the end of the way back) it is stretched down from its top edge,
/// which never moves.
class _RenderPull extends RenderProxyBox {
  double _up = 0, _since = -1, _covered = 0;

  void show(double up, double since, double covered) {
    if (up == _up && since == _since) return;
    _covered = covered;
    _up = up;
    _since = since;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_shift);

  Matrix4 get _shift => _up < 0 && size.height > 0
      ? Matrix4.diagonal3Values(1, 1 - _up / size.height, 1)
      : Matrix4.translationValues(0, -_up, 0);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _shift,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<TransformLayer> _turned = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _turned.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_up == 0) {
      _clip.layer = null;
      _turned.layer = null;
      return super.paint(context, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) {
        _turned.layer = context.pushTransform(
          needsCompositing,
          offset,
          _shift,
          super.paint,
          oldLayer: _turned.layer,
        );
        final room = Size(size.width, size.height - _covered);
        paintPullUpRing(context.canvas, offset & room, _up, _since);
      },
      oldLayer: _clip.layer,
    );
  }
}

/// The ring and the spring of the film, at the bottom of [room].
void paintPullUpRing(Canvas canvas, Rect room, double pull, double since) {
  const blue = Color(0xFF2E90FA);
  final film = pull / PullUpFilm.scale;
  final k = PullUpFilm.fill(pull);
  final seen = ((film - 18) / 26).clamp(0.0, 1.0);
  if (seen == 0) return;
  final pop = since >= 0 && since < .32 ? math.sin(since / .32 * math.pi) : 0.0;
  Paint line(Color color, double width) => Paint()
    ..color = color
    ..strokeWidth = width
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  canvas.save();
  if (seen < 1) {
    canvas.saveLayer(room, Paint()..color = Color.fromRGBO(0, 0, 0, seen));
  }
  canvas.translate(
    room.center.dx,
    room.bottom - (math.min(film, 175) * .62 - 1) * PullUpFilm.scale,
  );
  canvas.scale(PullUpFilm.scale * .56 * (.72 + .28 * k + .13 * pop));
  canvas.drawCircle(Offset.zero, 34, Paint()..color = Colors.white);
  canvas.drawCircle(Offset.zero, 34, line(const Color(0xFFE6E9F0), 5));
  if (k > 0) {
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 34),
      -math.pi / 2,
      2 * math.pi * k,
      false,
      line(blue, 5),
    );
  }
  // Two small arcs on each side, once, at the maximum.
  if (since >= 0 && since < .45) {
    final paint = line(blue.withValues(alpha: 1 - since / .45), 4);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(side * 53, -14)
          ..relativeQuadraticBezierTo(side * 9, 14, 0, 28)
          ..moveTo(side * 67, -21)
          ..relativeQuadraticBezierTo(side * 14, 21, 0, 42),
        paint,
      );
    }
  }
  canvas.rotate(pop * math.sin(since * 60) * 5 * math.pi / 180);

  // The spring: three turns, the back of each darker.
  final swing = since >= 0
      ? 4 * math.exp(-5 * since) * math.sin(since * 42)
      : 0.0;
  const turns = 3, turn = 2 * math.pi;
  final height = 8 + 25 * k + swing, rise = 2 + 1.9 * k;
  Path coil(double from, double to) {
    final path = Path();
    for (var n = 0; n < turns; n++) {
      for (var i = 0; i <= 20; i++) {
        final t = (n + from + (to - from) * i / 20) * turn;
        final x = 14.5 * math.cos(t);
        final y =
            -height / 2 +
            height * (t - math.pi) / (turns * turn) +
            rise * math.sin(t);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
    }
    return path;
  }

  canvas.drawPath(coil(.5, 1), line(const Color(0xFF1B62B5), 3.4));
  canvas.drawPath(coil(1, 1.5), line(blue, 4));
  canvas.drawPath(
    coil(1.17, 1.36).shift(const Offset(0, -.6)),
    line(const Color(0xFFCFE7FF), 1.2),
  );
  if (seen < 1) canvas.restore();
  canvas.restore();
}
