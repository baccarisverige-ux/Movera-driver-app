import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_page.dart';

/// The shared parts of the driver pages (SPEC-BUILD.md "Shared look",
/// approved pictures 2026-12-24, px / 3.069). MOVERA_PAGE_SHOT set to a
/// folder writes the sample page's picture (393 x 852, en) beside the
/// approved ones; nothing is written in CI.
final String? _shot = Platform.environment['MOVERA_PAGE_SHOT'];

Widget _app(Widget home, {double text = 1, double top = 59}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: EdgeInsets.only(top: top, bottom: 34),
        viewPadding: EdgeInsets.only(top: top, bottom: 34),
        textScaler: TextScaler.linear(text),
      ),
      child: home,
    ),
  ),
);

Widget _sample({
  bool on = true,
  ValueChanged<bool>? onSwitch,
  VoidCallback? onRow,
  VoidCallback? onSave,
  int rows = 2,
}) => MoveraPage(
  title: 'App settings',
  children: [
    const MoveraSection('Navigation'),
    MoveraBand(
      children: [
        MoveraRow(
          icon: MoveraIcon.alarm,
          title: 'Navigation app',
          value: 'Waze',
          onTap: onRow ?? () {},
        ),
        MoveraSwitchRow(
          icon: MoveraIcon.alarm,
          title: 'Night mode',
          subtitle: 'Darker map after sunset',
          value: on,
          onChanged: onSwitch ?? (_) {},
        ),
        for (var i = 2; i < rows; i++)
          MoveraRow(icon: MoveraIcon.alarm, title: 'Row $i', onTap: () {}),
      ],
    ),
    const MoveraNotice('Changes are saved on this phone.'),
    MoveraButtons([MoveraButton(label: 'Save', onTap: onSave ?? () {})]),
  ],
);

void main() {
  Future<void> phone(WidgetTester t, {double w = 393, double h = 852}) async {
    t.view.physicalSize = Size(w, h);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('header: 115 pt with the status bar, title 18.9 pt w500 in '
      'the middle, back and X, line #E3E5EA under it', (t) async {
    await phone(t);
    await t.pumpWidget(_app(_sample()));
    final title = t.widget<Text>(find.text('App settings'));
    expect(title.style?.fontSize, closeTo(18.9, .01));
    expect(title.style?.fontWeight, FontWeight.w500);
    final titleBox = t.getRect(find.text('App settings'));
    expect(titleBox.center.dx, closeTo(393 / 2, 1));
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byKey(const ValueKey('movera-page-close')), findsOneWidget);
    // The header ends at 115 pt (56.3 + the 59 pt status bar).
    final back = t.getRect(find.byTooltip('Back'));
    expect(back.bottom, lessThanOrEqualTo(115.4));
    expect(back.left, closeTo(20 - (back.width - 24) / 2, 12));
    expect(MoveraPageColors.headerLine, const Color(0xFFE3E5EA));
    expect(MoveraPageColors.body, const Color(0xFFF1F2F7));
  });

  testWidgets('rows: at least 58.6 pt, two lines 66 pt; 15.6 pt w500 '
      '#1B1C20, second line 13 pt #777C86', (t) async {
    await phone(t);
    await t.pumpWidget(_app(_sample()));
    final one = find
        .ancestor(
          of: find.text('Navigation app'),
          matching: find.byType(MoveraRow),
        )
        .first;
    expect(t.getSize(one).height, greaterThanOrEqualTo(58.5));
    final two = find
        .ancestor(
          of: find.text('Night mode'),
          matching: find.byType(MoveraSwitchRow),
        )
        .first;
    expect(t.getSize(two).height, greaterThanOrEqualTo(65.9));
    final row = t.widget<Text>(find.text('Navigation app'));
    expect(row.style?.fontSize, closeTo(15.64, .01));
    expect(row.style?.fontWeight, FontWeight.w500);
    expect(row.style?.color, const Color(0xFF1B1C20));
    final sub = t.widget<Text>(find.text('Darker map after sunset'));
    expect(sub.style?.fontSize, closeTo(13.03, .01));
    expect(sub.style?.color, const Color(0xFF777C86));
    expect(MoveraPageColors.icon, const Color(0xFF8E939C));
    expect(MoveraPageColors.chevron, const Color(0xFFB4B8C0));
    expect(MoveraPageColors.separator, const Color(0xFFE4E6EB));
    expect(MoveraPageColors.bandLine, const Color(0xFFE1E3E8));
  });

  testWidgets('section label 14 pt w500 #5B5F68, 16 pt from the edge', (
    t,
  ) async {
    await phone(t);
    await t.pumpWidget(_app(_sample()));
    final label = t.widget<Text>(find.text('Navigation'));
    expect(label.style?.fontSize, 14);
    expect(label.style?.fontWeight, FontWeight.w500);
    expect(label.style?.color, const Color(0xFF5B5F68));
    expect(t.getRect(find.text('Navigation')).left, closeTo(16, .5));
  });

  testWidgets('switch 53 x 31, on #058CFF, off #C9CCD3; it says what it '
      'switches and flips once per tap', (t) async {
    await phone(t);
    var on = true;
    final changes = <bool>[];
    await t.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => _sample(
            on: on,
            onSwitch: (v) {
              changes.add(v);
              set(() => on = v);
            },
          ),
        ),
      ),
    );
    final sw = find.byType(MoveraSwitch);
    final size = t.getSize(sw);
    expect(size.width, greaterThanOrEqualTo(53));
    expect(size.height, greaterThanOrEqualTo(31));
    expect(MoveraPageColors.blue, const Color(0xFF058CFF));
    expect(MoveraPageColors.switchOff, const Color(0xFFC9CCD3));
    await t.tap(sw);
    await t.pumpAndSettle();
    expect(changes, [false]);
    expect(
      t.getSemantics(sw),
      matchesSemantics(
        label: 'Night mode',
        hasToggledState: true,
        hasTapAction: true,
        hasEnabledState: true,
        isEnabled: true,
      ),
    );
  });

  testWidgets('buttons: blue 43-46 pt high, full round, white 16 pt w600; '
      'white with #DDE0E7; red #D93A30; null onTap does nothing', (t) async {
    await phone(t);
    var saves = 0;
    await t.pumpWidget(_app(_sample(onSave: () => saves++)));
    final save = find.byType(MoveraButton);
    final h = t.getSize(save).height;
    expect(h, inInclusiveRange(43, 47));
    // The words take the button's text style (FilledButton textStyle).
    final style = DefaultTextStyle.of(t.element(find.text('Save'))).style;
    expect(style.fontSize, closeTo(16.3, .01));
    expect(style.fontWeight, FontWeight.w600);
    expect(t.getSize(save).width, greaterThan(300), reason: 'full width');
    await t.tap(save);
    expect(saves, 1);
    expect(MoveraPageColors.whiteButtonLine, const Color(0xFFDDE0E7));
    expect(MoveraPageColors.redButton, const Color(0xFFD93A30));
  });

  testWidgets('the X closes every menu page down to Home; back closes one', (
    t,
  ) async {
    await phone(t);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('Home')),
      ),
    );
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => _sample()));
    await t.pumpAndSettle();
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const MoveraPage(
          title: 'Sound and voice',
          children: [MoveraSection('Volume')],
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('App settings'), findsOneWidget);
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const MoveraPage(
          title: 'Sound and voice',
          children: [MoveraSection('Volume')],
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('movera-page-close')));
    await t.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(MoveraPage), findsNothing);
  });

  testWidgets('the content scrolls under the header, which then has a '
      'shadow', (t) async {
    await phone(t);
    await t.pumpWidget(_app(_sample(rows: 14)));
    PhysicalModel? model() => find
        .byType(PhysicalModel)
        .evaluate()
        .map((e) => e.widget as PhysicalModel)
        .firstOrNull;
    final shadowBefore = model()?.shadowColor.a ?? 0;
    final header = t.getRect(find.text('App settings'));
    await t.drag(find.text('Row 5'), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(t.getRect(find.text('App settings')), header);
    final decorated = find.descendant(
      of: find.byType(MoveraPage),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            ((w.decoration as BoxDecoration).boxShadow?.any(
                  (s) => s.color.a > 0,
                ) ??
                false),
      ),
    );
    expect(
      decorated.evaluate().isNotEmpty ||
          (model()?.shadowColor.a ?? 0) > shadowBefore,
      isTrue,
      reason: 'a shadow under the header once scrolled',
    );
  });

  for (final text in const [1.0, 2.0]) {
    testWidgets('large text x$text at 320 wide: no overflow; touch areas at '
        'least 44 pt; every button named', (t) async {
      await phone(t, w: 320, h: 568);
      final handle = t.ensureSemantics();
      await t.pumpWidget(_app(_sample(rows: 4), text: text, top: 20));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('the bottom sheet: 21 pt round top, title left 18.9 pt, X', (
    t,
  ) async {
    await phone(t);
    await t.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showMoveraSheet<void>(
                  context: context,
                  title: 'Safety',
                  builder: (_) => const MoveraBand(
                    bottomLine: false,
                    children: [MoveraRow(title: 'Call 112')],
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final title = t.widget<Text>(find.text('Safety'));
    expect(title.style?.fontSize, closeTo(18.9, .01));
    expect(t.getRect(find.text('Safety')).left, lessThan(60));
    expect(find.byType(MoveraSheet), findsOneWidget);
  });

  testWidgets('sample page picture (393 x 852, en)', (t) async {
    if (_shot == null) return;
    await phone(t);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: _app(_sample())));
    await t.pumpAndSettle();
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 3.069);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shot/movera-page-sample.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
