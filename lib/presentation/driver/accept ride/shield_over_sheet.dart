import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/widgets/map_control_button.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// The shield of a ride: the safety toolkit with Call 112.
Widget tripShieldButton(BuildContext context, {required String key}) =>
    MapControlButton(
      key: ValueKey<String>(key),
      tooltip: tr.safetyToolkit,
      size: 50,
      onTap: () => showSafetyToolKitSheet(context, duringTrip: true),
      child: SvgPicture.asset(AppAssets.mapSafety, width: 26, height: 26),
    );

/// Row L-SHIELD-OTHER-SCREENS: a sheet over the ride lies on the ride's own
/// shield, so the shield stands here too. It does not slide with [child]: it
/// is in its place from the first frame to the last, just above the highest
/// place the sheet may take ([sheetHeight], a share of the screen), never
/// under the status bar. The sheet itself does not move or change.
class ShieldOverSheet extends StatelessWidget {
  const ShieldOverSheet({
    super.key,
    required this.sheetHeight,
    required this.child,
    this.atStart = false,
  });

  final double sheetHeight;

  /// On the left, where the sheet has its close button on the right.
  final bool atStart;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sheetTop = MediaQuery.sizeOf(context).height * (1 - sheetHeight);
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          top: math.max(
            MediaQuery.viewPaddingOf(context).top,
            sheetTop - 50 - 8,
          ),
          left: atStart ? 14 : null,
          right: atStart ? null : 14,
          child: PointerInterceptor(
            child: tripShieldButton(
              context,
              key: 'active-ride-safety-over-sheet',
            ),
          ),
        ),
      ],
    );
  }
}

/// [showModalBottomSheet] with the shield over it.
class ShieldBottomSheetRoute<T> extends ModalBottomSheetRoute<T> {
  ShieldBottomSheetRoute({
    required this.sheetHeight,
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.modalBarrierColor,
    super.isDismissible,
    super.enableDrag,
  });

  final double sheetHeight;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final sheet = ShieldOverSheet(
      sheetHeight: sheetHeight,
      child: super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      ),
    );
    final page = capturedThemes;
    if (page == null) return sheet;
    return page.wrap(
      Builder(
        builder: (context) =>
            DriverPageTop.keepFree(DriverPageTop.heightOf(context), sheet),
      ),
    );
  }
}
