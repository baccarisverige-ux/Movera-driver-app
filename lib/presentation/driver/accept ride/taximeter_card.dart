import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/money/money.dart';

/// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11, Sweden):
/// the FULL fare goes in the taximeter as a fixed price, keyed before the
/// trip; the payment is split: what the rider pays in the car + the Movera
/// part as "faktura/kredit Movera". Never the taximeter's discount button.
///
/// The card shows the server's three lines (contract texts verbatim), the
/// never-discount line, "The amount is locked when the trip starts." while
/// the split is not final, and the re-key line when a route change gave a
/// new fixed price ([rekeyTo]). Shown on the accepted / to-pickup /
/// arrived screens and at Start trip; [compact] is the same three lines
/// at the top of the collect sheet.
class TaximeterCard extends StatefulWidget {
  const TaximeterCard({
    super.key,
    required this.split,
    this.rekeyTo,
    this.compact = false,
    this.tripId,
  });

  /// The trip whose re-key the driver confirms (texts.rekeyDone); without
  /// it the re-key line has no button.
  final String? tripId;

  final TaximeterSplit split;

  /// The new fixed price to key after a route change; null for none.
  final Money? rekeyTo;

  /// The collect sheet's top block: the three lines, the never-discount
  /// line and a re-key line (the split is final there).
  final bool compact;

  @override
  State<TaximeterCard> createState() => _TaximeterCardState();
}

class _TaximeterCardState extends State<TaximeterCard> {
  /// The price the driver confirmed he keyed on this card.
  Money? _done;

  TaximeterSplit get split => widget.split;
  bool get compact => widget.compact;

  Widget _row(String key, String text, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Text(
      text,
      key: ValueKey<String>(key),
      style: TextStyle(
        color: MoveraTokens.of(context).meterInk,
        fontSize: strong ? 15.5 : 14.5,
        height: 1.3,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
      ),
    ),
  );

  Widget _note(String key, String text, {Color? color}) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      key: ValueKey<String>(key),
      style: TextStyle(
        color: color ?? MoveraTokens.of(context).meterMuted,
        fontSize: 12.5,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final rekey = widget.rekeyTo == _done ? null : widget.rekeyTo;
    final tripId = widget.tripId;
    return Container(
      key: ValueKey<String>(
        compact ? 'taximeter-card-compact' : 'taximeter-card',
      ),
      width: double.infinity,
      padding: compact
          ? const EdgeInsets.fromLTRB(18, 14, 18, 14)
          : const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: compact
            ? MoveraTokens.of(context).surfaceRaised
            : MoveraTokens.of(context).meterGround,
        borderRadius: BorderRadius.circular(compact ? 16 : 14),
        border: compact
            ? null
            : Border.all(color: MoveraTokens.of(context).meterLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rekey != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tr.taximeterRekey(rekey.formatted),
                key: const ValueKey<String>('taximeter-rekey'),
                style: TextStyle(
                  color: MoveraTokens.of(context).meterWarn,
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (rekey != null && tripId != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey<String>('taximeter-rekey-done'),
                onPressed: () {
                  TaximeterMemory.keyed(tripId, rekey);
                  setState(() => _done = rekey);
                },
                child: Text(tr.taximeterRekeyDone),
              ),
            ),
          _row(
            'taximeter-fixed',
            tr.taximeterFixed(split.fixedPrice.formatted),
            strong: true,
          ),
          _row(
            'taximeter-collect',
            tr.taximeterCollect(split.collectFromRider.formatted),
          ),
          // Fable review: a Movera part of 0 (weekly cap used up, discount
          // removed at boarding) is never shown as "Faktura/kredit Movera 0".
          if (split.noMoveraPart)
            _row('taximeter-no-movera-part', tr.taximeterNoMoveraPart)
          else
            _row(
              'taximeter-movera-part',
              tr.taximeterMoveraPart(split.moveraPart.formatted),
            ),
          // Second Fable review S1: an earlier unpaid fee is collected
          // outside the taximeter, on its own line.
          if (split.earlierFee case final fee?)
            _row(
              'taximeter-earlier-fee',
              tr.taximeterEarlierFee(fee.formatted),
            ),
          _note('taximeter-never-discount', tr.taximeterNeverDiscount),
          if (!split.isFinal && !compact)
            _note('taximeter-locked-at-start', tr.taximeterLockedAtStart),
        ],
      ),
    );
  }
}
