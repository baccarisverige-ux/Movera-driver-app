import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export '../core/navigation/sheet_map_rule.dart';

/// Where the map stands under a sheet: its [padding], and how far the map
/// itself goes up ([lift]).
typedef SheetMapPlace = ({EdgeInsets padding, double lift});

/// Builds the map; it hands the padding to `CustomGoogleMap.livePadding`.
typedef SheetMapBuilder =
    Widget Function(ValueListenable<EdgeInsets> livePadding);

/// Job 18 (owner 2026-12-22, the Google logo moves with the sheet "like
/// it's one part"): a map under a sheet. When [sheet] moves, [place] tells
/// where the map stands now: the new padding goes to the map in that very
/// frame, as one small message, and only when it changed. Neither the map
/// widget nor its screen is rebuilt.
class SheetMapFrame extends StatefulWidget {
  const SheetMapFrame({
    super.key,
    required this.sheet,
    required this.place,
    required this.builder,
  });

  final Listenable sheet;
  final SheetMapPlace Function() place;

  final SheetMapBuilder builder;

  @override
  State<SheetMapFrame> createState() => _SheetMapFrameState();
}

class _SheetMapFrameState extends State<SheetMapFrame> {
  late final ValueNotifier<EdgeInsets> _padding = ValueNotifier(
    widget.place().padding,
  );

  @override
  void dispose() {
    _padding.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.sheet,
    builder: (_, map) {
      final now = widget.place();
      // Once a frame, however often the sheet spoke. The map only sends it
      // on; nothing is built for it.
      _padding.value = now.padding;
      return Transform.translate(offset: Offset(0, -now.lift), child: map);
    },
    child: widget.builder(_padding),
  );
}
