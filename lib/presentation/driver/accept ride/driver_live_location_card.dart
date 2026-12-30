import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/driver_location_share.dart';
import 'package:movera/core/live/live_location_share.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_controls.dart';

/// Contract v0.18.144 (approved mockup screen 8): on the way to the pickup
/// the driver's "Share my location" switch (owner 2026-12-24: on by default,
/// [DriverLocationShare] does the sharing) and "Sara is sharing her location
/// (12 m from pickup)" while the rider shares.
class DriverLiveLocationCard extends StatefulWidget {
  const DriverLiveLocationCard({
    super.key,
    required this.share,
    required this.tripId,
    required this.riderName,
    required this.pickup,
  });

  final DriverLocationShare share;
  final String tripId;
  final String riderName;
  final GeoPoint pickup;

  @override
  State<DriverLiveLocationCard> createState() => _DriverLiveLocationCardState();
}

class _DriverLiveLocationCardState extends State<DriverLiveLocationCard> {
  Timer? _fresh;

  @override
  void initState() {
    super.initState();
    LiveLocationHub.riderLabel = widget.riderName.split(' ').first;
    // Re-draw so a point that went stale disappears.
    _fresh = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _fresh?.cancel();
    if (LiveLocationHub.riderDot.value?.tripId == widget.tripId) {
      LiveLocationHub.clear();
    }
    super.dispose();
  }

  static TextStyle _title(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).rideText,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 22 / 16,
    letterSpacing: 0,
  );
  static TextStyle _small(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).rideQuiet,
    fontSize: 13,
    height: 18 / 13,
    letterSpacing: 0,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.share, LiveLocationHub.riderDot]),
    builder: (_, __) => _card(),
  );

  Widget _card() {
    final share = widget.share;
    // The rider's line does not wait for the driver's own switch.
    final mine = share.tripId == widget.tripId && share.allowed == true;
    final first = widget.riderName.split(' ').first;
    if (!mine && LiveLocationHub.freshFor(widget.tripId) == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      key: const ValueKey<String>('driver-live-location-card'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (LiveLocationHub.freshFor(widget.tripId) case final dot?)
            _riderLine(first, dot),
          if (mine)
            DecoratedBox(
              decoration: BoxDecoration(
                color: MoveraTokens.of(context).surfaceRaised,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          KeepWordsText(
                            tr.liveShareSwitch,
                            style: _title(context),
                          ),
                          const SizedBox(height: 2),
                          KeepWordsText(
                            tr.liveDriverShareBody(first),
                            style: _small(context),
                          ),
                          KeepWordsText(
                            tr.liveDriverPrivacyNote,
                            style: _small(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    MoveraSwitch(
                      key: const ValueKey<String>(
                        'driver-share-location-switch',
                      ),
                      label: tr.liveShareSwitch,
                      value: share.on,
                      onChanged: share.set,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _riderLine(String first, RiderLiveDot dot) {
    final meters = dot.point.distanceMetersTo(widget.pickup).round();
    return Container(
      key: const ValueKey<String>('rider-sharing-banner'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).riderShareTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 10, color: Color(0xFF1E9E53)),
          const SizedBox(width: 8),
          Expanded(child: Text(tr.liveRiderSharing(first, '$meters'))),
        ],
      ),
    );
  }
}
