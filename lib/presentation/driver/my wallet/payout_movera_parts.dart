import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_earnings.dart';

/// Contract v0.18.209 `moveraCredit.payoutParts` (owner 2026-12-11): the
/// weekly payout lists each Movera part ("faktura/kredit Movera" of one
/// trip): the date and time of the trip end (the phone's local time), the
/// receipt number and the amount, signed (a reversal is its own negative
/// row). The server's rows as sent; the phone adds nothing up.
class PayoutMoveraParts extends StatelessWidget {
  const PayoutMoveraParts({super.key, required this.parts});

  final List<PayoutMoveraPart> parts;

  static const Color _text = Color(0xFF12201C);
  static const Color _muted = Color(0xFF6B7470);

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey<String>('wallet-payout-movera-parts'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        tr.payoutMoveraPartsTitle,
        style: const TextStyle(
          color: _muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4),
      for (final (index, part) in parts.indexed)
        Padding(
          key: ValueKey<String>('wallet-payout-movera-part-$index'),
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  [
                    '${DriverDates.dayMonth(part.endedAt.toLocal())} '
                        '${DriverDates.time(part.endedAt.toLocal())}',
                    ?part.receiptNumber,
                  ].join(' · '),
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                part.amount.formatted,
                style: const TextStyle(
                  color: _text,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
