import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Around a ride's top (the black part, the grey space under it and "your
/// position is old"): where it ends now, so that a page over the ride (the
/// waybill, decision 319) begins right under it and follows it.
class RideTopEnd extends StatelessWidget {
  const RideTopEnd({super.key, required this.child});

  final Widget child;

  static final _ends = Expando<ValueNotifier<double>>();

  /// The end of the top of the ride on the page of [context]; null on any
  /// other page.
  static ValueListenable<double>? of(BuildContext context) {
    final route = ModalRoute.of(context);
    return route == null ? null : _ends[route];
  }

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null) return child;
    return _Measured(_ends[route] ??= ValueNotifier<double>(0), child: child);
  }
}

class _Measured extends SingleChildRenderObjectWidget {
  const _Measured(this.end, {required super.child});

  final ValueNotifier<double> end;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasured(end);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured render) =>
      render.end = end;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.end);

  ValueNotifier<double> end;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (end.value == height) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) end.value = size.height;
    });
  }
}
