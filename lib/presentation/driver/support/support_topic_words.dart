import 'package:movera/core/l10n/driver_l10n.dart';

/// A topic code (contract.json#support.categories) or an older saved
/// category (kept in English) in the driver's language.
String supportCategoryLabel(String category, [AppLocalizations? words]) =>
    _label(category, words ?? tr);

String _label(String category, AppLocalizations tr) => switch (category) {
  'ride_dispute' => tr.supportTopicRideDispute,
  'help' => tr.supportTopicHelp,
  'lost_item' => tr.supportTopicLostItem,
  'payment' => tr.supportTopicPayment,
  'account' => tr.supportTopicAccount,
  'safety' => tr.supportTopicSafety,
  'other' => tr.supportTopicOther,
  'Trip & rider' => tr.supportCatTripRider,
  'Wallet & payments' => tr.supportCatWallet,
  'Scheduled rides' => tr.scheduledRides,
  'Account & documents' => tr.supportCatAccount,
  'Technical issue' => tr.supportCatTechnical,
  'Something else' => tr.cancelReasonSomethingElse,
  _ => category,
};

/// The topics of his country in the order of the approved film
/// (driver-support-3); one the app does not know comes last.
List<String> supportTopicsInOrder(List<String> topics) {
  const order = [
    'ride_dispute',
    'lost_item',
    'payment',
    'safety',
    'account',
    'help',
  ];
  return [
    for (final topic in order)
      if (topics.contains(topic)) topic,
    for (final topic in topics)
      if (!order.contains(topic)) topic,
  ];
}
