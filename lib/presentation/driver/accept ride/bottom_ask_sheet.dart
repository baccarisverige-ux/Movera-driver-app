import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_head.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_icons.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// A question at the bottom edge over the map, in the approved pictures of
/// 2026-12-25 ("Rider changes the route", "Destination: confirm"): white
/// head, grey middle with one white card, white foot with the buttons. Its
/// sizes are the pictures' px x 402 / 920.
class BottomAskSheet extends StatelessWidget {
  const BottomAskSheet({
    super.key,
    this.sheetKey,
    required this.title,
    this.titleKey,
    this.under,
    this.underKey,
    this.closeKey,
    this.onClose,
    required this.bodyHeight,
    this.maxHeight = double.infinity,
    required this.rows,
    this.belowCard,
    required this.buttons,
  });

  final Key? sheetKey, titleKey, underKey, closeKey;

  /// [under]: the small line below the title.
  final String title;
  final String? under;

  /// The X. With it the head stays while the middle scrolls, and its words
  /// stop growing at 1.3; null: no X.
  final VoidCallback? onClose;

  /// The grey part, also when it holds little.
  final double bodyHeight;

  /// What does not fit under it scrolls; the buttons always stay.
  final double maxHeight;

  /// The rows of the white card, thin lines between them.
  final List<Widget> rows;
  final Widget? belowCard;
  final Widget buttons;

  static const side = 16.2, inside = 16.6;

  /// The light value of MoveraTokens.askQuiet, for pages not yet on the
  /// tokens.
  static const quiet = Color(0xFF737984);
  static const _footSide = 7.9;

  /// Owner 2026-12-25: straight, on every sheet of this look.
  static const _corners = BorderRadius.zero;

  static TextStyle _title(BuildContext context) => MoveraPageText.style(
    19.2,
    weight: FontWeight.w700,
    color: MoveraTokens.of(context).text,
    line: 23.3,
    spacing: -.26,
  );
  static TextStyle _under(BuildContext context) => MoveraPageText.style(
    12.7,
    color: MoveraTokens.of(context).askQuiet,
    line: 15.4,
  );

  @override
  Widget build(BuildContext context) {
    final fixedHead = onClose != null;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: RideLetters(
        child: DecoratedBox(
          // Its edge over the opened ride sheet, white on white.
          decoration: const BoxDecoration(
            borderRadius: _corners,
            boxShadow: [
              BoxShadow(
                color: Color(0x33121622),
                offset: Offset(0, -2),
                blurRadius: 16,
              ),
            ],
          ),
          child: Material(
            key: sheetKey,
            color: MoveraTokens.of(context).surfaceRaised,
            clipBehavior: Clip.antiAlias,
            borderRadius: _corners,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fixedHead) _head(context),
                Flexible(
                  child: _Middle(
                    edge: fixedHead,
                    children: [if (!fixedHead) _head(context), _body(context)],
                  ),
                ),
                _foot(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final under = this.under;
    final close = onClose;
    final words = Column(
      children: [
        RideQuestionGrip(40.2, 3.5, MoveraTokens.of(context).askGrip),
        SizedBox(height: under == null ? 17.6 : 12.3),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: close == null ? 0 : 44),
          child: Column(
            children: [
              Semantics(
                header: true,
                child: KeepWordsText(
                  title,
                  textKey: titleKey,
                  textAlign: TextAlign.center,
                  maxLines: close == null ? null : 2,
                  overflow: close == null ? null : TextOverflow.ellipsis,
                  style: _title(context),
                ),
              ),
              if (under != null) ...[
                const SizedBox(height: 2.4),
                Text(
                  under.isEmpty ? '\u00A0' : under,
                  key: underKey,
                  textAlign: TextAlign.center,
                  style: _under(context),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final white = ColoredBox(
      color: MoveraTokens.of(context).surfaceRaised,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8.7, 20, under == null ? 22 : 20),
            child: words,
          ),
          if (close != null)
            // 40 to see, 48 to touch.
            PositionedDirectional(
              start: side - 3.9,
              top: 19.7,
              child: IconButton(
                key: closeKey,
                tooltip: tr.close,
                onPressed: close,
                style: IconButton.styleFrom(
                  backgroundColor: MoveraTokens.of(context).greyButton,
                  fixedSize: const Size.square(40.2),
                  minimumSize: const Size.square(40.2),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.padded,
                  visualDensity: VisualDensity.standard,
                ),
                icon: DestinationIcon.clear.draw(16.6),
              ),
            ),
        ],
      ),
    );
    return close == null
        ? white
        : MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: RideSheetSizes.scalerOf(context)),
            child: white,
          );
  }

  Widget _body(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: bodyHeight),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(side, 14.9, side, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [if (rows.isNotEmpty) _card(context), ?belowCard],
      ),
    ),
  );

  Widget _card(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).surfaceRaised,
      borderRadius: BorderRadius.circular(17.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D1B1C20),
          offset: Offset(0, 3.5),
          blurRadius: 11,
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            SizedBox(
              height: 1,
              child: ColoredBox(color: MoveraTokens.of(context).askLine),
            ),
          row,
        ],
      ],
    ),
  );

  Widget _foot(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).surfaceRaised,
      boxShadow: [
        BoxShadow(
          color: Color(0x101B1C20),
          offset: Offset(0, -2.6),
          blurRadius: 7.9,
        ),
      ],
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        _footSide,
        9.6,
        _footSide,
        math.max(_footSide, MediaQuery.paddingOf(context).bottom - 1.7),
      ),
      // Above 2.0 long words would push the middle off a small phone.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 2,
        child: buttons,
      ),
    ),
  );
}

/// The grey middle; what goes under a head that stays gets the head's edge.
class _Middle extends StatefulWidget {
  const _Middle({required this.edge, required this.children});

  final bool edge;
  final List<Widget> children;

  @override
  State<_Middle> createState() => _MiddleState();
}

class _MiddleState extends State<_Middle> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: MoveraTokens.of(context).greyButton,
    child: Stack(
      children: [
        SingleChildScrollView(
          controller: _scroll,
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.children,
          ),
        ),
        if (widget.edge)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: RideHeadEdge(scroll: _scroll),
          ),
      ],
    ),
  );
}
