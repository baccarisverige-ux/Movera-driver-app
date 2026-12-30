import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// The new design's page tests (SPEC-BUILD.md rule 6): a page in 393 x 852
/// (the approved pictures' size), English, with the app's Inter and the
/// Material icons, and its picture when DESIGN_SHOTS is set to a folder
/// (never in CI). Not a test.
final String? designShots = Platform.environment['DESIGN_SHOTS'];

bool _fonts = false;

Future<void> loadDesignFonts() async {
  if (_fonts) return;
  _fonts = true;
  Future<ByteData> bytes(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());
  final inter = FontLoader('Inter');
  for (final w in ['400', '500', '600']) {
    inter.addFont(bytes('assets/fonts/inter/Inter-$w.ttf'));
  }
  await inter.load();
  final root = File(
    Platform.resolvedExecutable,
  ).parent.parent.parent.parent.parent.parent.path;
  await (FontLoader('MaterialIcons')..addFont(
        bytes(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      ))
      .load();
}

/// Dark mode G7: test/dark_mode runs these design tests again in
/// [ThemeMode.dark] (and light) and checks every [designShot] moment with
/// [designShotCheck]. Light and unchecked otherwise: the design tests are
/// unchanged.
ThemeMode? designThemeMode;
Future<void> Function(WidgetTester t, GlobalKey key, String name)?
designShotCheck;

/// Pumps [page] as on the approved picture's phone (status bar 59 pt).
Future<GlobalKey> pumpDesignPage(WidgetTester t, Widget page) async {
  t.view.physicalSize = const Size(393, 852);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final key = GlobalKey();
  await t.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: designThemeMode == null ? null : moveraLightTheme(),
        darkTheme: designThemeMode == null ? null : moveraDarkTheme(),
        themeMode: designThemeMode ?? ThemeMode.system,
        // Above the navigator, so sheets see the phone's edges too.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 59, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 59, bottom: 34),
          ),
          child: child!,
        ),
        home: page,
      ),
    ),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  return key;
}

/// Writes the picture of what [key] shows, at the approved pictures' 1206 px.
Future<void> designShot(WidgetTester t, GlobalKey key, String name) async {
  await designShotCheck?.call(t, key, name);
  final dir = designShots;
  if (dir == null) return;
  final render =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await render.toImage(pixelRatio: 3.069);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// T17 (owner approved): the smiling blue car is shown on no driver screen.
/// The files stay in assets/; no widget may draw them.
const carMascotAssets = {
  'assets/images/wallet_car.svg',
  'assets/icons/driving_logs_car.svg',
  'assets/icons/support_car.svg',
};

void expectNoCarMascot(WidgetTester t) {
  final cars = t
      .widgetList<SvgPicture>(find.byType(SvgPicture))
      .map((w) => w.bytesLoader)
      .whereType<SvgAssetLoader>()
      .map((l) => l.assetName)
      .where(carMascotAssets.contains)
      .toList();
  expect(cars, isEmpty, reason: 'the car mascot is shown: $cars');
}
