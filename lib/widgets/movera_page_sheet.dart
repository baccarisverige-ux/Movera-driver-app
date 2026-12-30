import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_icons.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/owned_route_exit.dart';

const moveraSheetBarrier = Color(0x6B0F141E);

/// Opens a [MoveraSheet]: white, round top corners, handle, title left,
/// X right. Use it as `showModalBottomSheet`; it returns what the sheet is
/// popped with.
Future<T?> showMoveraSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  bool enableDrag = true,
  bool isDismissible = true,
  Key? sheetKey,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  enableDrag: enableDrag,
  isDismissible: isDismissible,
  backgroundColor: Colors.transparent,
  barrierColor: moveraSheetBarrier,
  elevation: 0,
  builder: (context) => MoveraSheet(
    key: sheetKey,
    title: title,
    child: Builder(builder: builder),
  ),
);

/// The sheet itself, for a `showModalBottomSheet` of one's own (transparent
/// background, [moveraSheetBarrier]). It keeps clear of the keyboard and of
/// the phone's bottom edge; what does not fit scrolls, title included.
class MoveraSheet extends StatelessWidget {
  const MoveraSheet({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
    this.closeKey,
    this.bottomSpace = 0,
  });

  final String title;
  final Widget child;

  /// What the X does; by default it closes the sheet, asking its PopScope.
  final VoidCallback? onClose;
  final Key? closeKey;

  /// Air under the last row, above the phone's bottom edge (on the
  /// approved sheets wsaf1 and wpl1 that edge alone is the air: 0).
  final double bottomSpace;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: k.surfaceRaised,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20.9)),
        child: DefaultTextStyle.merge(
          style: MoveraPageText.style(15, color: k.text),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8.5),
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: k.sheetHandle,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(2),
                        ),
                      ),
                      child: const SizedBox(width: 35.8, height: 3.9),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 55.4),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15.64, right: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: KeepWordsText(
                                title,
                                style: MoveraPageText.title.copyWith(
                                  color: k.text,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            key: closeKey,
                            tooltip: tr.close,
                            onPressed: onClose ?? () => maybePopOwned(context),
                            icon: MoveraStrokeIcon(
                              MoveraStroke.close,
                              size: 20.9,
                              color: k.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  child,
                  SizedBox(height: bottomSpace),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
