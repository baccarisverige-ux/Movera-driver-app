import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/support_ai.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// The routes that show a page of support now.
final Set<Route<dynamic>> _supportRoutes = {};

/// The X of every support page: out of support, to the page he came from
/// (Trip details, Notifications); from the menu down to Home, as before.
/// The only place that decides it.
void closeSupport(BuildContext context) => closeMoveraPages(
  context,
  only: {..._supportRoutes, ?ModalRoute.of(context)},
);

/// The top bar of every support page: back, who he talks to, X.
class SupportTopBar extends StatefulWidget {
  /// "Movera Support" with the car; once a person has joined, [person].
  /// While the AI has it: [ai], its name, with the robot.
  const SupportTopBar({super.key, this.person, this.ai, this.aiWrites = false})
    : title = null;

  /// A page that is no conversation: only its name.
  const SupportTopBar.page(String this.title, {super.key})
    : person = null,
      ai = null,
      aiWrites = false;

  final String? person;
  final String? ai;
  final bool aiWrites;
  final String? title;

  @override
  State<SupportTopBar> createState() => _SupportTopBarState();
}

class _SupportTopBarState extends State<SupportTopBar> {
  Route<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    _supportRoutes.remove(_route);
    _route = route;
    if (route != null) _supportRoutes.add(route);
  }

  @override
  void dispose() {
    _supportRoutes.remove(_route);
    super.dispose();
  }

  static Widget _button({
    Key? key,
    required String name,
    required CustomPainter sign,
    required VoidCallback onTap,
  }) => IconButton(
    key: key,
    tooltip: name,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    onPressed: onTap,
    icon: CustomPaint(size: const Size.square(21), painter: sign),
  );

  @override
  Widget build(BuildContext context) {
    final ai = widget.ai;
    final person = ai == null ? widget.person : null;
    final under = switch ((ai, person)) {
      (_?, _) => widget.aiWrites ? tr.supportAiWriting : tr.supportAiAgent,
      (_, _?) => tr.supportMovera,
      _ => null,
    };
    final title = widget.title;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SupportColours.of(context).panel,
        boxShadow: SupportLook.barShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            8,
            MediaQuery.paddingOf(context).top,
            8,
            0,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Row(
              children: [
                _button(
                  name: tr.back,
                  sign: _Arrow(MoveraTokens.of(context).text),
                  onTap: () => maybePopOwned(context),
                ),
                const SizedBox(width: 4),
                if (title == null) ...[
                  if (ai == null)
                    SupportFace(name: person, size: 44)
                  else
                    SupportRobot(size: 44, moves: widget.aiWrites),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          KeepWordsText(
                            title ?? ai ?? person ?? tr.supportMovera,
                            from: 0,
                            style: SupportLook.text(
                              16.7,
                              weight: FontWeight.w700,
                              line: 20.7,
                              spacing: -.27,
                              color: SupportColours.of(context).ink,
                            ),
                          ),
                          if (under != null)
                            KeepWordsText(
                              under,
                              from: 0,
                              style: SupportLook.text(
                                12.7,
                                line: 15.3,
                                color: widget.aiWrites && ai != null
                                    ? SupportColours.of(context).dot
                                    : SupportColours.of(context).away,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                _button(
                  key: const ValueKey('movera-page-close'),
                  name: tr.close,
                  sign: _Cross(MoveraTokens.of(context).text),
                  onTap: () => closeSupport(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Paint _line(Color colour) => Paint()
  ..color = colour
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.7
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

class _Arrow extends CustomPainter {
  const _Arrow(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      Path()
        ..moveTo(20.5, 12)
        ..lineTo(4, 12)
        ..moveTo(10.5, 5.5)
        ..lineTo(4, 12)
        ..lineTo(10.5, 18.5),
      _line(colour),
    );
  }

  @override
  bool shouldRepaint(_Arrow old) => old.colour != colour;
}

class _Cross extends CustomPainter {
  const _Cross(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas
      ..drawLine(
        const Offset(5.5, 5.5),
        const Offset(18.5, 18.5),
        _line(colour),
      )
      ..drawLine(
        const Offset(18.5, 5.5),
        const Offset(5.5, 18.5),
        _line(colour),
      );
  }

  @override
  bool shouldRepaint(_Cross old) => old.colour != colour;
}
