import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/core/waybill/waybill_route.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top_end.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/widgets/even_text.dart';
import 'package:movera/widgets/large_text.dart';

/// The trip's waybill (owner 2026-12-23, decision 319, waybill-2.png): a
/// full white page. On a ride it begins under the black part, and under the
/// grey space while that is open; anywhere else it is the whole page.
///
/// It shows the trip, the total the rider pays ([WaybillRecord.riderFare],
/// a dash when it is not known; never the driver's own [WaybillRecord.fare])
/// and the driver with the car. No fee, no earnings, no payment line.
///
/// [title]: what a screen reader calls the page.
Future<void> showMoveraWaybillSheet(
  BuildContext context,
  WaybillRecord record, {
  String? title,
}) {
  final rideTop = RideTopEnd.of(context);
  final strip = rideTop == null && DriverPageTop.hasStrip(context)
      ? DriverPageTop.heightOf(context)
      : 0.0;
  final reduced = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 260),
    pageBuilder: (context, _, _) => RideLetters(
      child: _WaybillPage(
        record,
        title: title,
        underRide: rideTop != null,
        underTop: rideTop != null || strip > 0,
      ),
    ),
    transitionBuilder: (context, animation, _, page) {
      // The top stays free, and in sight, while the page comes from below.
      Widget under(double top, Widget child) => Padding(
        padding: EdgeInsets.only(top: top),
        child: ClipRect(child: child),
      );
      final moving = SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        ),
        child: page,
      );
      if (rideTop == null) return under(strip, moving);
      return ValueListenableBuilder<double>(
        valueListenable: rideTop,
        builder: (context, top, child) => under(top, child!),
        child: moving,
      );
    },
  );
}

const _ink = Color(0xFF0D1015);
const _label = Color(0xFF5A6069);
const _none = '\u2014';

String _orNone(String text) => text.trim().isEmpty ? _none : text;

class _WaybillPage extends StatelessWidget {
  const _WaybillPage(
    this.record, {
    this.title,
    required this.underRide,
    required this.underTop,
  });

  final WaybillRecord record;
  final String? title;

  /// Under the ride's top, whose shadow falls on it.
  final bool underRide;

  /// Under that or the page's strip; else white up to the time and battery.
  final bool underTop;

  static const _section = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    // The waybill of the trip after this one says so.
    final head = record.statusLabel == WaybillRecord.nextTripSecured
        ? tr.nextTripWaybill
        : tr.waybill;
    final page = Material(
      key: ValueKey<String>('waybill-${record.tripId}'),
      color: Colors.white,
      textStyle: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: _ink, letterSpacing: 0),
      child: SafeArea(
        top: !underTop,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _head(context, head),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _heading(tr.waybillTrip),
                        _Box(_trip()),
                        const SizedBox(height: 18),
                        _heading(tr.driver),
                        _Box([
                          _Row(tr.name, record.driverNameText),
                          _Row(tr.licensePlate, record.licensePlateText),
                          _Row(
                            tr.passengerCapacity,
                            record.passengerCapacity > 0
                                ? '${record.passengerCapacity}'
                                : _none,
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final whole = underRide
        ? Stack(
            fit: StackFit.expand,
            children: [
              page,
              const PositionedDirectional(
                start: 0,
                end: 0,
                top: 0,
                height: 9,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x38000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          )
        : underTop
        ? page
        : AnnotatedRegion<SystemUiOverlayStyle>(
            value: HomeEdgeFrame.darkStatusBar,
            child: page,
          );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title ?? head,
      child: whole,
    );
  }

  Widget _head(BuildContext context, String head) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(24, 22, 22, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                head,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 30,
                  height: 38 / 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.6,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Tooltip(
            message: tr.close,
            child: Semantics(
              button: true,
              child: Material(
                color: const Color(0xFFEBECEF),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey<String>('waybill-close'),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: const SizedBox.square(
                    dimension: 48,
                    child: CustomPaint(painter: _CrossPainter()),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  static Widget _heading(String text) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
    child: Semantics(header: true, child: Text(text, style: _section)),
  );

  List<Widget> _trip() {
    final to = waybillRoutePlaces(record.dropoff);
    return [
      _Row(tr.trip, record.tripId, size: 14.5),
      _Row(tr.time, formatWaybillTime(record.issuedAt)),
      _Row(tr.passenger, record.riderNameText),
      _Row(tr.via, record.sourceText),
      const SizedBox(height: 8),
      _Place(pin: 'pin_pickup', label: tr.from, address: record.pickup),
      for (final (i, address) in to.indexed)
        i == to.length - 1
            ? _Place(
                pin: 'pin_dropoff',
                label: tr.to2,
                address: address,
                last: true,
              )
            : _Place(
                pin: 'pin_stop',
                label: tr.stopNumber(i + 1),
                address: address,
              ),
      const SizedBox(height: 7),
      const Divider(height: 1, thickness: 1, color: Color(0xFFD9DCE3)),
      const SizedBox(height: 8),
      _Fare(record.riderFare),
    ];
  }
}

class _Box extends StatelessWidget {
  const _Box(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFEFF0F5),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// Label on one side, value on the other; with large text the value stands
/// under its label. Both wrap, nothing is cut.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.size = 16});

  final String label, value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final name = KeepWordsText(
      label,
      from: 0,
      style: const TextStyle(
        color: _label,
        fontSize: 15.5,
        height: 20 / 15.5,
        fontWeight: FontWeight.w500,
      ),
    );
    final text = Text(
      _orNone(value),
      textAlign: large ? TextAlign.start : TextAlign.end,
      style: TextStyle(
        fontSize: size,
        height: 20 / size,
        fontWeight: FontWeight.w600,
      ),
    );
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 30),
        padding: const EdgeInsets.symmetric(vertical: 3),
        alignment: AlignmentDirectional.centerStart,
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [name, text],
              )
            : LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .6),
                      child: name,
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: text),
                  ],
                ),
              ),
      ),
    );
  }
}

/// One place of the trip: its pin, the dots down to the next one, its
/// address.
class _Place extends StatelessWidget {
  const _Place({
    required this.pin,
    required this.label,
    required this.address,
    this.last = false,
  });

  final String pin, label, address;
  final bool last;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          start: 0,
          top: 10,
          child: Image.asset(
            'assets/icons/ride_sheet/$pin.png',
            height: 25,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        ),
        if (!last)
          const PositionedDirectional(
            start: 8,
            top: 42,
            bottom: -5,
            width: 4,
            child: CustomPaint(painter: _DotsPainter()),
          ),
        Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: last ? 38 : 65),
          padding: EdgeInsetsDirectional.only(start: 34, bottom: last ? 0 : 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF6A7079),
                  fontSize: 13,
                  height: 18 / 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              EvenText(
                _orNone(address),
                style: const TextStyle(
                  fontSize: 15.5,
                  height: 20 / 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The total the rider pays, as the server sent it.
class _Fare extends StatelessWidget {
  const _Fare(this.total);

  final String? total;

  @override
  Widget build(BuildContext context) {
    final words = KeepWordsText(
      tr.fare,
      from: 0,
      style: const TextStyle(
        fontSize: 19,
        height: 24 / 19,
        fontWeight: FontWeight.w600,
      ),
    );
    final money = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        total ?? _none,
        key: const ValueKey<String>('waybill-fare'),
        style: const TextStyle(
          fontSize: 26,
          height: 36 / 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -.4,
        ),
      ),
    );
    return MergeSemantics(
      child: isLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                words,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: money,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 14),
                money,
              ],
            ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  bool shouldRepaint(_DotsPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFC3CAD2);
    final count = math.max(2, ((size.height - 4) / 8).floor() + 1);
    final step = (size.height - 4) / (count - 1);
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(Offset(size.width / 2, 2 + i * step), 1.7, paint);
    }
  }
}

class _CrossPainter extends CustomPainter {
  const _CrossPainter();

  @override
  bool shouldRepaint(_CrossPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF3C4046)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final middle = size.center(Offset.zero);
    canvas
      ..drawLine(
        middle - const Offset(6, 6),
        middle + const Offset(6, 6),
        paint,
      )
      ..drawLine(
        middle + const Offset(6, -6),
        middle + const Offset(-6, 6),
        paint,
      );
  }
}

/// "10 Oct 2026, 14:32:05": the date, and the time to the second. The month
/// is in the driver's language ("10 oct. 2026", "10 okt. 2026").
String formatWaybillTime(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${DriverDates.dayMonth(value)} ${value.year}, '
      '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
}

/// v0.18.226 P1c: "20,00 kr" -> "−20,00 kr"; "0,00 kr" stays without a sign.
String waybillFeeText(String fee) {
  final amount = Money.parseLabel(fee);
  return amount == null || amount.minorUnits == 0 ? fee : '\u2212$fee';
}
