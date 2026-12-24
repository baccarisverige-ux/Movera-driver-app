import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/widgets/map_control_button.dart';

/// The shield of a ride: the safety toolkit with Call 112.
Widget tripShieldButton(BuildContext context, {required String key}) =>
    MapControlButton(
      key: ValueKey<String>(key),
      tooltip: tr.safetyToolkit,
      size: 50,
      onTap: () => showSafetyToolKitSheet(context, duringTrip: true),
      child: SvgPicture.asset(AppAssets.mapSafety, width: 26, height: 26),
    );
