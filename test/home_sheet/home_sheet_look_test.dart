// Owner 2026-12-23 (point 320): the Home sheet's approved look. One white
// head, a grey body, white cards, one row per message with an icon, a name,
// a status line and a blue button; the new driver's list is the same sheet.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/content/driver_content.dart';
import 'package:movera/core/content/driver_content_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminder_rows.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/presentation/driver/home/components/driver_suspended_sheet.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/presentation/driver/home/components/important_reminders.dart';
import 'package:movera/widgets/movera_radar_orb.dart';

import '_home.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Finder _asset(String asset) => find.byWidgetPredicate(
  (w) =>
      w is SvgPicture &&
      w.bytesLoader is SvgAssetLoader &&
      (w.bytesLoader as SvgAssetLoader).assetName == asset,
);

class _AdminTexts extends DriverContentStore {
  @override
  List<DriverContentItem> get home => [
    for (final (slot, title, text) in [
      ('driver-home', 'Ny taxizon vid stationen', 'Kör in från östra sidan.'),
      ('driver-event', 'Konsert i kväll', 'Många resor väntas efter 22.00.'),
    ])
      DriverContentItem(
        slot: slot,
        version: 1,
        title: title,
        text: {'sv': text},
      ),
  ];
}

/// One of the bottom bar's four pictures (owner 26 Dec).
Finder _picture(String asset) => find.byWidgetPredicate(
  (w) =>
      w is Image &&
      w.image is AssetImage &&
      (w.image as AssetImage).assetName == asset,
);

void main() {
  testWidgets('one reminder: the head, the cards, the full-width button', (
    tester,
  ) async {
    await pumpHome(tester, reminders: email);
    await open(tester);
    await shot(tester, '01-open-one-reminder');
    // The arrow and "Idag" share one line.
    expect(
      tester.getCenter(_key('home-sheet-close')).dy,
      closeTo(tester.getCenter(_key('home-sheet-today')).dy, 1),
    );
    final button = tester.getRect(find.byType(HomeSheetButton));
    final card = tester.getRect(_key('home-reminders'));
    // whome5: 361.4 x 43 pt, 15.6 pt from each edge (1206 px / 3.069).
    expect(button.width, closeTo(card.width - 2 * 15.6, 0.5));
    expect(button.height, closeTo(43, 0.5));
    // The whole sentence, and the values at the right edge.
    // As whome5: the first sentence is the name, the rest stands under it
    // without its full stop; a screen reader still hears the whole text.
    final sentence = tr.remEmailNotVerified;
    final cut = sentence.indexOf('. ');
    expect(find.text(sentence.substring(0, cut)), findsOneWidget);
    expect(
      find.text(sentence.substring(cut + 2, sentence.length - 1)),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(RegExp.escape(sentence))),
      findsWidgets,
    );
    for (final value in [tr.paused, tr.noneYet]) {
      expect(tester.getRect(find.text(value)).right, greaterThan(300));
    }
    // whome5: envelope (the e-mail reminder), stopwatch, medal, receipt.
    // T18 (owner 27 Dec): the four bottom icons left the flat bar.
    for (final asset in [
      AppAssets.homeBoldMail,
      AppAssets.homeBoldWatch,
      AppAssets.homeBoldMedal,
      AppAssets.homeBoldReceipt,
    ]) {
      expect(_asset(asset), findsOneWidget, reason: asset);
    }
    for (final asset in [
      AppAssets.homeDockRoute,
      AppAssets.homeDockCard,
      AppAssets.homeDockChat,
      AppAssets.homeDockCalendar,
    ]) {
      expect(_picture(asset), findsNothing, reason: asset);
    }
    // No white ring under the button any more; the bar is flat.
    expect(_key('dock-radar-ring'), findsNothing);
    expect(_key('home-flat-bar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('closed: no ring and no shadow over the dock', (tester) async {
    await pumpHome(tester);
    await shot(tester, '05-closed');
    expect(_key('dock-radar-ring'), findsNothing);
    expect(_key('dock-open-shadow'), findsNothing);
    expect(_key('home-bar-keypad-icon'), findsOneWidget);
    await close(tester);
  });

  testWidgets('no reminder, several, large text, small phone', (tester) async {
    await pumpHome(tester);
    await open(tester);
    await shot(tester, '03-open-no-reminder');
    expect(_key('home-reminders'), findsNothing);
    expect(tester.takeException(), isNull);
    await close(tester);

    await pumpHome(
      tester,
      reminders: [...newDriver.sublist(1, 3), ...email, newDriver.last],
    );
    await open(tester);
    await shot(tester, '02-open-several-reminders');
    // Each keeps its own small button.
    expect(find.byType(HomeSheetButton), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    await close(tester);

    for (final (name, language, size, text) in [
      ('04-open-large-text-200', 'sv', iPhone, 2.0),
      ('06-open-small-phone', 'fr', smallPhone, 1.0),
      ('06-open-small-phone-200', 'fr', smallPhone, 2.0),
    ]) {
      await pumpHome(
        tester,
        reminders: email,
        language: language,
        size: size,
        text: text,
      );
      await open(tester);
      await shot(tester, name);
      expect(tester.takeException(), isNull, reason: name);
      await close(tester);
    }
  });

  testWidgets('the new driver: the same sheet, Documents and My fleet as rows, '
      'the button at the bottom', (tester) async {
    await pumpHome(tester, reminders: newDriver, hold: true);
    final orb = tester.getRect(find.byType(HomeGoButton));
    // At rest, a little open: the first line stands above the radar.
    expect(
      tester.getRect(_key('hold-being-checked')).bottom,
      lessThan(orb.top),
    );
    await shot(tester, '11-new-driver-resting');
    await open(tester);
    expect(panel(tester).panelPosition, greaterThan(0.99));
    await shot(tester, '10-new-driver-sv');
    expect(tester.getRect(find.byType(HomeGoButton)), orb);
    // T18: the hold keeps its word on the blue button (not "Go").
    expect(
      tester.widget<HomeGoButton>(find.byType(HomeGoButton)).face,
      isA<HomeGoStatus>(),
    );
    expect(find.text(tr.holdBeingChecked), findsOneWidget);
    expect(find.text(tr.swDocumentStatusMissing), findsNWidgets(3));
    expect(find.text(tr.homeRowNotApproved), findsOneWidget);
    expect(find.text(tr.homeRowMoveraChecks), findsOneWidget);
    for (final key in ['hold-documents', 'hold-fleet']) {
      expect(tester.widget<HomeSheetRow>(_key(key)).onTap, isNotNull);
    }
    // No red sheet any more.
    expect(
      find.byWidgetPredicate(
        (w) => w is PhysicalShape && w.color == MoveraRadarOrb.holdSheet,
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await close(tester);

    for (final (name, language, size, text) in [
      ('12-new-driver-fr', 'fr', iPhone, 1.0),
      ('13-new-driver-en', 'en', iPhone, 1.0),
      ('14-new-driver-large-text-200', 'sv', iPhone, 2.0),
      ('15-new-driver-small-phone', 'sv', smallPhone, 1.0),
      ('16-new-driver-small-phone-fr', 'fr', smallPhone, 1.0),
    ]) {
      await pumpHome(
        tester,
        reminders: newDriver,
        hold: true,
        invitations: size == smallPhone ? 2 : 0,
        language: language,
        size: size,
        text: text,
      );
      await open(tester);
      await shot(tester, name);
      expect(tester.takeException(), isNull, reason: name);
      await close(tester);
    }
  });

  for (final language in ['sv', 'en', 'fr']) {
    testWidgets('$language: every kind of message is a row with an icon, a '
        'name, a status and its own colour', (tester) async {
      DriverAppTexts.language = language;
      addTearDown(() => DriverAppTexts.language = 'en');
      final list = DriverReminderList.fromJson({'items': everyKind});
      final store = DriverRemindersStore()..replace(list);
      final fixed = <String>[];
      Future<void> pump(double width, double text) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 2600);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(text)),
              child: child!,
            ),
            home: Scaffold(
              backgroundColor: MoveraTokens.light.surface,
              body: SingleChildScrollView(
                child: ImportantRemindersBox(
                  store: store,
                  carName: (_) => 'ABC 123',
                  onFix: (item) => fixed.add(item.kind),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$width $text');
      }

      final semantics = tester.ensureSemantics();
      for (final (width, text) in [(320.0, 2.0), (320.0, 1.0), (393.0, 1.0)]) {
        await pump(width, text);
      }
      expect(find.byType(HomeSheetRow), findsNWidgets(everyKind.length));
      for (final (i, item) in list.items.indexed) {
        final row = tester.widget<HomeSheetRow>(
          find.descendant(
            of: _key('home-reminder-$i'),
            matching: find.byType(HomeSheetRow),
          ),
        );
        final words = reminderWords(
          item,
          nameOf: (type) => type,
          carName: (_) => 'ABC 123',
        );
        expect(row.name, isNotEmpty, reason: item.kind);
        expect(row.status, isNotEmpty, reason: item.kind);
        expect(row.button != null, item.fix != null && words.action != null);
        expect(row.buttons, hasLength(item.actions.length));
        expect(row.statusColor, switch (item.level) {
          _ when item.kind == 'account_not_active' =>
            MoveraTokens.light.textSecond,
          ReminderLevel.blocksOnline => ImportantRemindersBox.red,
          ReminderLevel.dueSoon => ImportantRemindersBox.orange,
          ReminderLevel.waiting => MoveraTokens.light.textSecond,
        }, reason: item.kind);
        // A screen reader still hears the whole sentence.
        if (item.documentType == null) {
          expect(row.spoken, contains(words.title), reason: item.kind);
          expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(words.title))),
            findsWidgets,
            reason: item.kind,
          );
        }
      }
      semantics.dispose();
      // The first row's own tap still opens its fix.
      await tester.tap(_key('home-reminder-0'));
      expect(fixed, ['document_needed']);
    });
  }

  test('a kind this app does not know keeps a name, a status and an icon', () {
    DriverAppTexts.language = 'en';
    for (final level in ReminderLevel.values) {
      final item = DriverReminder(kind: 'a_kind_from_tomorrow', level: level);
      String nameOf(String type) => type;
      final row = reminderRowWords(
        item,
        words: reminderWords(item, nameOf: nameOf),
        nameOf: nameOf,
      );
      expect(row.name, 'Reminder');
      expect(
        row.status,
        level == ReminderLevel.waiting ? 'Waiting for Movera' : 'Needs action',
      );
      expect(ImportantRemindersBox.iconOf(item), AppAssets.homeBoldBell);
    }
  });

  testWidgets('online, the open sheet: OFF and a stop hand (T18)', (
    tester,
  ) async {
    final session = await pumpHome(tester, reminders: email);
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 5);
    await open(tester);
    await shot(tester, '07-open-online');
    expect(_key('home-go-hand'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('waiting for the fleet, invitations and the admin texts are '
      'rows too', (tester) async {
    final before = DriverContentStore.instance;
    DriverContentStore.instance = _AdminTexts();
    addTearDown(() => DriverContentStore.instance = before);
    await pumpHome(
      tester,
      reminders: everyKind.where((r) => r['kind'] == 'no_fleet').toList(),
      hold: true,
      awaitsFleet: true,
      invitations: 2,
    );
    await open(tester);
    await shot(tester, '17-waiting-for-fleet');
    expect(
      find.ancestor(
        of: _key('hold-awaiting-fleet'),
        matching: find.byType(HomeSheetRow),
      ),
      findsOneWidget,
    );
    // Alone, the reminder says its whole sentence with two full buttons.
    expect(find.text(tr.remNoFleet), findsWidgets);
    expect(find.byType(HomeSheetButton), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await close(tester);

    await pumpHome(tester);
    await open(tester);
    await shot(tester, '18-admin-texts');
    for (final slot in ['driver-home', 'driver-event']) {
      expect(
        find.descendant(
          of: _key('content-card-$slot'),
          matching: find.byType(HomeSheetRow),
        ),
        findsOneWidget,
      );
    }
    await close(tester);
  });

  testWidgets('the paused account: the same card, with 112', (tester) async {
    final session = await pumpHome(tester);
    unawaited(
      showDriverSuspendedSheet(
        tester.element(_key('home-sheet-today')),
        session: session..suspend(),
      ),
    );
    await frames(tester, 6);
    await shot(tester, '19-account-paused');
    expect(_key('driver-suspended-state'), findsOneWidget);
    expect(_key('safety-call-112').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('pictures: every kind on the Home sheet', (tester) async {
    // Three phones long, so every row is on one picture.
    for (final language in ['sv', 'fr']) {
      await pumpHome(
        tester,
        reminders: everyKind,
        hold: true,
        language: language,
        size: const Size(393, 2300),
      );
      await open(tester);
      await shot(tester, '20-every-kind-$language');
      expect(find.byType(HomeSheetRow), findsNWidgets(everyKind.length + 2));
      expect(tester.takeException(), isNull);
      await close(tester);
    }
  });
}
