import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/safety/emergency_numbers.dart';
import 'package:movera/presentation/driver/home/components/driver_suspended_sheet.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';

/// "Call 112" on the Suspended sheet: the sheet covers Home's shield and
/// cannot be closed, so the same button is on it. Only the phone's dialer.
/// `SUSPENDED_SHOTS=dir` also writes the picture.
final String? _shots = Platform.environment['SUSPENDED_SHOTS'];

void main() {
  late List<String> dialed;
  var opens = true;

  setUp(() {
    dialed = [];
    opens = true;
  });
  tearDown(EmergencyNumbers.reset);

  Future<bool> dial(String number) async {
    dialed.add(number);
    return opens;
  }

  Finder sheet() => find.byKey(const ValueKey('driver-suspended-state'));
  Finder call([String number = '112']) => find.descendant(
    of: sheet(),
    matching: find.byKey(ValueKey('safety-call-$number')),
  );

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showDriverSuspendedSheet(context, dialNumber: dial),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(sheet(), findsOneWidget);
  }

  testWidgets('it stands above Contact support, as on the shield', (
    tester,
  ) async {
    await open(tester);
    expect(call(), findsOneWidget);
    expect(
      find.descendant(of: call(), matching: find.text(tr.safetyCall112)),
      findsOneWidget,
    );
    expect(
      tester.getBottomLeft(call()).dy,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey('driver-suspended-support')))
            .dy,
      ),
    );
    final button = tester.getSize(call());

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SafetyToolKits())),
    );
    await tester.pumpAndSettle();
    final shield = find.byKey(const ValueKey('safety-call-112'));
    expect(
      find.descendant(of: shield, matching: find.text(tr.safetyCall112)),
      findsOneWidget,
    );
    expect(tester.getSize(shield).height, button.height);
  });

  testWidgets('a tap opens the dialer; the sheet stays open', (tester) async {
    await open(tester);
    await tester.tap(call());
    await tester.pumpAndSettle();
    expect(dialed, ['112']);
    expect(sheet(), findsOneWidget);
    expect(find.text(tr.couldNotOpenDialerDial112), findsNothing);
    await tester.tap(call());
    await tester.pumpAndSettle();
    expect(dialed, ['112', '112']);
  });

  testWidgets("it dials the country's own emergency number", (tester) async {
    EmergencyNumbers.accept([
      {
        'kind': 'general',
        'number': '999',
        'label': {'en': 'Emergency', 'fr': 'Urgences', 'sv': 'Nödnummer'},
      },
      {
        'kind': 'police',
        'number': '101',
        'label': {'en': 'Police', 'fr': 'Police', 'sv': 'Polis'},
      },
    ]);
    await open(tester);
    expect(
      find.descendant(
        of: call('999'),
        matching: find.text(EmergencyNumbers.main.callText),
      ),
      findsOneWidget,
    );
    await tester.tap(call('999'));
    await tester.pumpAndSettle();
    expect(dialed, ['999']);
  });

  testWidgets('no dialer: it says to dial by hand', (tester) async {
    opens = false;
    await open(tester);
    await tester.tap(call());
    await tester.pumpAndSettle();
    expect(find.text(tr.couldNotOpenDialerDial112), findsOneWidget);
    expect(sheet(), findsOneWidget);
  });

  testWidgets('a small phone with large text: nothing overflows', (
    tester,
  ) async {
    opens = false;
    await open(tester, size: const Size(320, 480), text: 1.6);
    await tester.ensureVisible(call());
    await tester.pumpAndSettle();
    await tester.tap(call());
    await tester.pumpAndSettle();
    expect(dialed, ['112']);
    final logOut = find.byKey(const ValueKey('driver-suspended-sign-out'));
    await tester.ensureVisible(logOut);
    await tester.pumpAndSettle();
    expect(logOut.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picture (SUSPENDED_SHOTS)', (tester) async {
    final dir = _shots;
    if (dir == null) return;
    await tester.runAsync(() async {
      final fonts =
          '${Platform.environment['FLUTTER_ROOT']}'
          '/bin/cache/artifacts/material_fonts';
      final roboto = FontLoader('Roboto');
      for (final style in ['Regular', 'Medium', 'Bold', 'Black']) {
        final bytes = File('$fonts/Roboto-$style.ttf').readAsBytesSync();
        roboto.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await roboto.load();
      final icons = File('$fonts/MaterialIcons-Regular.otf').readAsBytesSync();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(icons)))).load();
    });
    await open(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    final shot = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    await tester.runAsync(() async {
      final image = await shot.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$dir/suspended-call-112.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
