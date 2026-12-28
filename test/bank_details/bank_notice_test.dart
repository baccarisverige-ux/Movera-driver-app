import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/presentation/driver/documents/document_line.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_form.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';

import '../notifications/notice_fake_server.dart';
import 'bank_fake_server.dart';

/// "Bank approved" and "bank refused" (contract `driverBankDetails`): a tap
/// opens My bank and nothing says why a bank was refused.
void main() {
  tearDown(() => bankZone({'mode': 'stripe'}));

  for (final kind in const ['bank_approved', 'bank_refused']) {
    for (final group in const <String?>['account', 'money', null]) {
      testWidgets('$kind (group $group): a tap opens My bank, no reason is '
          'shown', (t) async {
        final server = FakeNoticeServer()
          ..rows.add(
            FakeNoticeServer.row(
              'n1',
              kind: kind,
              group: group,
              title: 'About your bank',
              data: {'note': 'SECRET WHY', 'reason': 'SECRET WHY'},
            ),
          );
        await hostScreen(
          t,
          ServerNotificationsScreen(account: server.session()),
        );
        expect(find.text('About your bank'), findsOneWidget);
        expect(shownTexts(t).join('\n'), isNot(contains('SECRET')));
        await t.tap(find.text('About your bank'));
        await t.pumpAndSettle();
        expect(find.byType(MyBank), findsOneWidget);
      });
    }
  }

  testWidgets('the link movera-driver://bank opens My bank', (t) async {
    final server = FakeNoticeServer()
      ..rows.add({
        ...FakeNoticeServer.row('n1', kind: 'something_new', group: 'money'),
        'title': 'About your bank',
        'deepLink': 'movera-driver://bank',
      });
    await hostScreen(t, ServerNotificationsScreen(account: server.session()));
    await t.tap(find.text('About your bank'));
    await t.pumpAndSettle();
    expect(find.byType(MyBank), findsOneWidget);
  });

  test('the notices say the name of the page and the word of the pill, nothing '
      'else', () {
    final contract =
        jsonDecode(File('contracts/contract.json').readAsStringSync()) as Map;
    final texts =
        ((contract['driverBankDetails'] as Map)['review'] as Map)['noticeTexts']
            as Map;
    addTearDown(() => DriverAppTexts.language = 'en');
    for (final language in const ['sv', 'fr', 'en']) {
      DriverAppTexts.language = language;
      for (final (kind, word) in [
        ('bank_approved', tr.swDocumentStatusApproved),
        ('bank_refused', tr.swDocumentStatusRejected),
      ]) {
        final text = texts[kind] as Map;
        expect((text['title'] as Map)[language], tr.myBank);
        expect((text['body'] as Map)[language], word);
      }
    }
  });

  // The Documents page and the reminders are not changed: the server sends no
  // note for a bank statement, and then no reason stands there.
  test(
    'a refused bank statement without a note: no reason in the reminder',
    () {
      final words = reminderWords(
        DriverReminder.fromJson({
          'kind': 'document_rejected',
          'level': 'blocking',
          'scope': 'driver',
          'documentType': 'bank_statement',
          'status': 'rejected',
        }),
        nameOf: (_) => 'Bank statement',
      );
      expect(words.detail, isNull);
    },
  );

  testWidgets('a refused bank statement without a note: no reason line in '
      'Documents', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Material(
          child: DocumentLine(
            type: 'bank_statement',
            title: 'Bank statement',
            status: 'rejected',
          ),
        ),
      ),
    );
    expect(shownTexts(t), ['Bank statement', tr.swDocumentStatusRejected]);
  });

  group('the IBAN in groups of four', () {
    TextEditingValue type(String text, int at) =>
        const IbanGroups().formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: at),
          ),
        );

    test('capitals and groups, the cursor at the end', () {
      final v = type('se4550000', 9);
      expect(v.text, 'SE45 5000 0');
      expect(v.selection.end, 11);
    });

    test('a sign typed in the middle: the cursor stays behind it', () {
      // "SE4|5 5000" with an X typed behind the 4.
      final v = type('SE4X5 5000', 4);
      expect(v.text, 'SE4X 5500 0');
      expect(v.selection.end, 4);
    });

    test('empty stays empty', () {
      expect(type('', 0).text, '');
      expect(type('  ', 2).selection.end, 0);
    });
  });
}
