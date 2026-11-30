import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/presentation/driver/profile/delete_account.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:movera/presentation/driver/auth/reactivated_welcome.dart';

// Screenshots only (not committed): the unchanged driver "Radera mitt konto" screen and its confirm step, sv.
const _pop = '/tmp/claude-0/-home-user-Rules/d060db8a-999b-50ab-b1f5-d1356b0c784a/scratchpad/poppins';
final _out = Platform.environment['SHOT_OUT']!;

Future<void> _fonts() async {
  ByteData b(String p) => ByteData.sublistView(File(p).readAsBytesSync());
  for (final fam in ['Roboto', 'Poppins']) {
    final l = FontLoader(fam);
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      l.addFont(Future.value(b('$_pop/Poppins-$w.ttf')));
    }
    await l.load();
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
  testWidgets('shots', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => DriverLanguage.choose('sv'));
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final api = ApiClient(client: MockClient((_) async => http.Response('{}', 503)), baseUri: Uri.parse('https://api.test.movera.se'), tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'));
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(useMaterial3: true),
      home: DeleteAccountScreen(account: DriverAccountSession(repository: DriverAccountRepository(api)), onDeleted: (_) async {}),
    ));
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 50)); }
    await _shot(tester, '06-proposed-radera-mitt-konto-sv');
    await tester.tap(find.byKey(const ValueKey('delete-account-button')));
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 50)); }
    await _shot(tester, '07-proposed-confirm-sv');
  });
  testWidgets('welcome', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => DriverLanguage.choose('sv'));
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(useMaterial3: true),
      home: Scaffold(appBar: AppBar(title: const Text('Hem')), body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showReactivatedWelcome(c), child: const Text('go'))))),
    ));
    await tester.tap(find.text('go'));
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 50)); }
    await _shot(tester, '08-proposed-welcome-back-sv');
  });
}
