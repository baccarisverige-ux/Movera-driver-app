import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/home/components/important_reminders.dart';
import 'package:movera/presentation/driver/home/reminder_fix_page.dart';
import 'package:movera/presentation/driver/identity/identity_pictures.dart';
import 'package:movera/presentation/driver/identity/identity_style.dart';

import '../onboarding/g2_fixtures.dart';

/// Job 33, OFF: with the server's switch off, or an older server, everything
/// is as today. Only the line `info_session_needed` (contract v0.18.237), or
/// a rejection that points at the scan, opens the new screens.
Map<String, Object?> _line(String kind, String status, String target) => {
  'kind': kind,
  'level': kind == 'info_session_waiting' ? 'waiting' : 'blocks_online',
  'scope': 'driver',
  'documentType': 'info_session',
  'status': status,
  'fix': {'target': target, 'documentType': 'info_session'},
};

final _needed = _line('info_session_needed', 'needed', 'info_session');
final _waiting = _line(
  'info_session_waiting',
  'waiting_for_movera',
  'info_session',
);

/// Stand-in: `DriverReminder.kind` info_session_checking, a scan that waits
/// for Movera. It has no fix. The word comes with the next contract copy.
final _checking = {
  'kind': 'info_session_checking',
  'level': 'waiting',
  'scope': 'driver',
  'documentType': 'info_session',
  'status': 'waiting_for_movera',
};
final _rejectedNew = _line('document_rejected', 'rejected', 'info_session');
final _rejectedToday = _line('document_rejected', 'rejected', 'document');

void main() {
  setUpAll(loadDeferredScreens);
  tearDown(DriverRemindersStore.instance.clear);

  FakeServer server(List<Object?> lines) => FakeServer({
    'GET ${DriverAccountRepository.profilePath}': (_) async =>
        jsonResponse(200, {
          ...profileJson(status: 'on_hold'),
          'requiredDocuments': ['info_session'],
        }),
    for (final path in [
      DriverAccountRepository.documentsPath,
      DriverAccountRepository.vehiclesPath,
    ])
      'GET $path': (_) async => jsonResponse(200, {'items': <Object>[]}),
    'GET ${DriverAccountRepository.onboardingSettingsPath}': (_) async =>
        jsonResponse(200, settingsJson('SE')),
    'GET ${DriverAccountRepository.remindersPath}': (_) async =>
        jsonResponse(200, {'blocksOnline': 1, 'items': lines}),
  });

  Finder story() => find.byKey(const ValueKey('identity-story'));
  Finder today() => find.byKey(const ValueKey('info-session'));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (name, line, scan) in [
    ('the scan is needed', _needed, true),
    ('rejected, a new scan', _rejectedNew, true),
    ('switch off, older server, or a scan that waits', _waiting, false),
  ]) {
    testWidgets('Home: $name', (tester) async {
      phone(tester);
      final session = server(const []).session();
      final list = DriverReminderList.fromJson({
        'blocksOnline': 1,
        'items': [line],
      });
      final reminder = list.items.single;
      await tester.pumpWidget(
        MaterialApp(home: reminderFixPage(session, reminder, reminder.fix!)),
      );
      await settle(tester);
      expect(story(), scan ? findsOneWidget : findsNothing);
      expect(today(), scan ? findsNothing : findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Documents: $name', (tester) async {
      phone(tester);
      DriverRemindersStore.instance.replace(
        DriverReminderList.fromJson({
          'blocksOnline': 1,
          'items': [line],
        }),
      );
      final session = server([line]).session();
      await session.refresh();
      await tester.pumpWidget(
        MaterialApp(home: LiveDocumentsScreen(account: session)),
      );
      await settle(tester);
      expect(
        find.text(tr.swDocumentStatusNeeded),
        scan ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(tr.swDocumentStatusWaitingForMovera),
        scan ? findsNothing : findsOneWidget,
      );
      expect(find.text(tr.infoHowToBook), scan ? findsNothing : findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('doc-row-drv_1-info_session')),
      );
      await settle(tester);
      expect(story(), scan ? findsOneWidget : findsNothing);
      expect(today(), scan ? findsNothing : findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Documents after a scan: done, never how to book', (
    tester,
  ) async {
    phone(tester);
    DriverRemindersStore.instance.replace(
      DriverReminderList.fromJson({
        'items': [_checking],
      }),
    );
    final session = server([_checking]).session();
    await session.refresh();
    await tester.pumpWidget(
      MaterialApp(home: LiveDocumentsScreen(account: session)),
    );
    await settle(tester);
    expect(find.text(tr.swDocumentStatusWaitingForMovera), findsOneWidget);
    expect(find.text('Your virtual session is done'), findsOneWidget);
    expect(find.text(tr.infoHowToBook), findsNothing);
    await tester.tap(find.byKey(const ValueKey('doc-row-drv_1-info_session')));
    await settle(tester);
    expect(story(), findsNothing);
    expect(today(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  test('Home after a scan: done and waiting, no button', () {
    final reminder = DriverReminderList.fromJson({
      'items': [_checking],
    }).items.single;
    final words = reminderWords(reminder, nameOf: (type) => type);
    expect(words.title, 'Your virtual session is done');
    expect(words.detail, tr.swDocumentStatusWaitingForMovera);
    expect(words.action, isNull);
    expect(reminder.fix, isNull);
  });

  testWidgets('the thin letters are not in the start of the app', (
    tester,
  ) async {
    final fonts = jsonDecode(
      await tester.runAsync(() => rootBundle.loadString('FontManifest.json')) ??
          '',
    ).toString();
    expect(fonts, contains('Urbanist-500'));
    expect(fonts, isNot(contains('Urbanist-300')));
    expect(fonts, isNot(contains('Urbanist-400')));
    for (final weight in ['300', '400']) {
      final font = await tester.runAsync(
        () => rootBundle.load('assets/fonts/urbanist/Urbanist-$weight.ttf'),
      );
      expect(font!.lengthInBytes, greaterThan(20000));
    }
    expect(IdentityStyle.title().fontFamily, IdentityFonts.regular);
    expect(IdentityStyle.text().fontFamily, IdentityFonts.light);
    expect(IdentityFonts.loaded, isTrue);
  });

  testWidgets("today's rejection still opens today's page", (tester) async {
    phone(tester);
    final session = server(const []).session();
    final reminder = DriverReminderList.fromJson({
      'items': [_rejectedToday],
    }).items.single;
    await tester.pumpWidget(
      MaterialApp(home: reminderFixPage(session, reminder, reminder.fix!)),
    );
    await settle(tester);
    expect(story(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Home line: Needed, with Start', (tester) async {
    phone(tester);
    final store = DriverRemindersStore()
      ..replace(
        DriverReminderList.fromJson({
          'blocksOnline': 1,
          'items': [_needed],
        }),
      );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              ImportantRemindersBox(store: store, owner: false, onFix: (_) {}),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
    if (find.text('Start').evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('home-reminders-toggle')));
      await settle(tester);
    }
    expect(find.text('Start'), findsOneWidget);
    expect(find.text(tr.swDocumentStatusNeeded), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  group('photos: a change of files only', () {
    const names = 'assets/images/identity_';
    test('today there are none: the drawings', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(await identityPhotos(), isEmpty);
    });
    test(
      'five files take the place of the drawings, a sixth its own',
      () async {
        final five = [for (var i = 1; i < 6; i++) '$names$i.webp'];
        expect(await identityPhotos(_Assets(five)), {
          for (var i = 0; i < 5; i++) i: '$names${i + 1}.webp',
        });
        final six = await identityPhotos(_Assets([...five, '${names}6.jpg']));
        expect(six[5], '${names}6.jpg');
      },
    );
    test('while one is missing, no mix of photos and drawings', () async {
      expect(await identityPhotos(_Assets(['${names}1.webp'])), isEmpty);
    });
  });
}

class _Assets extends CachingAssetBundle {
  _Assets(this.names);
  final List<String> names;

  @override
  Future<ByteData> load(String key) async {
    final manifest = {
      for (final name in names)
        name: [
          {'asset': name},
        ],
    };
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(manifest)!;
    }
    // The web's form of the same manifest.
    final bin = const StandardMessageCodec().encodeMessage(manifest)!;
    return ByteData.sublistView(
      utf8.encode(jsonEncode(base64.encode(Uint8List.sublistView(bin)))),
    );
  }
}
