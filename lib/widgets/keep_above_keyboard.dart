import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Owner 2026-10-30 (screen video, sign-in on iPhone): "When clic on any box
/// to fill, why the botton continue doesnt show up with keyboard!?"
///
/// Wrap a form's main button (Continue, Verify, Save…) with this. When the
/// keyboard opens or grows while a text field of the same scroll view has
/// focus, the scroll view moves so that this button sits just above the
/// keyboard; the focused field stays visible too (it wins when both do not
/// fit). Everything between them (the terms tick, the error line) is then
/// on screen.
///
/// Works the same in the store apps and in the browser: Flutter's web
/// engine reports the keyboard as `viewInsets` from `window.visualViewport`
/// (iPhone Safari, Android Chrome), and the [Scaffold] shrinks its body by
/// it ([Scaffold.resizeToAvoidBottomInset], on by default). The scroll
/// view itself only brings the focused field into view, never the button
/// under it: that is the bug this widget fixes.
class KeepAboveKeyboard extends StatefulWidget {
  const KeepAboveKeyboard({super.key, required this.child, this.gap = 8});

  final Widget child;

  /// Space kept between the button and the keyboard.
  final double gap;

  @override
  State<KeepAboveKeyboard> createState() => _KeepAboveKeyboardState();
}

class _KeepAboveKeyboardState extends State<KeepAboveKeyboard>
    with WidgetsBindingObserver {
  final _area = GlobalKey();
  double _lastInset = 0;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_focusMoved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastInset = _keyboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_focusMoved);
    super.dispose();
  }

  double _keyboard() {
    final view = View.maybeOf(context);
    if (view == null) return 0;
    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final inset = _keyboard();
    final grew = inset > _lastInset + 0.5;
    _lastInset = inset;
    if (!grew || inset <= 0) return;
    _schedule();
  }

  /// The keyboard stays up while the person moves to the next field.
  void _focusMoved() {
    if (!mounted || _keyboard() <= 0) return;
    _schedule();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    // After the frame that lays the page out in its new, shorter size.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      reveal();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Moves the page so the button and the focused field are both visible.
  ///
  /// Job C (2026-12-01, driver crash "Null check" in
  /// RenderSliverMultiBoxAdaptor.childMainAxisPosition): no error escapes
  /// it. Each step runs only when the box and every lazy-list child above
  /// it, up to the root, are laid out; the move awaits each scroll level's
  /// Future inside a try/catch (see [_show]), and the field step
  /// runs on the NEXT frame, after the button step is laid out (a lazy list
  /// may have recycled children in between). A page that leaves while the
  /// keyboard animates simply skips the step.
  void reveal() {
    if (!mounted) return;
    final focused = FocusManager.instance.primaryFocus?.context;
    final area = _area.currentContext;
    if (focused == null || area == null) return;
    final page = Scrollable.maybeOf(area);
    if (page == null || !_inside(focused, page.context)) return;
    // The button at the bottom edge of what is visible ...
    unawaited(_show(area, ScrollPositionAlignmentPolicy.keepVisibleAtEnd));
    // ... then, once that move is laid out, the field back in view if it
    // was pushed off the top. Focus may have moved meanwhile: read it again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = FocusManager.instance.primaryFocus?.context;
      final area = _area.currentContext;
      if (now == null || area == null) return;
      final page = Scrollable.maybeOf(area);
      if (page == null || !_inside(now, page.context)) return;
      unawaited(_show(now, ScrollPositionAlignmentPolicy.keepVisibleAtStart));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Moves every scroll view above [target], innermost first, like
  /// Scrollable.ensureVisible, but each level's Future is awaited here so
  /// an error lands in this try/catch instead of escaping as an unhandled
  /// async error (Scrollable.ensureVisible is async in Flutter 3.47 and its
  /// Future was dropped, so a try/catch around it caught nothing).
  static Future<void> _show(
    BuildContext target,
    ScrollPositionAlignmentPolicy policy,
  ) async {
    try {
      if (!target.mounted) return;
      RenderObject? object = target.findRenderObject();
      ScrollableState? scrollable = Scrollable.maybeOf(target);
      while (scrollable != null && scrollable.mounted) {
        // Checked again at every level: the move below may relayout.
        if (!_laidOut(object)) return;
        await scrollable.position.ensureVisible(
          object!,
          alignmentPolicy: policy,
        );
        if (!scrollable.mounted) return;
        object = scrollable.context.findRenderObject();
        scrollable = Scrollable.maybeOf(scrollable.context);
      }
    } catch (error) {
      // Last guard: moving the page is a comfort, never worth a crash.
      debugPrint('KeepAboveKeyboard: reveal skipped ($error)');
    }
  }

  /// True when [node] and every list child above it, through EVERY
  /// viewport up to the root, were laid out in the last pass (what
  /// ensureVisible reads at each level).
  static bool _laidOut(RenderObject? node) {
    if (node == null || !node.attached) return false;
    if (node is RenderBox && !node.hasSize) return false;
    for (RenderObject? at = node; at != null; at = at.parent) {
      if (!at.attached) return false;
      final data = at.parentData;
      if (data is SliverMultiBoxAdaptorParentData &&
          data.layoutOffset == null) {
        return false;
      }
      if (at is RenderSliver && at.geometry == null) return false;
      if (at is RenderBox && !at.hasSize) return false;
    }
    return true;
  }

  static bool _inside(BuildContext child, BuildContext ancestor) {
    if (child == ancestor) return true;
    var found = false;
    child.visitAncestorElements((element) {
      if (element == ancestor) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: _area,
      // The gap is part of what must be visible, so the button does not
      // touch the keyboard's edge.
      padding: EdgeInsets.only(bottom: widget.gap),
      child: widget.child,
    );
  }
}
