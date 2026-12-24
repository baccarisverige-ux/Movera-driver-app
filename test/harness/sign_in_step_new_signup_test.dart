// The phone runs' sign-in step (integration_test/staging/driver_steps.dart)
// on the sign-up page of v0.18.166: Test Lab run of 2026-12-24 said "code
// not taken" while the app had opened that page for a driver who was not
// active on the test server.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/signup/signup_entry.dart';

import '../../integration_test/staging/driver_steps.dart';
import '../signup_v2/signup_fake.dart';

void main() {
  testWidgets('the sign-up page is named, not "code not taken"', (
    tester,
  ) async {
    final flow = fakeFlow(FakeSignupServer(), phone: '+33612345678');
    await pumpScreen(
      tester,
      SignupEntry(
        account: flow.account,
        phone: '+33612345678',
        onHome: (_) {},
        flow: flow,
      ),
    );
    expect(onSignUpPage(), isTrue);
    expect(
      await signIn(tester, phone: '+33612345678', code: '0000'),
      contains('sign-up page'),
    );
  });
}
