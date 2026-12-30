import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';

TextStyle _placeStyle(BuildContext context) => HomeIslandLook.wordsOf(context);
TextStyle _etaStyle(BuildContext context) => HomeIslandLook.quietOf(context);

/// Destination mode on the island: map pin, "Centralplan 15 · 35 min".
class DigitalDestinationFace extends StatelessWidget {
  const DigitalDestinationFace({
    super.key,
    required this.place,
    required this.eta,
  });

  final String place;

  /// "35 min", or null while unknown.
  final String? eta;

  static const double _icon = HomeIslandLook.icon;
  static const double _gap = HomeIslandLook.gap;

  /// Width the face needs: icon, gap and words.
  static double widthFor(BuildContext context, String place, String? eta) {
    return _icon +
        _gap +
        HomeIslandLook.widthOf(
          context,
          TextSpan(
            children: [
              TextSpan(text: place, style: _placeStyle(context)),
              if (eta != null)
                TextSpan(text: ' · $eta', style: _etaStyle(context)),
            ],
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            AppAssets.solarMapPoint,
            width: _icon,
            height: _icon,
            colorFilter: ColorFilter.mode(
              HomeIslandLook.iconsOf(context),
              BlendMode.srcIn,
            ),
          ),
          const SizedBox(width: _gap),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: place, style: _placeStyle(context)),
                  if (eta != null)
                    TextSpan(text: ' · $eta', style: _etaStyle(context)),
                ],
              ),
              key: const ValueKey<String>('island-destination'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tapping the destination island: where to, how long, and
/// "Turn off destination".
Future<void> showDestinationDetailsSheet(
  BuildContext context, {
  required String place,
  required String address,
  required String? summary,
  required String? until,
  required VoidCallback onShowRoute,
  required VoidCallback? onTurnOff,
}) {
  const ink = Color(0xFF111315);
  const muted = Color(0xFF5D646C);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => PointerInterceptor(
      child: SafeArea(
        top: false,
        child: // Large text on a small phone: the sheet scrolls to its buttons.
        SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Column(
              key: const ValueKey<String>('destination-details'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F3F5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SvgPicture.asset(
                        AppAssets.solarMapPoint,
                        width: 22,
                        height: 22,
                        colorFilter: const ColorFilter.mode(
                          ink,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ink,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (summary != null || until != null) ...[
                  const SizedBox(height: 14),
                  KeepWordsText(
                    [
                      if (summary != null) summary,
                      if (until != null) tr.destinationModeUntilUntil(until),
                    ].join(' · '),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                HeightOrMore(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    key: const ValueKey<String>('destination-details-route'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onShowRoute();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ink,
                      side: const BorderSide(color: Color(0xFFDADEE1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: ButtonLabel(
                      tr.showRoute,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                HeightOrMore(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    key: const ValueKey<String>('destination-mode-end'),
                    // Null (a claim with dispatch): greyed, Decision 4.
                    onPressed: onTurnOff == null
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            onTurnOff();
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: ButtonLabel(
                      tr.turnOffDestination,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
