/// "Report a dirty car" on Trip details (contract.json#cleaningClaims): a
/// row like "Get help with the trip", shown only when the server says the
/// zone has it (DriverCleaningClaimView.canAsk) or a claim is already there.
/// Nothing shows on a ride that is not completed, without a live server, or
/// when the read fails: the zone's switch is OFF by default.
library;

import 'package:flutter/material.dart';
import 'package:movera/core/cleaning_fee/api_cleaning_claim_service.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/driver/cleaning%20fee/cleaning_fee_page.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The live service, or null without a live server (demo, tests).
CleaningClaimService? liveCleaningClaims() {
  final api = LiveDriverServices.instance?.api;
  return api == null ? null : ApiCleaningClaimService(api);
}

class CleaningFeeLink extends StatefulWidget {
  const CleaningFeeLink({
    super.key,
    required this.tripId,
    required this.completed,
    required this.rideEndedAt,
    this.riderFirstName,
    this.service,
    this.now,
  });

  final String tripId;

  /// Only a completed trip can have a claim (409 trip_not_finished).
  final bool completed;
  final DateTime? rideEndedAt;
  final String? riderFirstName;

  /// Tests pass their own; null = [liveCleaningClaims].
  final CleaningClaimService? service;
  final DateTime Function()? now;

  @override
  State<CleaningFeeLink> createState() => _CleaningFeeLinkState();
}

class _CleaningFeeLinkState extends State<CleaningFeeLink> {
  late final CleaningClaimService? _service =
      widget.service ?? liveCleaningClaims();
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final service = _service;
    if (service == null || !widget.completed || widget.rideEndedAt == null) {
      return;
    }
    try {
      final start = await service.start(widget.tripId);
      if (mounted && start.shown) setState(() => _shown = true);
    } catch (_) {
      // An older server, no network or a refusal: no link.
    }
  }

  Future<void> _open() async {
    final service = _service;
    final ended = widget.rideEndedAt;
    if (service == null || ended == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CleaningFeePage(
          tripId: widget.tripId,
          rideEndedAt: ended,
          riderFirstName: widget.riderFirstName,
          service: service,
          now: widget.now ?? DateTime.now,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    return InkWell(
      key: const ValueKey<String>('trip-details-cleaning-fee'),
      onTap: _open,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr.cleaningFeeReport,
                style: TextStyle(
                  color: MoveraTokens.of(context).feeLink,
                  fontSize: 17,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: MoveraTokens.of(context).feeLinkChevron,
            ),
          ],
        ),
      ),
    );
  }
}
