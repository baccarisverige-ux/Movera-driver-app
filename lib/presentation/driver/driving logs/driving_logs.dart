import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/session/driving_time_clock.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// Driving logs in the new design (approved picture wlog3, 24 Dec 2026).
///
/// Live: the server's count (`Driver.drivingTime`, contract v0.18.13) as
/// [DrivingTimeClock.instance] holds it: time left, driven, the limit and
/// the offline rest that starts the count again. The sentence
/// liveDrivingLogsSoon is not shown any more (SPEC-BUILD P5). Without a
/// limit ([DrivingTimeClock.noLimit]) only the driven time is shown.
/// Demo build: the same example week as before, marked as an example.
class DrivingLogs extends StatefulWidget {
  const DrivingLogs({super.key, this.clock, this.live});

  /// For tests; the app's own clock by default.
  final DrivingTimeClock? clock;

  /// For tests; [LiveDriverServices.active] by default.
  final bool? live;

  @override
  State<DrivingLogs> createState() => _DrivingLogsState();
}

class _DrivingLogsState extends State<DrivingLogs> {
  Timer? _tick;

  DrivingTimeClock get _clock => widget.clock ?? DrivingTimeClock.instance;

  @override
  void initState() {
    super.initState();
    _clock.addListener(_changed);
    // While the count runs (on the way to a pickup, on a trip) the minutes
    // move on by themselves.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _clock.running) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _clock.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!(widget.live ?? LiveDriverServices.active)) {
      return const _DemoDrivingLogs();
    }
    final clock = _clock;
    final restUntil = clock.restUntil;
    final limited = !clock.noLimit;
    return MoveraPage(
      title: tr.drivingLogs,
      body: ListView(
        padding: EdgeInsets.only(
          top: 26,
          bottom: 28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (limited)
            _LeftCard(
              left: DrivingTimeClock.hoursMinutes(clock.left),
              used: clock.usedFraction,
            ),
          const SizedBox(height: 10.4),
          Center(
            child: ExcludeSemantics(
              child: SvgPicture.asset(
                'assets/icons/driving_logs_car.svg',
                width: 40.7,
                height: 36.5,
              ),
            ),
          ),
          const SizedBox(height: 7.2),
          MoveraInset(
            child: KeepWordsText(
              restUntil == null
                  ? tr.logsCanDriveNow
                  : tr.restUntilTime(clockLabel(restUntil)),
              textKey: const ValueKey('driving-logs-state'),
              textAlign: TextAlign.center,
              style: MoveraPageText.style(
                15,
                line: 18.9,
                color: MoveraPageColors.notice,
              ),
            ),
          ),
          const SizedBox(height: 11),
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              _LogRow(
                icon: MoveraIcon.stopwatch,
                title: tr.logsDriven,
                subtitle: tr.logsDrivenWhat,
                value: DrivingTimeClock.hoursMinutes(clock.worked),
                valueKey: const ValueKey('driving-logs-driven'),
              ),
              if (limited)
                _LogRow(
                  icon: MoveraIcon.wheel,
                  title: tr.logsLimit,
                  subtitle: tr.logsLimitWhen,
                  value: _hours(clock.workLimit),
                  valueKey: const ValueKey('driving-logs-limit'),
                ),
              if (limited)
                _LogRow(
                  icon: MoveraIcon.moonSleep,
                  title: tr.logsRest,
                  subtitle: tr.logsRestWhat,
                  value: _hours(clock.restLength),
                  valueKey: const ValueKey('driving-logs-rest'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// "12 h", or "4 h 30 min" when it is not whole hours.
  static String _hours(Duration d) => d.inMinutes.remainder(60) == 0
      ? '${d.inHours} h'
      : DrivingTimeClock.hoursMinutes(d);
}

/// The white card with the time left, its bar and the little point under it
/// towards the car.
class _LeftCard extends StatelessWidget {
  const _LeftCard({required this.left, required this.used});

  final String left;
  final double used;

  @override
  Widget build(BuildContext context) {
    final room = MediaQuery.sizeOf(context).width - 31.3;
    return Center(
      child: CustomPaint(
        painter: const _CardPainter(),
        child: Container(
          width: isLargeText(context) ? room : room.clamp(0.0, 247.6),
          padding: const EdgeInsets.fromLTRB(17.6, 13.7, 17.6, 15),
          child: Semantics(
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KeepWordsText(
                  left,
                  textKey: const ValueKey('driving-logs-left'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    28,
                    weight: FontWeight.w600,
                    line: 33.2,
                    spacing: -.85,
                  ),
                ),
                KeepWordsText(
                  tr.logsLeftToDrive,
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(14, line: 18.9),
                ),
                const SizedBox(height: 11),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    minHeight: 5.9,
                    // The part already driven (wlog3: 5 h 20 of 12 h).
                    value: used,
                    color: MoveraPageColors.blue,
                    backgroundColor: const Color(0xFFE6E8EE),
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

class _CardPainter extends CustomPainter {
  const _CardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9.1)),
      paint,
    );
    final mid = size.width / 2;
    canvas.drawPath(
      Path()
        ..moveTo(mid - 11.1, size.height)
        ..lineTo(mid + 11.1, size.height)
        ..lineTo(mid, size.height + 6.8)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CardPainter oldDelegate) => false;
}

/// A row of the band: icon, title, grey line, and the number on the right
/// in black (wlog3). From text 1.6 the number stands under the words.
class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.valueKey,
  });

  final MoveraIcon icon;
  final String title;
  final String subtitle;
  final String value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final number = KeepWordsText(
      value,
      textKey: valueKey,
      style: MoveraPageText.style(15.3, weight: FontWeight.w600, line: 20),
    );
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62.6),
        child: isLargeText(context)
            ? MoveraRow(
                icon: icon,
                title: title,
                subtitleWidget: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KeepWordsText(subtitle, style: MoveraPageText.second),
                    const SizedBox(height: 2),
                    number,
                  ],
                ),
              )
            : MoveraRow(
                icon: icon,
                title: title,
                subtitle: subtitle,
                trailing: number,
              ),
      ),
    );
  }
}

/// The demo build: the example week of before, in the new design, marked
/// as an example (audit 2026-11-01: no example hours on a live build).
class _DemoDrivingLogs extends StatelessWidget {
  const _DemoDrivingLogs();

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.logsPreview,
      children: [
        MoveraSection(tr.demoDataBadge),
        MoveraBand(
          children: [
            MoveraValueRow(label: tr.logsSampleNotLive, value: '6 h 26 min'),
          ],
        ),
        MoveraSection(tr.logsSampleWeek),
        MoveraBand(
          children: [
            MoveraValueRow(
              label: tr.monday,
              second: tr.logsOnlineFromTo('07:12', '12:22'),
              value: '5 h 10 min',
            ),
            MoveraValueRow(
              label: tr.tuesday,
              second: tr.logsOnlineFromTo('06:48', '13:28'),
              value: '6 h 40 min',
            ),
            MoveraValueRow(
              label: tr.wednesday,
              second: tr.logsOnlineFromTo('15:10', '19:15'),
              value: '4 h 05 min',
            ),
            MoveraValueRow(
              label: tr.thursday,
              second: tr.logsSampleOnlineState,
              value: '6 h 26 min',
            ),
          ],
        ),
        MoveraNotice(tr.logsDemoCompliance),
      ],
    );
  }
}
