import 'package:flutter/material.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/content/driver_content_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/content/content_card.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/support_chat_card.dart';
import 'package:movera/widgets/movera_page.dart';

/// Support in the new design (approved picture wsup1): the support card
/// (it writes to Movera, as the old "Write to Movera" button did), the
/// driver's tickets, then the topics as rows. Same reads, keys and handlers
/// as before; [LiveSupportInbox] keeps the logic.
class SupportInboxPage extends StatelessWidget {
  const SupportInboxPage({
    super.key,
    required this.tickets,
    required this.topics,
    required this.onWrite,
    required this.onTopic,
    required this.onRetry,
    required this.onTicket,
    this.clock,
  });

  /// Today's clock; tests give a fixed one.
  final DateTime Function()? clock;
  final Future<List<ServerTicket>> tickets;

  /// The server's topics for the driver's country; null when they could
  /// not be read (then the card still writes, as before).
  final Future<List<String>?> topics;
  final VoidCallback onWrite;
  final ValueChanged<String> onTopic;
  final VoidCallback onRetry;
  final ValueChanged<ServerTicket> onTicket;

  static const unreadDot = Color(0xFFE8493F);

  /// The icon of each topic on wsup1; an unknown topic gets the "other" one.
  static MoveraIcon topicIcon(String category) => switch (category) {
    'ride_dispute' => MoveraIcon.routing2,
    'lost_item' => MoveraIcon.bag5,
    'payment' => MoveraIcon.wallet,
    'account' => MoveraIcon.userId,
    'safety' => MoveraIcon.shield,
    'help' => MoveraIcon.smartphone,
    _ => MoveraIcon.menuDotsCircle,
  };

  @override
  Widget build(BuildContext context) => MoveraPage(
    key: const ValueKey<String>('live-support-inbox'),
    title: tr.support,
    white: true,
    body: ListView(
      padding: EdgeInsets.only(
        top: 22,
        bottom: 28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        SupportChatCard(
          key: const ValueKey<String>('live-ticket-new'),
          title: tr.supportChatTitle,
          link: tr.supportWriteToMovera,
          onTap: onWrite,
        ),
        // Contract v0.10.0 §19: the Content page's Help text.
        if (DriverContentStore.instance.help case final help?)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: MoveraInset(child: DriverContentCard(item: help)),
          ),
        const SizedBox(height: 20),
        _Tickets(
          tickets: tickets,
          onRetry: onRetry,
          onTicket: onTicket,
          now: (clock ?? DateTime.now)(),
          // One list: the line under the last ticket (wsup1).
          topics: _Topics(topics: topics, onTopic: onTopic),
        ),
      ],
    ),
  );
}

class _Tickets extends StatelessWidget {
  const _Tickets({
    required this.tickets,
    required this.onRetry,
    required this.onTicket,
    required this.now,
    required this.topics,
  });

  final Future<List<ServerTicket>> tickets;
  final VoidCallback onRetry;
  final ValueChanged<ServerTicket> onTicket;
  final DateTime now;
  final _Topics topics;

  /// "Open · 21 Dec · 21:52"; only the state when no time is known.
  String _second(ServerTicket ticket) => [
    liveTicketStatus(ticket.status),
    if (ticket.lastMessage?.at ?? ticket.lastMessageAt case final at?)
      supportRowTime(at, now),
  ].join(' · ');

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ServerTicket>>(
    future: tickets,
    builder: (context, snapshot) {
      Widget above(Widget state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [state, topics.build(context, const [])],
      );
      if (snapshot.connectionState != ConnectionState.done) {
        return above(const MoveraLoadingLine());
      }
      if (snapshot.hasError) {
        return above(
          MoveraInset(
            child: MoveraTextButton(
              // No connection is said as such (owner 2026-12-23, item 4).
              label:
                  snapshot.error is ApiError &&
                      (snapshot.error as ApiError).neverReachedServer
                  ? tr.authErrOffline
                  : tr.supportCouldNotLoadRetry,
              onTap: onRetry,
            ),
          ),
        );
      }
      final list = snapshot.data ?? const <ServerTicket>[];
      if (list.isEmpty) {
        return above(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MoveraNotice(tr.supportNoTicketsYet),
          ),
        );
      }
      return topics.build(context, [
        for (final ticket in list)
          MoveraRow.thin(
            key: ValueKey<String>('live-ticket-${ticket.id}'),
            icon: MoveraIcon.chatRoundLine,
            title: ticket.subject,
            subtitle: _second(ticket),
            // v0.18.231: the dot of an unread notice.
            trailing: ticket.unread
                ? Container(
                    key: ValueKey<String>('live-ticket-unread-${ticket.id}'),
                    width: 8.5,
                    height: 8.5,
                    decoration: const BoxDecoration(
                      color: SupportInboxPage.unreadDot,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
            chevron: true,
            onTap: () => onTicket(ticket),
          ),
      ]);
    },
  );
}

/// The topic rows, after [before] (the tickets) in one list.
class _Topics {
  const _Topics({required this.topics, required this.onTopic});

  final Future<List<String>?> topics;
  final ValueChanged<String> onTopic;

  Widget build(BuildContext context, List<Widget> before) =>
      FutureBuilder<List<String>?>(
        future: topics,
        builder: (context, snapshot) {
          final list = snapshot.data ?? const <String>[];
          final rows = [
            ...before,
            for (final category in list)
              MoveraRow.thin(
                key: ValueKey<String>('support-topic-$category'),
                icon: SupportInboxPage.topicIcon(category),
                title: supportCategoryLabel(category),
                onTap: () => onTopic(category),
              ),
          ];
          if (rows.isEmpty) return const SizedBox.shrink();
          return MoveraThinList(children: rows);
        },
      );
}
