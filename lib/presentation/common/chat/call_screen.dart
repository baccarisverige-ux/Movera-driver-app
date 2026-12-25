import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/calls/trip_call_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart'
    show RideLetters;

/// The look of the rider app's call page (owner 2026-12-25), only here.
abstract final class _Look {
  static const ink = Color(0xFF1B1C20);
  static const words = Color(0xFF5C656C);

  /// A round button on white; [ink] when it is on.
  static const button = Color(0xFFF1F2F7);
  static const offWords = Color(0xFF9AA1AD);
  static const red = Color(0xFFD93A2F);
  static const callRed = Color(0xFFE8493F);
  static const answer = Color(0xFF2E7D32);

  /// The very light blue behind the phone's own bar ([inset] high) and a
  /// little below it; the page is white from there.
  static LinearGradient top(double inset, double height) {
    final full = inset > 9 ? inset - 9 : 0.0;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: const [Color(0xFFF4F9FF), Colors.white],
      stops: [full / height, (inset + 56) / height],
    );
  }
}

/// v0.18.38 §62 (fix job 8, owner G15 2026-11-05 "In-app calls only",
/// "Just 'Call failed'"): the in-app call with the rider. Calling… →
/// In call (mute, speaker, end); an incoming call shows Answer / Decline.
/// A failure shows only "Call failed" and the screen closes; when the
/// connect time limit ran out, a hint under it (v0.18.66 §87). An incoming
/// call rings (Movera's `call_ring.wav`, looped) until it is answered,
/// declined, missed or failed.
class TripCallScreen extends StatefulWidget {
  const TripCallScreen({
    super.key,
    required this.session,
    this.name,
    this.nameOf,
  });

  final TripCallSession session;

  /// A button that can no longer be used (the call is over or failed).
  static const Color disabledColor = Color(0xFFE9ECF2);

  /// The rider's first name, when known.
  final String? name;

  /// Asked while [name] is not known: a call opened by a push can ring
  /// before the trip is read.
  final String? Function()? nameOf;

  /// Opens the screen over [context]'s navigator.
  static Future<void> open(
    BuildContext context,
    TripCallSession session, {
    String? name,
    String? Function()? nameOf,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          TripCallScreen(session: session, name: name, nameOf: nameOf),
    ),
  );

  @override
  State<TripCallScreen> createState() => _TripCallScreenState();
}

class _TripCallScreenState extends State<TripCallScreen> {
  Timer? _close;
  Timer? _tick;
  DateTime? _since;

  CallRingtone? _ring;

  TripCallSession get _s => widget.session;

  bool get _ringing => _s.state == TripCallState.ringing && !_s.over;

  @override
  void initState() {
    super.initState();
    _s.addListener(_changed);
    if (!_s.outgoingCall) _ring = CallRingtone()..update(_ringing);
    // 2026-11-11 owner phone test: a screen opened on a call that was
    // already over (missed / ended before the screen came up) never got a
    // change and stayed forever with grey buttons. Close it as well.
    if (_s.over) _scheduleClose();
  }

  void _scheduleClose() {
    if (_close != null) return;
    _tick?.cancel();
    _close = Timer(const Duration(seconds: 2), _leave);
  }

  /// Leaves the call screen (back to the trip). A call still going on is
  /// hung up in [dispose].
  void _leave() {
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
  }

  Future<void> _hangUpAndLeave() async {
    await _s.hangUp();
    _leave();
  }

  void _changed() {
    _ring?.update(_ringing);
    if (!mounted) return;
    if (_s.state == TripCallState.connected && _since == null) {
      _since = DateTime.now();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    if (_s.over) _scheduleClose();
    setState(() {});
  }

  @override
  void dispose() {
    _s.removeListener(_changed);
    _ring?.dispose();
    _close?.cancel();
    _tick?.cancel();
    // Leaving the screen (back) hangs up a call still going on; G27: a
    // rider's call still ringing is declined (admin "how it ended").
    if (!_s.over) unawaited(_ringing ? _s.decline() : _s.hangUp());
    super.dispose();
  }

  String get _line => switch (_s.state) {
    TripCallState.calling => tr.callCalling,
    TripCallState.ringing => tr.callIncomingFromRider,
    TripCallState.connecting => tr.callConnecting,
    TripCallState.connected => _clock(),
    TripCallState.ended => tr.callEnded,
    TripCallState.failed => tr.callFailed,
  };

  String _clock() {
    final since = _since;
    if (since == null) return tr.callConnected;
    final s = DateTime.now().difference(since).inSeconds;
    return '${tr.callConnected} · ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _round({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    Color color = _Look.button,
    Color mark = _Look.ink,
    bool on = false,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Material(
        color: onTap == null
            ? TripCallScreen.disabledColor
            : (on ? _Look.ink : color),
        shape: const CircleBorder(),
        child: IconButton(
          key: key,
          iconSize: 30,
          padding: const EdgeInsets.all(18),
          tooltip: label,
          icon: Icon(
            icon,
            color: onTap == null ? _Look.offWords : (on ? Colors.white : mark),
          ),
          onPressed: onTap,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        label,
        style: TextStyle(
          color: onTap == null ? _Look.offWords : _Look.words,
          fontSize: 13,
        ),
      ),
    ],
  );

  Widget _buttons() {
    final ringing = _s.state == TripCallState.ringing && !_s.over;
    final children = ringing
        ? [
            _round(
              key: const ValueKey<String>('call-decline'),
              icon: Icons.call_end,
              label: tr.callDecline,
              color: _Look.callRed,
              mark: Colors.white,
              onTap: _s.decline,
            ),
            _round(
              key: const ValueKey<String>('call-answer'),
              icon: Icons.call,
              label: tr.callAnswer,
              color: _Look.answer,
              mark: Colors.white,
              onTap: _s.answer,
            ),
          ]
        : [
            _round(
              key: const ValueKey<String>('call-mute'),
              icon: _s.muted ? Icons.mic_off : Icons.mic,
              label: tr.callMute,
              on: _s.muted,
              onTap: _s.over ? null : _s.toggleMute,
            ),
            _round(
              key: const ValueKey<String>('call-end'),
              icon: Icons.call_end,
              label: tr.callEnd,
              color: _Look.callRed,
              mark: Colors.white,
              onTap: _s.over ? null : _hangUpAndLeave,
            ),
            _round(
              key: const ValueKey<String>('call-speaker'),
              icon: Icons.volume_up,
              label: tr.callSpeaker,
              on: _s.speaker,
              onTap: _s.over ? null : _s.toggleSpeaker,
            ),
          ];
    // 2026-11-11 owner phone test (tablet, landscape): the third button was
    // cut off at the right edge. The buttons sit close together in the
    // middle and wrap to a new line when the screen is too narrow.
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 40,
      runSpacing: 16,
      children: children,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name ?? widget.nameOf?.call();
    final screen = MediaQuery.sizeOf(context).height;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Dark clock and icons on the light page.
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: RideLetters(
        child: Scaffold(
          backgroundColor: Colors.white,
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: _Look.top(MediaQuery.paddingOf(context).top, screen),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final short = box.maxHeight < 520;
                  return Stack(
                    children: [
                      SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: box.maxHeight,
                            minWidth: box.maxWidth,
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              24,
                              short ? 56 : 72,
                              24,
                              short ? 16 : 40,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  children: [
                                    Container(
                                      width: short ? 64 : 88,
                                      height: short ? 64 : 88,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: _Look.ink,
                                            spreadRadius: 2.5,
                                          ),
                                        ],
                                      ),
                                      child: SvgPicture.asset(
                                        'assets/images/call_person.svg',
                                        width: short ? 48 : 66,
                                        height: short ? 48 : 66,
                                        excludeFromSemantics: true,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    if (name != null)
                                      Text(
                                        name,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: _Look.ink,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _line,
                                      key: const ValueKey<String>('call-state'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _s.state == TripCallState.failed
                                            ? _Look.red
                                            : _Look.words,
                                        fontSize: 17,
                                      ),
                                    ),
                                    // v0.18.66 §87 (owner 2026-11-11 "Add hint"):
                                    // only when the connect time limit ran out.
                                    if (_s.state == TripCallState.failed &&
                                        _s.connectTimedOut) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        tr.callConnectFailedHint,
                                        key: const ValueKey<String>(
                                          'call-failed-hint',
                                        ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: _Look.words,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                SizedBox(height: short ? 24 : 48),
                                _buttons(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Always a way out: back to the trip. A call still going
                      // on is hung up when the screen goes (see dispose).
                      Positioned(
                        top: 8,
                        left: 8,
                        child: IconButton(
                          key: const ValueKey<String>('call-close'),
                          tooltip: tr.close,
                          icon: const Icon(Icons.close, color: _Look.ink),
                          onPressed: _leave,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
