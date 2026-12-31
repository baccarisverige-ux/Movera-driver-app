import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/sound/flash_alert.dart';
import 'package:movera/core/sound/low_battery_watch.dart';
import 'package:movera/core/sound/trip_announcer.dart';
import 'package:movera/widgets/movera_page.dart';

/// SOUND-VOICE (owner-approved mockups 4 and 5, 30 Dec 2026): around every
/// page of the app (main.dart's builder):
/// - the orange low battery banner on top, full width from the phone's
///   top edge (the status bar inside it); the pages start BELOW it;
/// - the soft white flash over everything while [FlashAlert.lit].
class DriverAlertFrame extends StatefulWidget {
  const DriverAlertFrame({super.key, required this.child, this.battery});

  final Widget child;

  /// The app's watch when null.
  final LowBatteryWatch? battery;

  @override
  State<DriverAlertFrame> createState() => _DriverAlertFrameState();
}

class _DriverAlertFrameState extends State<DriverAlertFrame> {
  late final LowBatteryWatch watch = widget.battery ?? LowBatteryWatch.instance;

  late final ValueNotifier<bool> _stale = StalePositionWarning.instance.stale;

  @override
  void initState() {
    super.initState();
    watch.attach();
    _stale.addListener(_staleChanged);
  }

  /// SOUND-VOICE 5.6: "GPS signal lost" when the position goes stale.
  void _staleChanged() {
    if (_stale.value) TripAnnouncer.device(DeviceIssue.gpsLost);
  }

  @override
  void dispose() {
    _stale.removeListener(_staleChanged);
    watch.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        ListenableBuilder(
          listenable: watch,
          child: child,
          builder: (context, page) {
            final percent = watch.banner;
            // One shape with or without the banner, so the pages keep
            // their state when it comes and goes.
            return Column(
              children: [
                if (percent != null)
                  LowBatteryBanner(
                    percent: percent,
                    critical: watch.critical,
                    onClose: watch.close,
                  ),
                Expanded(
                  key: const ValueKey('pages'),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: percent != null,
                    child: page!,
                  ),
                ),
              ],
            );
          },
        ),
        const FlashOverlay(),
      ],
    );
  }
}

/// The soft white blink (MoveraTokens.flashBlink, the same in both
/// modes), over the whole screen, never in the way of a tap.
class FlashOverlay extends StatelessWidget {
  const FlashOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: FlashAlert.lit,
      builder: (context, lit, _) => lit
          ? IgnorePointer(
              child: ExcludeSemantics(
                child: ColoredBox(
                  key: const ValueKey('flash-overlay'),
                  color: MoveraTokens.of(context).flashBlink,
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// The low battery banner (owner FINAL ~16:35 UTC 30 Dec, his picture
/// battery-banner-owner-ai.png; mockup 5 approved ~16:45 UTC): an orange
/// band, full width from the phone's top edge, the status bar inside it.
/// Ground [MoveraTokens.batteryBanner], words and icon
/// [MoveraTokens.batteryBannerInk] (white: owner 30 Dec chose white).
/// Icon: [MoveraIcon.batteryLow]. The X ([onClose]) closes it until the
/// next level. At the last level ([critical], 5 %) the band is RED,
/// [MoveraTokens.batteryBannerCritical] (owner addition 30 Dec, mockup
/// 5-battery-red), the same layout and white words.
class LowBatteryBanner extends StatelessWidget {
  const LowBatteryBanner({
    super.key,
    required this.percent,
    this.critical = false,
    this.onClose,
  });

  final int percent;
  final bool critical;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final ink = k.batteryBannerInk;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        key: const ValueKey('battery-strip'),
        color: critical ? k.batteryBannerCritical : k.batteryBanner,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top + 8, 4, 8),
          child: Row(
            children: [
              MoveraPageIcon.thin(MoveraIcon.batteryLow, size: 28, color: ink),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr.soundBatteryBanner(percent),
                  maxLines: 2,
                  style: MoveraPageText.row.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              // Above the app's pages, so no tooltip (it needs their
              // overlay): the X says "Close" to a screen reader.
              Semantics(
                button: true,
                label: tr.close,
                child: InkResponse(
                  key: const ValueKey('battery-strip-close'),
                  onTap: onClose,
                  radius: 24,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: MoveraStrokeIcon(
                        MoveraStroke.close,
                        size: 20,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
