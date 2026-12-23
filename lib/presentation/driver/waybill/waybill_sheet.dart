import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/waybill/waybill.dart';

/// The trip's waybill: one plain list, label on the left, value on the
/// right. Shows the same facts as a taxi waybill plus what the driver
/// earns: the record's fare is the driver's own money, after Movera's
/// commission, and (owner N11, live test 2026-10-26) what the rider pays
/// and (G32) Movera's commission are on it too, the one place the driver
/// sees them.
Future<void> showMoveraWaybillSheet(
  BuildContext context,
  WaybillRecord record, {
  String? title,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.30),
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.94,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, controller) {
          return Container(
            key: ValueKey<String>('waybill-${record.tripId}'),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: tr.close,
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      onPressed: () => Navigator.of(sheetContext).maybePop(),
                      icon: const Icon(Icons.close_rounded, color: _ink),
                    ),
                  ),
                  Text(
                    title ?? tr.waybill,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._rows(record),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

const _ink = Color(0xFF303A3F);
const _muted = Color(0xFF5F6B72);

// How the rider pays, what the rider pays, (G32, owner 2026-11-12)
// Movera's commission, then (BQ-F1b, owner s06:1164 "all details in
// waybill") the server's own bonus and pickup pay lines when there are
// any, then what the driver gets (pickup pay, waiting fee and any bonus
// are in it). The lines are the server's, never worked out here.
List<Widget> _rows(WaybillRecord record) {
  return [
    _Row(tr.trip, record.tripId),
    _Row(tr.time, formatWaybillTime(record.issuedAt)),
    _Row(tr.passenger, record.riderNameText),
    _Row(tr.via, record.sourceText),
    _Row(tr.from, record.pickup),
    _Row(tr.to2, record.dropoff),
    const SizedBox(height: 14),
    _Row(tr.driver, record.driverNameText),
    _Row(tr.licensePlate, record.licensePlateText),
    _Row(tr.passengerCapacity, '${record.passengerCapacity}'),
    const SizedBox(height: 14),
    _Row(
      tr.payment,
      record.paidByCash
          ? tr.cash
          // v0.18.223 (cardPayments.driverApp): the card method by name.
          : isCardPaymentMethod(record.paymentMethod)
          ? paymentMethodText(record.paymentMethod)
          : tr.inApp,
      key: const ValueKey<String>('waybill-payment'),
    ),
    if (record.riderFare case final paid?) _Row(tr.riderPays, paid),
    // Owner 2026-11-21 14:40 (3): the split of the cash (the server's
    // v0.18.140 rows) only here, never on the collect sheet.
    if ((record.cashRide, record.cashEarlierFee) case (
      final ride?,
      final fee?,
    )) ...[
      _Row(
        tr.collectRideLine,
        ride.formatted,
        key: const ValueKey<String>('waybill-cash-ride'),
      ),
      _Row(
        tr.collectEarlierFeeLine,
        fee.formatted,
        key: const ValueKey<String>('waybill-cash-earlier-fee'),
      ),
    ],
    // G32 (owner 2026-11-12, "all details in waybill"): Movera's share.
    if (record.commissionText case final share?)
      _Row(
        tr.waybillMoveraCommission,
        // v0.18.226 P1c (owner 2026-12-16): the real commission as a minus,
        // 0 without a sign; an older server's number exactly as before.
        record.commissionIsReal ? waybillFeeText(share) : share,
      ),
    if (record.driverBonus case final bonus?) _Row(tr.g8LineBonus, bonus),
    if (record.pickupPay case final pay?) _Row(tr.g8LinePickupPay, pay),
    _Row(tr.yourEarnings, record.fare),
  ];
}

/// "10 Oct 2026, 14:32:05 CEST": date, time to the second, time zone. The
/// month is in the driver's language ("10 oct. 2026", "10 okt. 2026").
String formatWaybillTime(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${DriverDates.dayMonth(value)} ${value.year}, '
      '${two(value.hour)}:${two(value.minute)}:${two(value.second)} '
      '${value.timeZoneName}';
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A long label ("Tidigare avgift (till Movera)") wraps, never
            // runs off the sheet; a short one keeps its own width.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
              child: Text(
                label,
                style: const TextStyle(color: _muted, fontSize: 14),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// v0.18.226 P1c: "20,00 kr" -> "−20,00 kr"; "0,00 kr" stays without a sign.
String waybillFeeText(String fee) {
  final amount = Money.parseLabel(fee);
  return amount == null || amount.minorUnits == 0 ? fee : '\u2212$fee';
}
