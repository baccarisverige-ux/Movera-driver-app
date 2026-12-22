import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/session/driver_session_controller.dart';

/// Job 19: the account as the server last sent it decides the Suspended
/// state. `accountStatus: suspended` starts it (after the ride, when one is
/// going), any other status ends it. Every read of the account counts, also
/// the one every 60 s; a failed or unanswered read changes nothing, nor does
/// signing out (the session is reset there).
void followAccountStatus(
  DriverAccountSession account,
  DriverSessionController session,
) => account.addListener(() {
  final status = account.account?.accountStatus;
  if (status == null) return;
  status == 'suspended' ? session.suspend() : session.reinstate();
});
