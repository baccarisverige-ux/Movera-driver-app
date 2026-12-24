import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/button_label.dart';

class PinVerification extends StatefulWidget {
  const PinVerification({super.key});

  @override
  State<PinVerification> createState() => _PinVerificationState();
}

class _PinVerificationState extends State<PinVerification> {
  static List<(String, String)> get _options => [
    (tr.pinVerifyAll, tr.pinAskEveryPickup),
    (tr.pinVerifySession, tr.pinAskUntilOffline),
    (tr.pinDontVerify, tr.pinSkipOnDevice),
  ];

  int _selected = 2;

  /// PIN verification in the new design (approved picture wpl1, the live
  /// build): the same sentence, the same demo choices and Close button.
  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.pinVerification,
      onBack: () => maybePopOwned(context),
      children: LiveDriverServices.active
          // Audit 2026-11-01: on live the pickup PIN is the zone's
          // admin setting (contract pickupPin.required), not a phone
          // preference; no preview options.
          ? [
              MoveraBand(
                key: const ValueKey<String>('live-soon-notice'),
                children: [
                  MoveraSentenceRow(
                    icon: MoveraIcon.password,
                    text: tr.livePinSoon,
                  ),
                ],
              ),
            ]
          : [
              MoveraNotice(tr.pinPreviewNotSaved),
              MoveraBand(
                children: [
                  for (var i = 0; i < _options.length; i++)
                    MoveraCheckRow(
                      title: _options[i].$1,
                      subtitle: _options[i].$2,
                      selected: _selected == i,
                      onTap: () => setState(() => _selected = i),
                    ),
                ],
              ),
              MoveraButtons([
                MoveraButton(
                  label: tr.closePreview,
                  onTap: () {
                    final messenger = ScaffoldMessenger.of(context);
                    if (!popOwned(context)) return;
                    messenger.showSnackBar(
                      SnackBar(content: ButtonLabel(tr.pinNotConnected)),
                    );
                  },
                ),
              ]),
            ],
    );
  }
}
