// A conversation that does not load has the button Support's list has.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_chat_fixture.dart';

void main() {
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk();
  });
  tearDown(() => DriverAppTexts.language = 'en');

  for (final lang in ['sv', 'fr', 'en']) {
    for (final offline in [false, true]) {
      testWidgets('$lang, ${offline ? 'no connection' : 'no answer'}: the '
          'button reads it again', (t) async {
        DriverAppTexts.language = lang;
        offline ? desk.offline = true : desk.down = true;
        await openChat(t, desk);
        final button = find.widgetWithText(
          MoveraTextButton,
          offline ? tr.authErrOffline : tr.supportCouldNotLoadRetry,
        );
        expect(button, findsOneWidget);
        // Still nothing: the button stays.
        await t.tap(button);
        await t.pumpAndSettle();
        expect(button, findsOneWidget);
        desk
          ..offline = false
          ..down = false;
        await t.tap(button);
        await t.pumpAndSettle();
        expect(button, findsNothing);
        expect(find.text('Hello'), findsOneWidget);
        expect(replyBox, findsOneWidget);
      });
    }
  }
}
