import 'package:flutter/widgets.dart' show Locale;
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/l10n/app_localizations.dart' show lookupAppLocalizations;
import 'package:movera/presentation/driver/support/support_topic_words.dart';

export 'package:movera/presentation/driver/support/support_topic_words.dart';

/// v0.10.4: the contract word (statusWords ticketStatus); an unknown code
/// reads as open. One word for both ended states, "Closed" (owner
/// 2026-12-25): for him a solved conversation is a closed one.
String liveTicketStatus(String status) =>
    statusWord(tr, 'ticketStatus', status == 'resolved' ? 'closed' : status) ??
    tr.swTicketStatusOpen;

/// Who wrote [message] of support's: the first name (v0.18.15, owner QO-2),
/// or "Movera Support" without one; never an e-mail.
String supportSenderName(ServerTicketMessage message) {
  final name = message.supportName?.trim();
  return name == null || name.isEmpty || name.contains('@')
      ? tr.supportMovera
      : name;
}

/// The time under a message; null when the server does not say it.
String? supportMessageTime(ServerTicketMessage message) =>
    message.at == null ? null : DriverDates.time(message.at!);

/// The first name of the person who answers him now: the last one who joined
/// or wrote; null while it is Movera. What a person writes in a conversation
/// Movera started is Movera's, so it does not count there.
String? supportPerson(ServerTicket ticket) {
  for (final message in [?ticket.lastMessage, ...ticket.messages.reversed]) {
    if (!message.fromSupport ||
        message.ofAiPart ||
        (ticket.fromMovera && message.auto == null)) {
      continue;
    }
    final name = supportSenderName(message);
    if (name != tr.supportMovera) return name;
  }
  return null;
}

/// The AI's name while it has the conversation, as the server says it with
/// its messages; before its first one the contract's name. Null: it does not
/// have it.
String? supportAiName(ServerTicket ticket) {
  if (!ticket.aiHas) return null;
  for (final message in [?ticket.lastMessage, ...ticket.messages.reversed]) {
    final name = message.byAi ? message.supportName?.trim() ?? '' : '';
    if (name.isNotEmpty) return name;
  }
  return tr.supportAiName;
}

/// The date and the time of a conversation's last message on its row, today
/// too: "21 Dec · 21:52"; the year only when it is another one.
String supportRowTime(DateTime at, DateTime now) {
  final day = at.year == now.year
      ? DriverDates.dayMonth(at)
      : DriverDates.dayMonthYear(at);
  return '$day · ${DriverDates.time(at)}';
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
