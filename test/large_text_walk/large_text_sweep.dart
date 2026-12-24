// Job 35 (owner, 2026-12-22): every driver page at 320x568 and 390x844,
// text 1.6, 2.0 and 3.12, in sv, fr and en: what is REALLY cut, not only
// below the screen's edge (as session C did for the rider, REPORT-C M4).
//
// For every text on the page (scrolled through, 14 swipes at most):
//   dots    the text lost lines ("…" or a line limit),
//   cut     its own box is lower than the text needs (a fixed height),
//   clipped a clip that is not a scroll view cuts it,
//   split   a word breaks inside (two letters on both sides of a line end),
//   stripes a Flex overflowed (the yellow and black stripes).
// Texts that only lie below the edge of a scroll view are NOT counted.
//
// Real fonts: Roboto (the app's default) and Urbanist (its own asset).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/l10n/app_localizations.dart';

Future<void> loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final roboto = FontLoader('Roboto');
    for (final w in ['Regular', 'Medium', 'Bold', 'Black', 'Light', 'Thin']) {
      final file = File(
        '$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf',
      );
      if (file.existsSync()) {
        roboto.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await roboto.load();
  }
  final urbanist = FontLoader('Urbanist');
  for (final w in ['500', '600', '800']) {
    urbanist.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/urbanist/Urbanist-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await urbanist.load();
  // The new design's pages (SPEC-BUILD.md, shared look) are in Inter: they
  // are measured in the app's own Inter, not in the test font.
  final inter = FontLoader('Inter');
  for (final w in ['400', '500', '600']) {
    inter.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await inter.load();
}

bool _letter(int c) =>
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0x61 && c <= 0x7A) ||
    (c >= 0xC0 && c <= 0x24F) ||
    (c >= 0x30 && c <= 0x39);

/// One cut text.
class Cut {
  Cut(this.kind, this.text, this.where);
  final String kind;
  final String text;
  final String where;
  @override
  String toString() => '$kind "$text"${where.isEmpty ? '' : ' [$where]'}';
}

/// Said when no file of the app's own lib/ made a cut text: a check that
/// names files must then fail, never pass by seeing nothing.
const noAppFile = 'NO-APP-FILE';

/// The app's own file and line that made [o] (the nearest widget created
/// in lib/), as the widget inspector knows it.
String _creator(RenderObject o) {
  final c = o.debugCreator;
  if (c is! DebugCreator) return noAppFile;
  final delegate = InspectorSerializationDelegate(
    service: WidgetInspectorService.instance,
    groupName: 'job35',
  );
  String? found;
  void look(Element e) {
    final json = e.toDiagnosticsNode().toJsonMap(delegate);
    final at = json['creationLocation'];
    if (at is Map) {
      // The app's own lib/, whatever the checkout's folder is called
      // (answer 2026-12-23 00:55: a folder of another name saw nothing).
      final file = Uri.decodeFull(at['file'].toString());
      final app = '${Directory.current.path}/lib/';
      final i = file.indexOf(app);
      // The repairs' own helper is not the page that uses it.
      if (i >= 0 && !file.endsWith('widgets/large_text.dart')) {
        found = '${file.substring(i + app.length)}:${at['line']}';
      }
    }
  }

  look(c.element);
  if (found == null) {
    c.element.visitAncestorElements((e) {
      look(e);
      return found == null;
    });
  }
  return found ?? noAppFile;
}

/// The cuts of every paragraph laid out now.
Iterable<Cut> cutsNow(WidgetTester t) sync* {
  final view = t.view.physicalSize / t.view.devicePixelRatio;
  for (final element in find.byType(RichText).evaluate()) {
    final p = element.renderObject;
    if (p is! RenderParagraph || !p.attached || !p.hasSize) continue;
    final text = p.text.toPlainText();
    if (text.trim().isEmpty) continue;
    if (text.runes.every((c) => c >= 0xE000 && c <= 0xF8FF)) continue;
    final short = text.length > 60 ? '${text.substring(0, 60)}…' : text;
    final width = p.size.width;
    // dots: lines lost.
    if (p.didExceedMaxLines) {
      yield Cut('dots', short, _creator(p));
      continue;
    }
    // cut: its own box lower than the text needs.
    final need = p.getMaxIntrinsicHeight(width);
    if (need > p.size.height + 1) {
      yield Cut(
        'cut',
        short,
        '${_creator(p)} '
            '${p.size.height.toStringAsFixed(0)}<${need.toStringAsFixed(0)}',
      );
      continue;
    }
    // split: a word broken at a line end.
    // The paragraph's own lines: where each line ends (its boxes' right
    // edge), and the letters on both sides of that end.
    var split = false;
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    final tops = <double>{for (final b in boxes) b.top.roundToDouble()};
    if (tops.length > 1) {
      final sorted = tops.toList()..sort();
      for (final top in sorted.take(sorted.length - 1)) {
        final lineBoxes = boxes.where((b) => b.top.roundToDouble() == top);
        final right = lineBoxes
            .map((b) => b.right)
            .reduce((a, b) => a > b ? a : b);
        final bottom = lineBoxes.first.bottom;
        final at = p
            .getPositionForOffset(Offset(right - 0.5, (top + bottom) / 2))
            .offset;
        // The character at the line end and the one that starts the next.
        var end = at;
        while (end < text.length &&
            _letter(text.codeUnitAt(end)) &&
            p
                    .getOffsetForCaret(TextPosition(offset: end + 1), Rect.zero)
                    .dy
                    .roundToDouble() <=
                top + 0.5) {
          end++;
        }
        if (end > 0 &&
            end < text.length &&
            _letter(text.codeUnitAt(end - 1)) &&
            _letter(text.codeUnitAt(end))) {
          split = true;
          break;
        }
      }
    }
    if (split) {
      yield Cut('split', short, _creator(p));
      continue;
    }
    // clipped: an ancestor clip (not a scroll view) cuts the text.
    final box = MatrixUtils.transformRect(
      p.getTransformTo(null),
      Offset.zero & p.size,
    );
    // Off the screen (another page, a closed sheet): not seen at all.
    if (box.right < 0 || box.left > view.width) continue;
    RenderObject? a = p.parent;
    while (a != null) {
      if (a is RenderAbstractViewport) break; // below a scroll edge: not a cut
      final clips =
          a is RenderClipRect ||
          a is RenderClipRRect ||
          a is RenderClipPath ||
          (a is RenderFlex && a.clipBehavior != Clip.none) ||
          (a is RenderStack && a.clipBehavior != Clip.none);
      if (clips && a is RenderBox && a.hasSize) {
        final clip = MatrixUtils.transformRect(
          a.getTransformTo(null),
          Offset.zero & a.size,
        );
        if (box.left < clip.left - 1 ||
            box.top < clip.top - 1 ||
            box.right > clip.right + 1 ||
            box.bottom > clip.bottom + 1) {
          yield Cut('clipped', short, _creator(a));
          break;
        }
      }
      a = a.parent;
    }
  }
}

/// Waits until every picture on the page is decoded, however busy the
/// machine is. Decoding runs in REAL time, next to the test's fake clock,
/// and a picture with only a height has no width before it: the texts next
/// to it (AcceptanceRate's "Sample" line) stood elsewhere when the machine
/// was slow.
Future<void> _picturesReady(WidgetTester t) async {
  final waiting = [
    for (final e in find.byType(Image).evaluate())
      if (find
          .descendant(
            of: find.byElementPredicate((x) => x == e),
            matching: find.byWidgetPredicate(
              (w) => w is RawImage && w.image == null,
            ),
          )
          .evaluate()
          .isNotEmpty)
        e,
  ];
  if (waiting.isEmpty) return;
  await t.runAsync(
    () => Future.wait([
      for (final e in waiting)
        // A picture that cannot be had shows what the page shows then.
        precacheImage((e.widget as Image).image, e, onError: (_, _) {}),
    ]),
  );
  await t.pump();
}

/// Opens [page], walks it through and returns every cut once.
Future<Set<String>> walk(
  WidgetTester t,
  Widget Function() page, {
  required String language,
  required Size size,
  required double text,
  List<String>? places,
}) async {
  DriverAppTexts.language = language;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final stripes = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (message.contains('overflowed')) {
      final px = RegExp(r'overflowed by ([\d.]+) pixels').firstMatch(message);
      final ro = details.informationCollector
          ?.call()
          .map((e) => e.toString())
          .firstWhere(
            (s) =>
                s.contains('creator') ||
                s.contains('Row') ||
                s.contains('Column'),
            orElse: () => '',
          );
      stripes.add('stripes ${px?.group(1) ?? '?'} px ${ro ?? ''}'.trim());
    } else {
      previous?.call(details);
    }
  };
  addTearDown(() => FlutterError.onError = previous);
  await t.pumpWidget(const SizedBox());
  // No picture is left over from the page, language or test before: every
  // walk starts the same, whatever ran before it and however fast.
  imageCache
    ..clear()
    ..clearLiveImages();
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => page(),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  final found = <String>{};
  Future<void> take() async {
    await _picturesReady(t);
    found.addAll(cutsNow(t).map((c) => c.toString()));
    places?.addAll(placesNow(t));
  }

  await take();
  final scroll = find.byType(Scrollable);
  for (var i = 0; i < 14 && scroll.evaluate().isNotEmpty; i++) {
    // The largest vertical scroll view of the page.
    final states = t
        .stateList<ScrollableState>(scroll)
        .where((s) => s.axisDirection == AxisDirection.down)
        .toList();
    if (states.isEmpty) break;
    states.sort(
      (a, b) =>
          b.position.viewportDimension.compareTo(a.position.viewportDimension),
    );
    final position = states.first.position;
    if (position.pixels >= position.maxScrollExtent - 1) break;
    position.jumpTo(
      (position.pixels + position.viewportDimension * 0.7).clamp(
        0,
        position.maxScrollExtent,
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    await take();
  }
  found.addAll(stripes);
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
  return found;
}

/// Every text on the screen and its place, rounded to a tenth of a point:
/// the proof that a page did not change at all.
Iterable<String> placesNow(WidgetTester t) sync* {
  for (final element in find.byType(RichText).evaluate()) {
    final p = element.renderObject;
    if (p is! RenderParagraph || !p.attached || !p.hasSize) continue;
    final r = MatrixUtils.transformRect(
      p.getTransformTo(null),
      Offset.zero & p.size,
    );
    String f(double v) => v.toStringAsFixed(1);
    yield '${p.text.toPlainText()}@${f(r.left)},${f(r.top)},'
        '${f(r.width)}x${f(r.height)}';
  }
}
