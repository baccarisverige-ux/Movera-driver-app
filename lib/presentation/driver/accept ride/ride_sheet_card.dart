import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:flutter/scheduler.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_head.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';

/// The white card of the ride sheet. What comes over the buttons ([level]
/// above theirs) comes from the end and pushes them out; when it goes, they
/// push it back out the same way.
class RidePushCard extends StatefulWidget {
  const RidePushCard({
    super.key,
    required this.id,
    required this.level,
    required this.corner,
    required this.child,
  });

  /// Another [id]: another content.
  final String id;
  final int level;
  final double corner;
  final Widget child;

  static const time = Duration(milliseconds: 420);

  @override
  State<RidePushCard> createState() => _RidePushCardState();
}

class _RidePushCardState extends State<RidePushCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _push =
      AnimationController(vsync: this, duration: RidePushCard.time, value: 1)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && _old != null) {
            setState(() => _old = null);
          }
        });

  /// What goes out, and to which side.
  (String, Widget)? _old;
  bool _forward = true;

  @override
  void didUpdateWidget(RidePushCard old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _forward = widget.level >= old.level;
    if (MediaQuery.disableAnimationsOf(context)) {
      _old = null;
      _push.value = 1;
      return;
    }
    _old = (old.id, old.child);
    _push.forward(from: 0);
  }

  @override
  void dispose() {
    _push.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final side =
        (_forward ? 1.0 : -1.0) *
        (Directionality.of(context) == TextDirection.rtl ? -1 : 1);
    Widget moving(double Function(double t) at, Widget child) =>
        AnimatedBuilder(
          animation: _push,
          child: child,
          builder: (_, child) => FractionalTranslation(
            translation: Offset(
              at(Curves.easeInOutCubic.transform(_push.value)),
              0,
            ),
            child: child,
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(widget.corner),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.corner),
        child: Stack(
          children: [
            if (_old case (final id, final child))
              KeyedSubtree(
                key: ValueKey<String>('ride-card-$id'),
                child: moving(
                  (t) => -side * t,
                  IgnorePointer(child: ExcludeSemantics(child: child)),
                ),
              ),
            KeyedSubtree(
              key: ValueKey<String>('ride-card-${widget.id}'),
              child: moving((t) => side * (1 - t), widget.child),
            ),
          ],
        ),
      ),
    );
  }
}

/// Call, message and safety, a thin line, and the radar.
class RideContactButtons extends StatelessWidget {
  const RideContactButtons({
    super.key,
    required this.call,
    required this.message,
    required this.safety,
    required this.radar,
  });

  final Widget call, message, safety, radar;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 90,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          // Its place stays when calls are off, so the others do not move.
          SizedBox(width: 52, child: call),
          const Spacer(flex: 35),
          message,
          const Spacer(flex: 35),
          safety,
          const Spacer(flex: 25),
          SizedBox(
            width: 1,
            height: 52,
            child: ColoredBox(color: MoveraTokens.of(context).rideDivider),
          ),
          const Spacer(flex: 26),
          radar,
        ],
      ),
    ),
  );
}

/// The radar's picture: its beam keeps turning while the radar is on. It
/// slows down to a stop, pale, when the radar goes off. No turning with
/// reduced motion; it rests while the sheet is down ([TickerMode]).
class RideRadarBeam extends StatefulWidget {
  const RideRadarBeam({super.key, required this.on, this.height = 28});

  final bool on;
  final double height;

  /// 150 degrees a second.
  static const speed = 150 * math.pi / 180;

  @override
  State<RideRadarBeam> createState() => _RideRadarBeamState();
}

class _RideRadarBeamState extends State<RideRadarBeam>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> _angle = ValueNotifier<double>(0);
  Duration _last = Duration.zero;

  /// 0 at rest, 1 at full speed; it takes 0.6 s from one to the other.
  late double _run = widget.on ? 1 : 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(RideRadarBeam old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _follow();
  }

  void _follow() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      _run = widget.on ? 1 : 0;
      return;
    }
    if ((widget.on || _run > 0) && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final step = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _run = (_run + (widget.on ? step : -step) / .6).clamp(0.0, 1.0);
    _angle.value =
        (_angle.value + RideRadarBeam.speed * step * _run * _run) %
        (2 * math.pi);
    if (_run == 0 && !widget.on) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _angle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedOpacity(
      opacity: widget.on ? 1 : .55,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: ValueListenableBuilder<double>(
        valueListenable: _angle,
        builder: (_, angle, picture) => Transform.rotate(
          key: const ValueKey<String>('ride-radar-beam'),
          angle: angle,
          child: picture,
        ),
        child: RideSheet.picture(RideSheet.radar, widget.height),
      ),
    ),
  );
}

/// The radar of the ride: a touch turns it off, or on again.
class RideRadarButton extends StatelessWidget {
  const RideRadarButton({super.key, required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr.rideRadarButton,
    button: true,
    toggled: on,
    excludeSemantics: true,
    onTap: onTap,
    child: Stack(
      children: [
        RideRoundButton(
          key: const ValueKey<String>('ride-radar'),
          tooltip: tr.rideRadarButton,
          size: 52,
          onTap: onTap,
          child: RideRadarBeam(on: on),
        ),
        PositionedDirectional(
          end: 3.5,
          top: 3.5,
          child: RideRadarDot(on: on, size: 8),
        ),
      ],
    ),
  );
}

class RideRadarDot extends StatelessWidget {
  const RideRadarDot({super.key, required this.on, required this.size});

  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      key: ValueKey<String>('ride-radar-dot-${on ? 'on' : 'off'}'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: on ? RideSheet.dotOn : RideSheet.dotOff,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// "Radar is off / No offers during this trip" with Undo.
class RideRadarNotice extends StatelessWidget {
  const RideRadarNotice({super.key, required this.on, required this.onUndo});

  final bool on;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey<String>('ride-radar-notice-${on ? 'on' : 'off'}'),
    constraints: const BoxConstraints(minHeight: 90),
    padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 50,
          child: Stack(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: MoveraTokens.of(context).greyButton,
                  shape: BoxShape.circle,
                ),
                child: Center(child: RideRadarBeam(on: on, height: 27)),
              ),
              PositionedDirectional(
                start: 39,
                top: 0,
                child: RideRadarDot(on: on, size: 9),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Semantics(
              liveRegion: true,
              container: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    on ? tr.rideRadarOn : tr.rideRadarOff,
                    style: TextStyle(
                      color: MoveraTokens.of(context).rideInk,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      height: 22 / 16.5,
                      letterSpacing: 0,
                    ),
                  ),
                  Text(
                    on ? tr.rideRadarOnNote : tr.rideRadarOffNote,
                    style: TextStyle(
                      color: MoveraTokens.of(context).rideQuiet,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 19 / 13.5,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: RidePill(
            key: const ValueKey<String>('ride-radar-undo'),
            text: tr.goingOfflineUndo,
            onTap: onUndo,
          ),
        ),
      ],
    ),
  );
}

/// A pill of the white card: pale blue, or blue ([strong]).
class RidePill extends StatelessWidget {
  const RidePill({
    super.key,
    required this.text,
    required this.onTap,
    this.strong = false,
  });

  final String text;
  final VoidCallback? onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: strong ? RideSheet.blue : MoveraTokens.of(context).ridePale,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                text,
                maxLines: 1,
                style: TextStyle(
                  color: strong
                      ? Colors.white
                      : MoveraTokens.of(context).rideBlueText,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
