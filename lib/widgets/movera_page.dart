/// THE SHARED PARTS OF THE DRIVER PAGES (approved pictures of 2026-12-24).
/// Import only this file. Sizes are the pictures' px / 3.069. Do not make a
/// second header, row, band, switch or button.
///
///     MoveraPage(
///       title: tr.appSettings,
///       children: [
///         MoveraSection(tr.volume),              // grey words above a band
///         MoveraBand(children: [                 // white band, lines, gaps
///           MoveraRow(icon: MoveraIcon.moon, title: ..., value: ..., onTap: ...),
///           MoveraSwitchRow(icon: ..., title: ..., subtitle: ..., value: on, onChanged: ...),
///         ]),
///         MoveraBand(separator: MoveraSeparator.text, children: [
///           MoveraCheckRow(title: 'Waze', selected: true, onTap: ...),
///         ]),
///         MoveraNotice(tr.hint),                 // grey text under a band
///         MoveraButtons([MoveraButton(label: ..., onTap: ...)]),
///       ],
///     )
///
/// * [MoveraPage]: header (back, title, X) that stays, the content scrolls
///   under it. X closes all open MoveraPages down to Home or the ride, never
///   further. `action:` takes the place of the X; `closeButton: false` leaves
///   it empty. `onBack:` for a page with its own way back. `body:` in place
///   of `children:` for a list of one's own. `bottom:` = [MoveraBottomBar].
///   `white: true` = main menu, Support, Profile: with [MoveraThinList] and
///   [MoveraRow.thin].
/// * The children place themselves: 23 pt above the first band, 34 pt
///   between bands, a [MoveraSection] or [MoveraNotice] hangs on its band.
///   Anything else: wrap it in [MoveraInset] (16 pt from the edges).
/// * [MoveraRow]: `tone:` blue (an action), red (112, delete), off;
///   `trailing:` for a button of its own; `subtitleWidget:` for a line with
///   a [MoveraStatusText]. No `onTap` = not a button, no chevron.
/// * [MoveraValueRow] label and amount; [MoveraStatusText] status words.
/// * [MoveraField] text field, [MoveraFieldRow] a picked value; both in a
///   `MoveraBand(separator: MoveraSeparator.full)`.
/// * [MoveraSlider], [MoveraSwitch], [MoveraChoiceChip], [MoveraPillButton],
///   [MoveraTextButton] ("Could not load. Try again"), [MoveraLoadingLine].
/// * [MoveraButton], `.white`, `.red`; `icon:`, `busy:`; null onTap = pale.
/// * [showMoveraSheet] / [MoveraSheet]: bottom sheet. Its last band has
///   `bottomLine: false`.
/// * [MoveraPageIcon] solid, `.thin` for the white pages; list: [MoveraIcon].
/// * Text styles and colours: [MoveraPageText], [MoveraPageColors].
///
/// Large text, screen reader names and 44 pt touch areas are inside.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_controls.dart';
import 'package:movera/widgets/movera_page_icons.dart';
import 'package:movera/widgets/movera_page_rows.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/owned_route_exit.dart';

export 'package:movera/widgets/movera_page_controls.dart';
export 'package:movera/widgets/movera_page_icons.dart';
export 'package:movera/widgets/movera_page_rows.dart';
export 'package:movera/widgets/movera_page_sheet.dart';
export 'package:movera/widgets/movera_page_style.dart';

class MoveraPage extends StatefulWidget {
  const MoveraPage({
    super.key,
    required this.title,
    this.children,
    this.body,
    this.listKey,
    this.controller,
    this.onBack,
    this.backButton = true,
    this.closeButton = true,
    this.onClose,
    this.action,
    this.bottom,
    this.white = false,
    this.flat = false,
    this.resizeToAvoidBottomInset,
    this.header,
  }) : assert((children == null) != (body == null));

  final String title;

  /// Sections, bands, notices and buttons, one under the other.
  final List<Widget>? children;

  /// In place of [children]: a scroll view of one's own.
  final Widget? body;
  final Key? listKey;
  final ScrollController? controller;

  /// By default the page's own route goes back, asking its PopScope.
  final VoidCallback? onBack;
  final bool backButton;
  final bool closeButton;

  /// By default [closeMoveraPages].
  final VoidCallback? onClose;

  /// The page's own button, in place of the X.
  final Widget? action;

  /// Stays at the bottom ([MoveraBottomBar]).
  final Widget? bottom;
  final bool white;

  /// The header has only a thin line under it, no shadow (My bank).
  final bool flat;
  final bool? resizeToAvoidBottomInset;

  /// In place of the header with [title]: the top bar of the support pages.
  final Widget? header;

  @override
  State<MoveraPage> createState() => _MoveraPageState();
}

/// The routes that show a [MoveraPage] now.
final Set<Route<dynamic>> _pages = {};

/// The open menu of a route (a drawer, so no page of its own): what closes it.
final Map<Route<dynamic>, VoidCallback> moveraOpenMenus = {};

/// The X: closes every page of the menu that is open and the menu itself,
/// down to what is under it (Home, a ride). A page that does not let go (unsaved, saving) is asked
/// first and stays when it says no.
/// [only]: no other page than these (support, over a page of its own).
void closeMoveraPages(BuildContext context, {Set<Route<dynamic>>? only}) {
  final own = ModalRoute.of(context);
  if (!context.mounted || own?.isCurrent != true) return;
  if (own!.isFirst || own.popDisposition == RoutePopDisposition.doNotPop) {
    maybePopOwned(context);
    return;
  }
  Route<dynamic>? under;
  Navigator.of(context).popUntil((route) {
    under = route;
    return route.isFirst ||
        !_pages.contains(route) ||
        only?.contains(route) == false ||
        route.popDisposition == RoutePopDisposition.doNotPop;
  });
  moveraOpenMenus[under]?.call();
}

class _MoveraPageState extends State<MoveraPage> {
  Route<dynamic>? _route;
  bool _scrolled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    _pages.remove(_route);
    _route = route;
    if (route != null) _pages.add(route);
  }

  @override
  void dispose() {
    _pages.remove(_route);
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      final scrolled = metrics.extentBefore > 0;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final children = widget.children;
    final k = MoveraTokens.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: moveraStatusBar(context),
      child: Scaffold(
        backgroundColor: widget.white ? k.surfaceRaised : k.surface,
        resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
        bottomNavigationBar: widget.bottom,
        body: DefaultTextStyle.merge(
          style: MoveraPageText.style(15, color: k.text),
          // Bottom up: the header is painted last, over the content.
          child: Column(
            verticalDirection: VerticalDirection.up,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) => _onMetrics(n.metrics, n.depth),
                    child: children == null
                        ? widget.body!
                        : ListView(
                            key: widget.listKey,
                            controller: widget.controller,
                            padding: EdgeInsets.only(
                              bottom: 28 + MediaQuery.paddingOf(context).bottom,
                            ),
                            children: moveraSpaced(
                              children,
                              white: widget.white,
                            ),
                          ),
                  ),
                ),
              ),
              widget.header ??
                  _Header(page: widget, shadow: widget.white || _scrolled),
            ],
          ),
        ),
      ),
    );
  }
}

/// The room between the parts of a page, for a [MoveraPage.body] that wants
/// the same.
List<Widget> moveraSpaced(List<Widget> children, {bool white = false}) {
  if (white) return children;
  final spaced = <Widget>[];
  Widget? before;
  // A notice that opens the page (nothing but a loading line above it).
  var openingNotice = false;
  for (final child in children) {
    final gap = switch ((before, child)) {
      (null, MoveraSection()) => 15.0,
      (null, MoveraNotice()) => 18.2,
      (null, MoveraLoadingLine()) => 0.0,
      (null, _) => 22.8,
      (MoveraLoadingLine(), MoveraSection()) => 15.0,
      (MoveraLoadingLine(), _) => 22.8,
      (MoveraSection(), _) => 6.5,
      // Measured on wemc1: a band under the notice that opens the page.
      (MoveraNotice(), MoveraBand()) when openingNotice => 12.1,
      (MoveraNotice(), _) => 16.0,
      (_, MoveraSection()) => 14.3,
      (MoveraButtons(), _) => 14.0,
      // wtset1: the note starts 9.5 pt under its band.
      (_, MoveraNotice()) => 9.5,
      (MoveraTextButton(), _) => 6.0,
      _ => 33.9,
    };
    if (gap > 0) spaced.add(SizedBox(height: gap));
    spaced.add(child);
    openingNotice =
        child is MoveraNotice &&
        (before == null || before is MoveraLoadingLine);
    before = child;
  }
  return spaced;
}

class _Header extends StatelessWidget {
  const _Header({required this.page, required this.shadow});

  final MoveraPage page;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final k = MoveraTokens.of(context);
    // As much room left and right, so the title stands in the middle.
    const side = 52.0;
    return AnimatedContainer(
      duration: still ? Duration.zero : const Duration(milliseconds: 160),
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      decoration: BoxDecoration(
        color: k.surfaceRaised,
        border: page.flat
            ? Border(bottom: BorderSide(color: k.thinLine))
            : null,
        boxShadow: page.flat
            ? null
            : [
                BoxShadow(
                  color: Color.fromRGBO(40, 44, 56, shadow ? .3 : 0),
                  offset: const Offset(0, 2),
                  blurRadius: 16.3,
                  spreadRadius: 3.3,
                ),
                BoxShadow(color: k.headerLine, spreadRadius: 1.63),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56.3),
          child: Row(
            children: [
              SizedBox(
                width: side,
                child: page.backButton
                    ? IconButton(
                        tooltip: tr.back,
                        padding: const EdgeInsets.only(left: 3),
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: page.onBack ?? () => maybePopOwned(context),
                        icon: MoveraStrokeIcon(
                          MoveraStroke.back,
                          size: 21.5,
                          color: k.text,
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  // A title word wider than the room between the buttons
                  // holds its size at any text size (Analytics at 320, sv
                  // 1.5: "Förhandsvisning"); else exactly a Text.
                  child: KeepWordsText(
                    page.title,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.title.copyWith(color: k.text),
                    from: 0,
                  ),
                ),
              ),
              if (page.action != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: side),
                  child: page.action,
                )
              else
                SizedBox(
                  width: side,
                  child: page.closeButton
                      ? IconButton(
                          key: const ValueKey('movera-page-close'),
                          tooltip: tr.close,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed:
                              page.onClose ?? () => closeMoveraPages(context),
                          icon: MoveraStrokeIcon(
                            MoveraStroke.close,
                            size: 21.5,
                            color: k.text,
                          ),
                        )
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The grey words above a band.
class MoveraSection extends StatelessWidget {
  const MoveraSection(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => MoveraInset(
    child: Semantics(
      header: true,
      child: KeepWordsText(
        text,
        style: MoveraPageText.section.copyWith(
          color: MoveraTokens.of(context).label,
        ),
      ),
    ),
  );
}

/// A few plain sentences on the grey.
class MoveraNotice extends StatelessWidget {
  const MoveraNotice(this.text, {super.key, this.textKey, this.center = false});

  final String text;
  final Key? textKey;
  final bool center;

  @override
  Widget build(BuildContext context) => MoveraInset(
    child: KeepWordsText(
      text,
      textKey: textKey,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: MoveraPageText.notice.copyWith(
        color: MoveraTokens.of(context).notice,
      ),
    ),
  );
}

/// 16 pt from both edges.
class MoveraInset extends StatelessWidget {
  const MoveraInset({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 15.64),
    child: child,
  );
}

/// One or more big buttons, [sideBySide] or under each other. From text 1.6
/// always under each other.
class MoveraButtons extends StatelessWidget {
  const MoveraButtons(this.buttons, {super.key, this.sideBySide = false});

  final List<Widget> buttons;
  final bool sideBySide;

  @override
  Widget build(BuildContext context) => MoveraInset(
    child: sideBySide && !isLargeText(context)
        ? Row(
            children: [
              for (final (i, button) in buttons.indexed) ...[
                if (i > 0) const SizedBox(width: 8.5),
                Expanded(child: button),
              ],
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, button) in buttons.indexed) ...[
                if (i > 0) const SizedBox(height: 9),
                button,
              ],
            ],
          ),
  );
}

/// The bar that stays at the bottom of a page, with its button in it.
class MoveraBottomBar extends StatelessWidget {
  const MoveraBottomBar({super.key, required this.child, this.color});

  final Widget child;

  /// The page ground ([MoveraTokens.surface]) when not given.
  final Color? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color ?? MoveraTokens.of(context).surface,
      boxShadow: const [
        BoxShadow(
          color: Color.fromRGBO(40, 44, 56, .22),
          offset: Offset(0, -2.6),
          blurRadius: 16.3,
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: child,
      ),
    ),
  );
}

/// The thin blue line under the header while the page loads.
class MoveraLoadingLine extends StatelessWidget {
  const MoveraLoadingLine({super.key});

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    return LinearProgressIndicator(
      minHeight: 3,
      color: k.brand,
      backgroundColor: k.track,
    );
  }
}

/// A few plain sentences in a white band, beside an icon (PIN
/// verification on live, wpl1). Not a button.
class MoveraSentenceRow extends StatelessWidget {
  const MoveraSentenceRow({super.key, required this.icon, required this.text});

  final MoveraIcon icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 14.5),
    child: Row(
      children: [
        MoveraPageIcon(icon),
        const SizedBox(width: 15),
        Expanded(
          child: KeepWordsText(
            text,
            style: MoveraPageText.sentence.copyWith(
              color: MoveraTokens.of(context).text,
            ),
          ),
        ),
      ],
    ),
  );
}
