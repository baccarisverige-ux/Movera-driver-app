import 'package:flutter/widgets.dart' show Locale;
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/l10n/app_localizations.dart' show lookupAppLocalizations;

/// v0.10.4: the contract word (statusWords ticketStatus); an unknown code
/// reads as open. A finished ticket has the rider app's word (approved
/// picture, 2026-12-22); the contract's English word is "Resolved".
String liveTicketStatus(String status) => status == 'resolved'
    ? tr.supportStatusSolved
    : statusWord(tr, 'ticketStatus', status) ?? tr.swTicketStatusOpen;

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

/// v0.18.15 (owner QO-2 "Agent first name"): "`<first name>` · Movera Support",
/// or "Movera Support" without a name; never an e-mail.
String supportSenderLine(ServerTicketMessage message) {
  final name = message.supportName?.trim();
  return name == null || name.isEmpty || name.contains('@')
      ? tr.supportMovera
      : tr.supportAgentLine(name);
}

/// What a conversation is called on its card: the topic when the app wrote
/// the subject itself ([supportSubject], in any language), with the rest of
/// it as [rest]; else the subject he or Movera wrote.
({String title, String rest}) supportTicketTitle(ServerTicket ticket) {
  final cut = ticket.subject.lastIndexOf(SupportTrip.dot);
  if (cut > 0) {
    final topic = ticket.subject.substring(0, cut);
    final rest = ticket.subject.substring(cut + SupportTrip.dot.length);
    if (RegExp(r'^.{3,12} \d{2}:\d{2}$').hasMatch(rest) &&
        [
          for (final code in const ['sv', 'fr', 'en'])
            for (final category in supportTopics)
              _label(category, lookupAppLocalizations(Locale(code))),
        ].contains(topic)) {
      return (title: supportCategoryLabel(ticket.category), rest: rest);
    }
  }
  return (title: ticket.subject, rest: '');
}
