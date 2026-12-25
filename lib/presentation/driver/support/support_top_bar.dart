import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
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
  const SupportTopBar({super.key, this.person}) : title = null;

  /// A page that is no conversation: only its name.
  const SupportTopBar.page(String this.title, {super.key}) : person = null;

  final String? person;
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
    final person = widget.person;
    final title = widget.title;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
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
                  sign: const _Arrow(),
                  onTap: () => maybePopOwned(context),
                ),
                const SizedBox(width: 4),
                if (title == null) ...[
                  SupportFace(name: person, size: 44),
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
                            title ?? person ?? tr.supportMovera,
                            from: 0,
                            style: SupportLook.text(
                              16.7,
                              weight: FontWeight.w700,
                              line: 20.7,
                              spacing: -.27,
                            ),
                          ),
                          if (person != null)
                            KeepWordsText(
                              tr.supportMovera,
                              from: 0,
                              style: SupportLook.text(
                                12.7,
                                line: 15.3,
                                color: const Color(0xFF737984),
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
                  sign: const _Cross(),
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

Paint get _line => Paint()
  ..color = MoveraPageColors.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.7
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

class _Arrow extends CustomPainter {
  const _Arrow();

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
      _line,
    );
  }

  @override
  bool shouldRepaint(_Arrow old) => false;
}

class _Cross extends CustomPainter {
  const _Cross();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas
      ..drawLine(const Offset(5.5, 5.5), const Offset(18.5, 18.5), _line)
      ..drawLine(const Offset(18.5, 5.5), const Offset(5.5, 18.5), _line);
  }

  @override
  bool shouldRepaint(_Cross old) => false;
}
