import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract 0.18.185 (job 0.18.180, owner "Write nothing only keep it on
/// cant turn it off"): pay in car (Kontantresor) is always on; Ride
/// preferences shows it as a locked row with the existing text only.
class _Settings extends SettingsRepository {
  final saves = <String>[];
  @override
  Future<Map<String, dynamic>> read(String section) async => {};
  @override
  Future<void> save(String section, Map<String, dynamic> values) async =>
      saves.add(section);
}

final _lock = find.byWidgetPredicate(
  (w) => w is MoveraPageIcon && w.icon == MoveraIcon.lockKeyhole,
);

const _row = ValueKey<String>('preferences-cash-locked');

Future<_Settings> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final settings = _Settings();
  await tester.pumpWidget(MaterialApp(home: Preferences(repository: settings)));
  await tester.pumpAndSettle();
  return settings;
}

/// "{n} av {m} aktiva": the ride types only, the cash row never counts.
(int, int) _count(WidgetTester tester) {
  final line = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .firstWhere((t) => RegExp(r'^\d+ av \d+ aktiva$').hasMatch(t));
  final n = RegExp(r'\d+').allMatches(line).map((m) => int.parse(m[0]!));
  return (n.first, n.last);
}

/// Every visible ride type (the boxes), not the cash row.
int get _n =>
    find.byKey(const ValueKey<String>('ride-type-box-on')).evaluate().length;

/// `CASH_OUT=dir` also writes the screenshots (393x852 at 2x, Poppins).
const _pop =
    '/tmp/claude-0/-home-user-Rules/d060db8a-999b-50ab-b1f5-d1356b0c784a/scratchpad/poppins';
final _out = Platform.environment['CASH_OUT'] ?? '';

Future<void> _fonts() async {
  if (_out.isEmpty) return;
  ByteData b(String p) => ByteData.sublistView(File(p).readAsBytesSync());
  for (final fam in ['Roboto', 'Poppins']) {
    final l = FontLoader(fam);
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      l.addFont(Future.value(b('$_pop/Poppins-$w.ttf')));
    }
    await l.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (root != null && icons.existsSync()) {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future.value(b(icons.path)))).load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final img = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(_fonts);
  tearDown(() => DriverAppTexts.language = 'en');

  for (final (lang, title) in const [
    ('sv', 'Kontantresor'),
    ('fr', 'Courses réglées en espèces'),
    ('en', 'Cash rides'),
  ]) {
    testWidgets('$lang: the locked row shows only the existing title', (
      tester,
    ) async {
      DriverAppTexts.language = lang;
      await _open(tester);
      final row = find.byKey(_row);
      expect(row, findsOneWidget);
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: row, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .toList();
      expect(texts, [title], reason: 'no new text (owner "Write nothing")');
      expect(find.descendant(of: row, matching: _lock), findsOneWidget);
      if (lang == 'sv') expect(_count(tester), (_n, _n), reason: 'all on');
    });
  }

  testWidgets('a tap changes nothing; read as checked and not enabled', (
    tester,
  ) async {
    DriverAppTexts.language = 'sv';
    final semantics = tester.ensureSemantics();
    final settings = await _open(tester);
    await tester.tap(find.byKey(_row));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(DriverOfferPreferences.acceptsCash.value, isTrue);
    expect(settings.saves, isEmpty);
    expect(_count(tester), (_n, _n), reason: 'cash not counted, all on');
    final node = tester.getSemantics(find.byKey(_row));
    expect(node.label, contains('Kontantresor'));
    expect(
      node,
      matchesSemantics(
        label: 'Kontantresor',
        hasCheckedState: true,
        isChecked: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    semantics.dispose();
  });

  for (final lang in const ['sv', 'fr', 'en']) {
    testWidgets('screenshot $lang', (tester) async {
      if (_out.isEmpty) return;
      DriverAppTexts.language = lang;
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.light(useMaterial3: true),
          home: Preferences(repository: _Settings()),
        ),
      );
      await tester.pumpAndSettle();
      await _shot(tester, 'cash-locked-$lang');
    });
  }
}
