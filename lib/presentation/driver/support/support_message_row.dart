import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_ai.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/presentation/driver/support/support_words.dart';
import 'package:movera/widgets/large_text.dart';

/// One conversation in the list (chat-2-7): who answers, what it is about,
/// the last words, the date and the time, its state, a blue dot when new.
class SupportMessageRow extends StatelessWidget {
  const SupportMessageRow({
    super.key,
    required this.ticket,
    required this.now,
    required this.onTap,
  });

  final ServerTicket ticket;
  final DateTime now;
  final VoidCallback onTap;

  /// "Muhammad: We found your phone."; empty from a server that sends no
  /// last message.
  String get _last {
    final last = ticket.lastMessage;
    // The trip under his words is on the conversation's card.
    final words = readSupportMessage(
      last?.parts.last ?? '',
    ).words.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (last == null || words.isEmpty) return '';
    if (last.joined) return words;
    if (!last.fromSupport) return tr.notifYouWrote(words);
    final name = ticket.fromMovera && last.auto == null
        ? tr.supportMovera
        : supportSenderName(last);
    return tr.notifSupportWrote(words).replaceFirst(tr.supportMovera, name);
  }

  @override
  Widget build(BuildContext context) {
    // Words and time beside each other only where both have room.
    final large =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(310);
    final unread = ticket.unread;
    final meta = SupportLook.text(11.7, color: SupportColours.of(context).meta);
    final at = ticket.lastMessage?.at ?? ticket.lastMessageAt;
    final title = KeepWordsText(
      supportTicketTitle(ticket).title,
      style: SupportLook.text(
        15.3,
        weight: FontWeight.w700,
        line: 20,
        spacing: -.23,
        color: SupportColours.of(context).ink,
      ),
      from: 0,
    );
    final time = at == null ? null : Text(supportRowTime(at, now), style: meta);
    final words = _last;
    final last = words.isEmpty
        ? null
        : Text(
            words,
            maxLines: large ? 3 : 1,
            overflow: TextOverflow.ellipsis,
            style: SupportLook.text(
              13,
              line: 18,
              spacing: -.1,
              weight: unread ? FontWeight.w500 : FontWeight.w400,
              color: unread
                  ? SupportColours.of(context).ink
                  : SupportColours.of(context).meta,
            ),
          );
    final state = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(liveTicketStatus(ticket.status), style: meta),
        if (unread)
          Container(
            key: ValueKey<String>('live-ticket-unread-${ticket.id}'),
            width: 8.7,
            height: 8.7,
            margin: const EdgeInsets.only(left: 6),
            decoration: BoxDecoration(
              color: SupportColours.of(context).dot,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
    Widget line(Widget left, Widget? right) => Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: left),
        if (right != null) ...[const SizedBox(width: 10), right],
      ],
    );
    return Semantics(
      button: true,
      container: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 9.3),
        child: DecoratedBox(
          decoration: SupportLook.cardOf(context),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(15.3),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13.3,
                  vertical: 12.7,
                ),
                child: Row(
                  children: [
                    if (ticket.aiOnly)
                      const SupportRobot(size: 41.3)
                    else
                      SupportFace(name: supportPerson(ticket), size: 41.3),
                    const SizedBox(width: 11.3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: large
                            ? [title, ?last, ?time, state]
                            : [
                                line(title, time),
                                const SizedBox(height: 2.7),
                                if (last == null) state else line(last, state),
                              ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
