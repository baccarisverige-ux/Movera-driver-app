import 'package:flutter/widgets.dart' show Locale;
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/l10n/app_localizations.dart' show lookupAppLocalizations;
import 'package:movera/presentation/driver/support/support_topic_words.dart';

export 'package:movera/presentation/driver/support/support_topic_words.dart';

/// v0.10.4: the contract word (statusWords ticketStatus); an unknown code
/// reads as open. A finished ticket has the rider app's word (approved
/// picture, 2026-12-22); the contract's English word is "Resolved".
String liveTicketStatus(String status) => status == 'resolved'
    ? tr.supportStatusSolved
    : statusWord(tr, 'ticketStatus', status) ?? tr.swTicketStatusOpen;

/// Who wrote [message] of support's: the first name (v0.18.15, owner QO-2),
/// or "Movera Support" without one; never an e-mail.
String supportSenderName(ServerTicketMessage message) {
  final name = message.supportName?.trim();
  return name == null || name.isEmpty || name.contains('@')
      ? tr.supportMovera
      : name;
}

/// The line under a message (approved picture admin-support-chat-5):
/// "Muhammad · 22:10", "21:52" under his own ([name] null). The clock only;
/// null when there is nothing to say.
String? supportMessageLine(ServerTicketMessage message, {String? name}) {
  final parts = [?name, if (message.at case final at?) DriverDates.time(at)];
  return parts.isEmpty ? null : parts.join(' · ');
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
              supportCategoryLabel(
                category,
                lookupAppLocalizations(Locale(code)),
              ),
        ].contains(topic)) {
      return (title: supportCategoryLabel(ticket.category), rest: rest);
    }
  }
  return (title: ticket.subject, rest: '');
}
