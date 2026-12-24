import 'package:movera/presentation/driver/deferred_screens.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/safety/emergency_dial.dart';
import 'package:movera/core/safety/emergency_numbers.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/auth/driver_sign_out.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';

/// G16 Q16-3: a paused account sees a short message with Contact support
/// and Sign out. The sheet cannot be closed: no barrier tap, no back. It
/// closes itself when [session] is not suspended any more (not while he is
/// signing out: that leaves the page itself). It covers Home's shield, so
/// it has the shield's "Call 112" too: the phone's dialer, nothing to Movera.
Future<void> showDriverSuspendedSheet(
  BuildContext context, {
  DriverSessionController? session,
  Future<bool> Function(String number)? dialNumber,
}) {
  ModalRoute<void>? sheet;
  var signingOut = false;
  late final VoidCallback follow;
  follow = () {
    if (session == null || session.isSuspended || signingOut) return;
    session.removeListener(follow);
    final route = sheet;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  };
  session?.addListener(follow);
  return showMoveraModalSheet<void>(
    context: context,
    heightFactor: 0.48,
    fitContent: true,
    barrierDismissible: false,
    barrierColor: const Color(0x730D1519),
    builder: (sheetContext) {
      sheet = ModalRoute.of(sheetContext) as ModalRoute<void>?;
      return PopScope(
        canPop: false,
        child: DriverSuspendedSheet(
          dialNumber: dialNumber,
          onContactSupport: () => unawaited(
            Navigator.of(
              sheetContext,
            ).push(MaterialPageRoute<void>(builder: (_) => supportScreen())),
          ),
          onSignOut: () async {
            signingOut = true;
            await signOutDriver(sheetContext);
            signingOut = false;
            follow();
          },
        ),
      );
    },
  ).whenComplete(() => session?.removeListener(follow));
}

/// Presentation for the authoritative DriverOnlineStatus.suspended state.
///
/// It deliberately does not invent a suspension reason, duration or appeal
/// result.
class DriverSuspendedSheet extends StatelessWidget {
  const DriverSuspendedSheet({
    super.key,
    required this.onContactSupport,
    required this.onSignOut,
    this.dialNumber,
  });

  final VoidCallback onContactSupport;
  final VoidCallback onSignOut;

  /// Opens the dialer (`tel:<number>` by default).
  final Future<bool> Function(String number)? dialNumber;

  @override
  Widget build(BuildContext context) {
    return MoveraModalSheet(
      color: HomeSheetLook.body,
      radius: 30,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
          child: Column(
            key: const ValueKey<String>('driver-suspended-state'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The look of the Home sheet's messages (owner 2026-12-23).
              HomeSheetCard(
                child: Padding(
                  padding: const EdgeInsets.all(HomeSheetLook.pad),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HomeSheetIcon(
                        child: Icon(
                          Icons.pause_circle_filled_rounded,
                          color: Color(0xFF465F78),
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: HomeSheetLook.gap),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            KeepWordsText(
                              tr.accountAccessPaused,
                              style: const TextStyle(
                                color: HomeSheetLook.ink,
                                fontSize: 18,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 6),
                            KeepWordsText(
                              tr.suspendedShortBody,
                              style: const TextStyle(
                                color: HomeSheetLook.text,
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _EmergencyCall(dialNumber: dialNumber),
              const SizedBox(height: 12),
              HeightOrMore(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const ValueKey<String>('driver-suspended-support'),
                  onPressed: onContactSupport,
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    backgroundColor: HomeSheetLook.blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(27),
                    ),
                  ),
                  child: ButtonLabel(
                    tr.contactSupport,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              HeightOrMore(
                width: double.infinity,
                height: 50,
                child: TextButton(
                  key: const ValueKey<String>('driver-suspended-sign-out'),
                  onPressed: onSignOut,
                  style: TextButton.styleFrom(
                    foregroundColor: HomeSheetLook.ink,
                  ),
                  child: ButtonLabel(
                    tr.logOut,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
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

class _EmergencyCall extends StatefulWidget {
  const _EmergencyCall({this.dialNumber});

  final Future<bool> Function(String number)? dialNumber;

  @override
  State<_EmergencyCall> createState() => _EmergencyCallState();
}

class _EmergencyCallState extends State<_EmergencyCall> {
  bool _dialing = false;
  bool _failed = false;

  Future<void> _call(String number) async {
    if (_dialing) return;
    _dialing = true;
    final dial = await handoffEmergencyDial(
      () =>
          widget.dialNumber?.call(number) ??
          launchUrl(Uri(scheme: 'tel', path: number)),
    );
    _dialing = false;
    if (mounted) {
      setState(() => _failed = dial != EmergencyDialResult.opened);
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = EmergencyNumbers.main;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EmergencyCallButton(
          key: ValueKey('safety-call-${row.number}'),
          number: row,
          onTap: () => _call(row.number),
        ),
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                tr.couldNotOpenDialerDial112,
                style: const TextStyle(
                  color: Color(0xFF7A2E2A),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
