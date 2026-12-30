import 'package:movera/core/session/driver_composition_guard.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/emergency_dial.dart';
import 'package:movera/core/safety/emergency_numbers.dart';
import 'package:movera/core/safety/safety_audio_option.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_check_card.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/settings/not_built_options.dart';
import 'package:movera/core/ride/zone_pin_rule.dart';

/// Contract v0.18.5 `safety.onlyDuringTrip` (owner 2026-10-30 "Only during
/// a trip (Recommended)"): [duringTrip] false (Home, Settings) shows only
/// "Call 112" (the phone's dialer, nothing sent to Movera) and Safety
/// preferences; during a trip the sheet has SOS, Share trip and Ride check.
Future<T?> showSafetyToolKitSheet<T>(
  BuildContext context, {
  bool duringTrip = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: duringTrip
        ? const Color(0xFF172027).withValues(alpha: 0.30)
        : moveraSheetBarrier,
    builder: (_) => SafetyToolKits(duringTrip: duringTrip),
  );
}

/// The red "Call 112" button of the shield; the Suspended sheet has it too.
/// In the new design (approved picture wsaf1): the full-round red button
/// with the phone icon.
class EmergencyCallButton extends StatelessWidget {
  const EmergencyCallButton({
    super.key,
    required this.number,
    required this.onTap,
  });

  final EmergencyNumber number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MoveraButton.red(
    icon: MoveraIcon.phone,
    label: EmergencyNumbers.labelFor(number, tr.safetyCall112),
    onTap: onTap,
  );
}

class SafetyToolKits extends StatefulWidget {
  const SafetyToolKits({
    super.key,
    this.duringTrip = false,
    this.launchEmergencyDial,
    this.dialNumber,
    this.sendSos,
    this.sendSosResult,
    this.web = kIsWeb,
  });

  /// A trip is live: SOS, Share trip and Ride check. Without one, only
  /// "Call 112" and Safety preferences (`safety.onlyDuringTrip`).
  final bool duringTrip;

  final Future<bool> Function()? launchEmergencyDial;

  /// v0.18.57 §79: opens the dialer with one of the country's emergency
  /// numbers (`tel:<number>` by default).
  final Future<bool> Function(String number)? dialNumber;

  /// Contract v0.7.0: the SOS to Movera ([DriverSos.fromApp] by default).
  final Future<DriverSosOutcome> Function()? sendSos;

  /// v0.18.101 §92 (BQ-V34): the SOS with the receipt's `contactsSms`
  /// ([DriverSos.fromAppWithReceipt] by default; [sendSos] when only that
  /// is given).
  final Future<DriverSosResult> Function()? sendSosResult;

  /// A browser build: its tel: launch reports success whether or not a
  /// dialer opened (url_launcher_web), so the sheet never says it did.
  final bool web;

  @override
  State<SafetyToolKits> createState() => _SafetyToolKitsState();
}

class _SafetyToolKitsState extends State<SafetyToolKits> {
  // Dark mode G7: the sheet follows the mode (light = today); the SOS red
  // is fixed (MoveraSafetyColors.sos), the same in both modes.
  static const Color _red = MoveraSafetyColors.sos;

  String? _status;

  /// The status reports something that worked (green check); otherwise it
  /// is a failure or a feature that is not there (driver-93).
  bool _statusOk = false;
  bool _emergencyInFlight = false;

  /// v0.18.57 §79: the SOS reached Movera; the other numbers show.
  bool _sosSent = false;

  // Owner 2026-11-27: the "Du är online" strip ignores taps while the
  // safety sheet or SOS screen (and its confirm dialog) is open.
  @override
  void initState() {
    super.initState();
    DriverOnlineStrip.safetyOpened();
  }

  @override
  void dispose() {
    DriverOnlineStrip.safetyClosed();
    super.dispose();
  }

  Future<bool> _launch(String number) {
    final dial = widget.dialNumber;
    if (dial != null) return dial(number);
    final legacy = widget.launchEmergencyDial;
    if (legacy != null && number == EmergencyNumbers.main.number) {
      return legacy();
    }
    return launchUrl(Uri(scheme: 'tel', path: number));
  }

  bool get _ownsRoute => mounted && ModalRoute.of(context)?.isCurrent == true;

  void _showMessage(String message, {bool ok = false}) {
    if (!_ownsRoute) return;
    setState(() {
      _status = message;
      _statusOk = ok;
    });
  }

  /// Owner safety part 1 (2026-10-27): SOS opens the 112 call on the phone
  /// AND alerts Movera with the phone's position; afterwards the sheet says
  /// only "SOS sent".
  Future<void> _confirmSos() async {
    if (!_ownsRoute || _emergencyInFlight) return;
    _emergencyInFlight = true;
    try {
      final send = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => MoveraDialogTheme(
          child: AlertDialog(
            backgroundColor: MoveraTokens.of(dialogContext).dialogBox,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: WholeWordsText(
              tr.safetySosQ,
              style: TextStyle(
                color: MoveraTokens.of(context).slateInk,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Text(
              tr.safetySosBody,
              style: TextStyle(
                color: MoveraTokens.of(context).slateMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => popOwned(dialogContext, false),
                child: Text(tr.cancel),
              ),
              FilledButton(
                key: const ValueKey('safety-sos-send'),
                onPressed: () => popOwned(dialogContext, true),
                style: FilledButton.styleFrom(
                  backgroundColor: _red,
                  foregroundColor: Colors.white,
                ),
                child: Text(tr.safetySosSend),
              ),
            ],
            // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
            scrollable: isLargeText(dialogContext),
          ),
        ),
      );
      if (send != true || !_ownsRoute) return;
      // Both at once: the dialer does not wait for the network.
      final sendSos = widget.sendSos;
      final alert =
          (widget.sendSosResult ??
          (sendSos == null
              ? DriverSos.fromAppWithReceipt
              : () async => DriverSosResult(await sendSos())))();
      final dial = await handoffEmergencyDial(
        () => _launch(EmergencyNumbers.main.number),
      );
      final result = await alert;
      final outcome = result.outcome;
      if (!_ownsRoute) return;
      if (outcome == DriverSosOutcome.sent) setState(() => _sosSent = true);
      final dialed = dial == EmergencyDialResult.opened;
      final message = switch (outcome) {
        // A browser reports a tel: launch as opened whether or not a dialer
        // opened (url_launcher_web), so it never says it did.
        DriverSosOutcome.sent =>
          !dialed
              ? tr.safetySosSentNoDialer
              : widget.web
              ? '${tr.safetySosSent}. ${tr.safetyDialerAskedBrowser}'
              : tr.safetySosSent,
        DriverSosOutcome.noTrip => tr.safetySosNoTrip,
        DriverSosOutcome.failed => tr.safetySosNotSent,
      };
      // The persistent "SOS not sent" notice is already on screen.
      if (result.toldByNotice) return;
      final smsLine = outcome == DriverSosOutcome.sent
          ? _contactsSmsLine(result.contactsSms)
          : null;
      _showMessage(
        smsLine == null ? message : '$message\n$smsLine',
        ok: outcome == DriverSosOutcome.sent && dialed && !widget.web,
      );
    } finally {
      _emergencyInFlight = false;
    }
  }

  /// v0.18.101 §92 (BQ-V34): the line about the SMS to the driver's
  /// emergency contacts (contract texts.driver); off, no contacts or no
  /// field: none.
  static String? _contactsSmsLine(SosContactsSms? sms) => switch (sms?.status) {
    SosContactsSmsStatus.queued ||
    SosContactsSmsStatus.sent => tr.safetySosContactsSmsSent,
    SosContactsSmsStatus.notConnected => tr.safetySosContactsSmsNotConnected,
    SosContactsSmsStatus.failed => tr.safetySosContactsSmsFailed,
    _ => null,
  };

  /// No trip: "Call 112" opens the phone's dialer; nothing goes to Movera
  /// (the server takes an SOS only during a live trip).
  Future<void> _call112([String? number]) async {
    if (!_ownsRoute || _emergencyInFlight) return;
    _emergencyInFlight = true;
    try {
      final dial = await handoffEmergencyDial(
        () => _launch(number ?? EmergencyNumbers.main.number),
      );
      if (dial != EmergencyDialResult.opened) {
        _showMessage(tr.couldNotOpenDialerDial112);
      }
    } finally {
      _emergencyInFlight = false;
    }
  }

  /// The extra numbers on "SOS sent".
  Widget _otherNumbers() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in EmergencyNumbers.others) ...[
        const SizedBox(height: 10),
        _call112Button(row, key: ValueKey('sos-call-${row.number}')),
      ],
    ],
  );

  Widget _call112Button(EmergencyNumber row, {Key? key}) => EmergencyCallButton(
    key: key ?? ValueKey('safety-call-${row.number}'),
    number: row,
    onTap: () => _call112(row.number),
  );

  /// The one SOS row, in the look of the Ride check card's "Call 112".
  Widget _sosButton() => Material(
    key: const ValueKey('safety-sos'),
    color: RideCheckStyle.red,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _confirmSos,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            _iconCircle(
              AppAssets.solarDangerTriangle,
              RideCheckStyle.white(.18),
              Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.safetySos,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr.safetySosHint,
                    style: TextStyle(
                      color: RideCheckStyle.white(.92),
                      fontSize: 12.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static Widget _iconCircle(String asset, Color fill, Color color) => Container(
    width: 46,
    height: 46,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
    child: RideCheckStyle.icon(asset, color: color, size: 24),
  );

  Widget _statusBanner() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(
      color: _statusOk
          ? MoveraTokens.of(context).safeOkTint
          : MoveraTokens.of(context).safeBadTint,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(
          _statusOk
              ? Icons.check_circle_outline_rounded
              : Icons.info_outline_rounded,
          color: _statusOk
              ? MoveraTokens.of(context).dialogGreen
              : MoveraTokens.of(context).safeBadIcon,
          size: 17,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _status!,
            style: TextStyle(
              color: _statusOk
                  ? MoveraTokens.of(context).safeOkText
                  : MoveraTokens.of(context).safeBadText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _onPill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).safeOkTint,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      tr.safetyOn,
      style: TextStyle(
        color: MoveraTokens.of(context).dialogGreen,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  static Widget _sheetHandle(BuildContext context) => Center(
    child: Container(
      width: 38,
      height: 4,
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).safeHandle,
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );

  Widget _header(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          tr.safetyTools,
          style: TextStyle(
            color: MoveraTokens.of(context).slateInk,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ),
      IconButton(
        onPressed: () => popOwned(context),
        icon: const Icon(Icons.close_rounded),
        color: MoveraTokens.of(context).slateMuted,
        tooltip: tr.close,
      ),
    ],
  );

  void _toggleRecording() {
    _showMessage(
      driverDemoFeatures ? tr.safetyAudioUnavailable : tr.safetyAudioComingSoon,
    );
  }

  void _shareTrip() {
    _showMessage(
      driverDemoFeatures
          ? tr.safetyTripSharingUnavailable
          : tr.safetyTripSharingComingSoon,
    );
  }

  /// Safety preferences in the new design (approved picture wsaf1): the
  /// switches, all fixed: PIN as the zone decides, Ride check on (Movera).
  Future<void> _openPreferences() {
    if (!_ownsRoute) return Future<void>.value();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: moveraSheetBarrier,
      elevation: 0,
      builder: (sheetContext) => MoveraSheet(
        title: tr.safetyPreferences,
        onClose: () => popOwned(sheetContext),
        child: MoveraBand(
          bottomLine: false,
          children: [
            // The zone decides (contract `pickupPin`), or the rider
            // (`pinPerZone`); never a choice on this phone.
            MoveraSwitchRow(
              key: const ValueKey('pin-preference'),
              icon: MoveraIcon.password,
              title: tr.pinVerification,
              subtitle: switch (ZonePinRule.current?.required) {
                true => tr.safetyPinAreaAlways,
                false => tr.safetyPinWhenRiderAsks,
                null => tr.livePinSoon,
              },
              value: ZonePinRule.current?.required ?? false,
              onChanged: null,
            ),
            // Not built yet, so not shown (owner 2026-12-25).
            if (NotBuiltOptions.tripSharing)
              MoveraSwitchRow(
                icon: MoveraIcon.squareShareLine,
                title: tr.safetyAutoTripSharing,
                subtitle: tr.safetyUnavailableWithoutSharing,
                value: false,
                onChanged: null,
              ),
            MoveraSwitchRow(
              key: const ValueKey('ride-check-preference'),
              icon: MoveraIcon.shieldCheck,
              title: tr.rideCheck,
              subtitle: tr.safetyOnSetByMovera,
              value: true,
              onChanged: null,
            ),
          ],
        ),
      ),
    );
  }

  /// The sheet without a trip in the new design (approved picture wsaf1):
  /// the same call buttons (one per emergency number) and Safety
  /// preferences.
  Widget _toolsSheet(BuildContext context) => MoveraSheet(
    title: tr.safetyTools,
    onClose: () => popOwned(context),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        MoveraButtons([
          for (final row in EmergencyNumbers.current) _call112Button(row),
        ]),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(15.64, 10, 15.64, 0),
            child: _statusBanner(),
          ),
        const SizedBox(height: 15),
        MoveraBand(
          bottomLine: false,
          children: [
            MoveraRow(
              key: const ValueKey('safety-preferences'),
              icon: MoveraIcon.tuning2,
              title: tr.safetyPreferences,
              onTap: _openPreferences,
            ),
          ],
        ),
      ],
    ),
  );

  /// One list row: icon, title, a short hint, and what sits on the right.
  Widget _row({
    Key? key,
    required String icon,
    required String title,
    String? hint,
    Widget? trailing,
    VoidCallback? onTap,
  }) => InkWell(
    key: key,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RideCheckStyle.icon(
            icon,
            color: MoveraTokens.of(context).safeRowIcon,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: MoveraTokens.of(context).slateInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (hint != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    hint,
                    style: TextStyle(
                      color: MoveraTokens.of(context).slateMuted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // A trip's sheet (SOS, Share trip, Ride check) has no approved picture
    // yet; it keeps its look.
    if (!widget.duringTrip) return _toolsSheet(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final divider = Divider(
      height: 1,
      thickness: 1,
      color: MoveraTokens.of(context).contentLine,
      indent: 52,
    );

    return SafeArea(
      top: false,
      // The white goes to the screen's edge; what is on it stays above.
      bottom: false,
      child: SingleChildScrollView(
        child: Container(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + 2 * bottomInset),
          decoration: BoxDecoration(
            color: MoveraTokens.of(context).surfaceRaised,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetHandle(context),
              const SizedBox(height: 12),
              _header(context),
              const SizedBox(height: 12),
              _sosButton(),
              if (widget.duringTrip && _sosSent) _otherNumbers(),
              if (_status != null) ...[
                const SizedBox(height: 10),
                _statusBanner(),
              ],
              const SizedBox(height: 20),
              Material(
                color: MoveraTokens.of(context).surfaceRaised,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(19),
                  side: BorderSide(color: MoveraTokens.of(context).contentLine),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    // Contract v0.18.5 `safety.onlyDuringTrip`: sharing and
                    // Ride check belong to a trip.
                    if (widget.duringTrip) ...[
                      // Owner decision 10: hidden while the option is off.
                      if (SafetyAudioOption.enabled) ...[
                        _row(
                          icon: AppAssets.solarMicrophone,
                          title: tr.recordAudio,
                          onTap: _toggleRecording,
                        ),
                        divider,
                      ],
                      // Not built yet, so not shown (owner 2026-12-25).
                      if (NotBuiltOptions.tripSharing) ...[
                        _row(
                          icon: AppAssets.solarUploadMinimalistic,
                          title: tr.safetyShareTrip,
                          hint: tr.safetyShareTripHint,
                          trailing: _chevron,
                          onTap: _shareTrip,
                        ),
                        divider,
                      ],
                      _row(
                        key: const ValueKey('ride-check-info'),
                        icon: AppAssets.solarShieldWarning,
                        title: tr.rideCheck,
                        hint: tr.safetyRideCheckExplained,
                        trailing: _onPill(),
                      ),
                      divider,
                    ],
                    _row(
                      key: const ValueKey('safety-preferences'),
                      icon: AppAssets.solarTuning2,
                      title: tr.safetyPreferences,
                      trailing: _chevron,
                      onTap: _openPreferences,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget get _chevron => RideCheckStyle.icon(
    AppAssets.solarAltArrowRight,
    color: MoveraTokens.of(context).safeChevron,
    size: 18,
  );
}
