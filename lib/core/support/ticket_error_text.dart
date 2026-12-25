import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// FIX JOB 7 (contract v0.18.30, `contract.json#smallFixes.ticketReasons`):
/// the server names why a new ticket was refused. An empty or too long
/// subject / message (`invalid_ticket_body`) asks for a message; anything
/// else (including `invalid_ticket_category`, which the app's own topic list
/// never sends) stays "Could not send. Try again.". Existing texts only: the
/// l10n files are over the rule-25 size limit.
String ticketErrorText(Object error, AppLocalizations strings) {
  if (error is ApiError && error.reason == 'invalid_ticket_body') {
    return strings.enterMessage;
  }
  if (tripNotTaken(error)) return strings.supportTripNotYours;
  if (topicClosed(error)) return strings.supportTopicClosed;
  return strings.supportSendFailed;
}

/// `404 trip_not_found`: the trip is not his on the server (it was given to
/// another driver). His message is then sent without it.
bool tripNotTaken(Object error) =>
    error is ApiError && error.reason == 'trip_not_found';

/// `400 topic_off`: Movera switched the topic off for this ticket's country.
/// The same topic is refused every time, so another one must be chosen.
bool topicClosed(Object error) =>
    error is ApiError && error.reason == 'topic_off';
