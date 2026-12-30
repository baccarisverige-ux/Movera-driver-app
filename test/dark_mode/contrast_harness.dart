import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dark mode, step 0: pump a screen in light AND dark, and check that every
/// text on it reads (contrast >= 4.5:1, WCAG AA). Not a test.
///
/// How a text is judged: its colour comes from the text itself (its
/// TextSpan, mixed over the background when it is see-through); its
/// background is the most common pixel in a thin ring just around the text
/// on the drawn picture. Fonts do not matter (the ring is outside the
/// letters), so the test font works too.
///
/// Use:
///   await expectReadableInBothModes(t, (_) => const MyScreen());
/// or, to judge with the app's own themes:
///   await expectReadableInBothModes(t, builder, light: a, dark: b);
const minimumContrast = 4.5;

/// An icon (a font glyph, as Material's Icon draws it) is a graphic: WCAG
/// 1.4.11 asks 3:1 of it, not the 4.5:1 of words.
const minimumIconContrast = 3.0;

/// True when every letter of [text] is a private-use glyph (an icon).
bool isIconGlyph(String text) =>
    text.isNotEmpty &&
    text.runes.every((r) => (r >= 0xE000 && r <= 0xF8FF) || r >= 0xF0000);

String _label(String text) => isIconGlyph(text)
    ? 'icon ${text.runes.map((r) => 'U+${r.toRadixString(16).toUpperCase()}').join(' ')}'
    : text;

/// One text that does not read.
class ContrastIssue {
  const ContrastIssue(this.mode, this.text, this.ratio, this.ink, this.under);

  final ThemeMode mode;
  final String text;
  final double ratio;
  final Color ink;
  final Color under;

  @override
  String toString() =>
      '${mode.name}: "$text" ${ratio.toStringAsFixed(2)}:1 '
      '(text ${_hex(ink)} on ${_hex(under)})';
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

/// WCAG relative luminance.
double luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// WCAG contrast ratio of two opaque colours (1 to 21).
double contrastRatio(Color a, Color b) {
  final la = luminance(a), lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [ink] laid over the opaque [under].
Color over(Color ink, Color under) => Color.alphaBlend(ink, under);

/// Pumps [builder] once with ThemeMode.light and once with ThemeMode.dark
/// and returns every text that reads below [minimum]. [skip] names texts
/// that are left out on purpose (say why in the test). [settle] runs after
/// the first frame, before the picture (a screen that loads first).
Future<List<ContrastIssue>> contrastIssuesInBothModes(
  WidgetTester t,
  WidgetBuilder builder, {
  ThemeData? light,
  ThemeData? dark,
  Size size = const Size(393, 852),
  double minimum = minimumContrast,
  Set<String> skip = const {},
  Future<void> Function(WidgetTester t)? settle,
}) async {
  final issues = <ContrastIssue>[];
  for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
    issues.addAll(
      await contrastIssuesIn(
        t,
        builder,
        mode: mode,
        light: light,
        dark: dark,
        size: size,
        minimum: minimum,
        skip: skip,
        settle: settle,
      ),
    );
  }
  return issues;
}

/// The same check, red with the list of texts when one does not read.
Future<void> expectReadableInBothModes(
  WidgetTester t,
  WidgetBuilder builder, {
  ThemeData? light,
  ThemeData? dark,
  Size size = const Size(393, 852),
  Set<String> skip = const {},
  Future<void> Function(WidgetTester t)? settle,
}) async {
  final issues = await contrastIssuesInBothModes(
    t,
    builder,
    light: light,
    dark: dark,
    size: size,
    skip: skip,
    settle: settle,
  );
  expect(issues, isEmpty, reason: issues.join('\n'));
}

/// One mode.
Future<List<ContrastIssue>> contrastIssuesIn(
  WidgetTester t,
  WidgetBuilder builder, {
  required ThemeMode mode,
  ThemeData? light,
  ThemeData? dark,
  Size size = const Size(393, 852),
  double minimum = minimumContrast,
  Set<String> skip = const {},
  Future<void> Function(WidgetTester t)? settle,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final key = GlobalKey();
  await t.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: light ?? ThemeData.light(),
        darkTheme: dark ?? ThemeData.dark(),
        themeMode: mode,
        home: Builder(builder: builder),
      ),
    ),
  );
  await t.pump();
  // A screen that reads the server first: let it load (G4).
  if (settle != null) await settle(t);
  return contrastIssuesOnScreen(
    t,
    key,
    mode: mode,
    minimum: minimum,
    skip: skip,
  );
}

/// The check on what is already pumped under the RepaintBoundary [key]
/// (a whole app, say); [mode] only labels the issues.
Future<List<ContrastIssue>> contrastIssuesOnScreen(
  WidgetTester t,
  GlobalKey key, {
  required ThemeMode mode,
  double minimum = minimumContrast,
  Set<String> skip = const {},
  bool onTopOnly = false,
}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final picture = await t.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final out = _Pixels(image.width, image.height, bytes!);
    image.dispose();
    return out;
  });
  final issues = <ContrastIssue>[];
  final paragraphs = [
    for (final p in _paragraphs(boundary))
      if (p.hasSize && !p.size.isEmpty && (!onTopOnly || _onTop(boundary, p)))
        p,
  ];
  // Every text's box: a ring pixel inside another text is not background.
  final boxes = [
    for (final p in paragraphs)
      MatrixUtils.transformRect(
        p.getTransformTo(boundary),
        Offset.zero & p.size,
      ),
  ];
  for (var i = 0; i < paragraphs.length; i++) {
    final paragraph = paragraphs[i];
    final text = paragraph.text.toPlainText().trim();
    if (text.isEmpty || skip.contains(text)) continue;
    final ink = _inkOf(paragraph.text);
    if (ink == null || ink.a == 0) continue;
    final box = boxes[i];
    final others = [
      for (var j = 0; j < boxes.length; j++)
        if (j != i) boxes[j],
    ];
    final under = picture!.ringColour(box, others);
    if (under == null) continue;
    final ratio = contrastRatio(over(ink, under), under);
    final icon = isIconGlyph(text);
    final floor = icon && minimum > minimumIconContrast
        ? minimumIconContrast
        : minimum;
    if (ratio < floor) {
      issues.add(ContrastIssue(mode, _label(text), ratio, ink, under));
    }
  }
  return issues;
}

/// G7: [p] is on the top layer: a tap on its middle reaches it (not a
/// page under a sheet or behind a dialog's scrim).
bool _onTop(RenderRepaintBoundary boundary, RenderParagraph p) {
  final middle = MatrixUtils.transformPoint(
    p.getTransformTo(boundary),
    p.size.center(Offset.zero),
  );
  final result = BoxHitTestResult();
  boundary.hitTest(result, position: middle);
  return result.path.any((entry) => identical(entry.target, p));
}

Iterable<RenderParagraph> _paragraphs(RenderObject root) sync* {
  final found = <RenderParagraph>[];
  void visit(RenderObject o) {
    if (o is RenderParagraph) found.add(o);
    o.visitChildren(visit);
  }

  visit(root);
  yield* found;
}

/// The colour of the first text with letters (styles inherit down).
Color? _inkOf(InlineSpan span, [TextStyle? parent]) {
  final style = parent == null ? span.style : parent.merge(span.style);
  if (span is TextSpan) {
    if ((span.text ?? '').trim().isNotEmpty) {
      return style?.foreground?.color ?? style?.color;
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      final c = _inkOf(child, style);
      if (c != null) return c;
    }
  }
  return null;
}

class _Pixels {
  _Pixels(this.width, this.height, this.bytes);

  final int width;
  final int height;
  final ByteData bytes;

  Color _at(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(
      255,
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  }

  /// The most common pixel in a ring 1 to 3 px around [box], leaving out
  /// pixels inside [others] (the other texts), or null when nothing of the
  /// ring is left.
  Color? ringColour(Rect box, [List<Rect> others = const []]) {
    final counts = <int, int>{};
    void add(int x, int y) {
      if (x < 0 || y < 0 || x >= width || y >= height) return;
      final centre = Offset(x + .5, y + .5);
      if (others.any((o) => o.contains(centre))) return;
      final c = _at(x, y).toARGB32();
      counts[c] = (counts[c] ?? 0) + 1;
    }

    for (var d = 1; d <= 3; d++) {
      final l = box.left.floor() - d, r = box.right.ceil() + d - 1;
      final top = box.top.floor() - d, bottom = box.bottom.ceil() + d - 1;
      for (var x = l; x <= r; x++) {
        add(x, top);
        add(x, bottom);
      }
      for (var y = top + 1; y < bottom; y++) {
        add(l, y);
        add(r, y);
      }
    }
    if (counts.isEmpty) return null;
    final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return Color(best.key);
  }
}

/// The share of [key]'s pixels that are light (luminance over .5): a dark
/// screen keeps it small (G7: no white patches left in dark).
Future<double> lightShareOnScreen(WidgetTester t, GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await t.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var lit = 0;
    final n = image.width * image.height;
    for (var i = 0; i < n; i++) {
      final c = Color.fromARGB(
        255,
        bytes.getUint8(i * 4),
        bytes.getUint8(i * 4 + 1),
        bytes.getUint8(i * 4 + 2),
      );
      if (luminance(c) > .5) lit++;
    }
    image.dispose();
    return lit / n;
  }))!;
}
