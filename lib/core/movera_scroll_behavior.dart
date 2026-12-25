import 'package:flutter/material.dart';
import 'package:movera/core/pull_up_end.dart';

/// Owner 2026-11-24 (iPhone): no screen may bounce past its edge. iOS scroll
/// views bounce by default, which pulled content away from the screen top and
/// opened an empty band under the bottom navigation. Every scroll view in the
/// app clamps at its edges on every platform.
///
/// Owner 2026-12-25: pulled further up at its end, it answers with a small
/// spring ([PullUpEnd]). The top stays as it is.
class MoveraScrollBehavior extends MaterialScrollBehavior {
  const MoveraScrollBehavior({this.stretch = true});

  /// Android's own stretch at the edges.
  final bool stretch;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final indicator = stretch
        ? super.buildOverscrollIndicator(context, child, details)
        : child;
    return axisDirectionToAxis(details.direction) == Axis.vertical
        ? PullUpEnd(child: indicator)
        : indicator;
  }
}
