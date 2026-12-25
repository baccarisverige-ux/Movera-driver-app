import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_topic_words.dart';

/// The driver's support conversations as rows of Notifications (approved
/// picture wnot2, owner 24 Dec 12:01): one row per conversation from the
/// moment he sends it, read; when support answers, the same row is new. It
/// stands for the ticket's own notices (`support_reply`), never beside them.
abstract final class SupportConversations {
  static const _prefix = 'ticket-';

  /// A row made here; the server has no notice with its id.
  static bool isRow(ServerNotification notice) =>
      notice.notificationId.startsWith(_prefix);

  /// [notices] (newest first) with the row of each of [tickets] in place of
  /// its notices. [more]: later pages wait, so an old read conversation
  /// waits too until the list has come to its time.
  static List<ServerNotification> into(
    List<ServerNotification> notices,
    List<ServerTicket> tickets, {
    bool more = false,
  }) {
    final rows = <ServerNotification>[];
    final shown = <String>{};
    for (final ticket in tickets) {
      final own = [
        for (final n in notices)
          if (n.ticketId == ticket.id) n,
      ];
      final row = _row(ticket, own);
      if (row == null) continue;
      shown.add(ticket.id);
      if (more &&
          row.read &&
          notices.isNotEmpty &&
          row.at.isBefore(notices.last.at)) {
        continue;
      }
      rows.add(row);
    }
    if (shown.isEmpty) return notices;
    final all = [
      for (final n in notices)
        if (!shown.contains(n.ticketId)) n,
      ...rows,
    ];
    // Newest first; rows of the same moment keep their order.
    final order = {for (final (i, n) in all.indexed) n: i};
    return all..sort((a, b) {
      final byTime = b.at.compareTo(a.at);
      return byTime != 0 ? byTime : order[a]!.compareTo(order[b]!);
    });
  }

  static ServerNotification? _row(
    ServerTicket ticket,
    List<ServerNotification> notices,
  ) {
    final notice = notices.firstOrNull;
    final at = ticket.lastMessage?.at ?? ticket.lastMessageAt ?? notice?.at;
    // Never a made-up time (a server that names none).
    if (ticket.id.isEmpty || at == null) return null;
    final unread = ticket.unread || notices.any((n) => !n.read);
    return ServerNotification(
      notificationId: '$_prefix${ticket.id}',
      kind: 'support_reply',
      group: NoticeGroup.messages,
      ticketId: ticket.id,
      title: ticket.subject.trim().isEmpty
          ? tr.supportMovera
          : ticket.subject.trim(),
      body: _words(ticket, notice, at, unread: unread),
      at: at,
      read: !unread,
    );
  }

  /// The last words and who wrote them (contract v0.18.268
  /// `SupportTicket.lastMessage`). From an older server: support's notice
  /// when it is the newest, else who answered, else the topic.
  static String _words(
    ServerTicket ticket,
    ServerNotification? notice,
    DateTime at, {
    required bool unread,
  }) {
    final last = ticket.lastMessage;
    // The trip under his words is on the conversation's card.
    final text = readSupportMessage(
      last?.text ?? '',
    ).words.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (last != null && text.isNotEmpty) {
      return last.fromSupport
          ? tr.notifSupportWrote(text)
          : tr.notifYouWrote(text);
    }
    if (notice != null && notice.body.isNotEmpty && !at.isAfter(notice.at)) {
      return notice.body;
    }
    return unread ? tr.supportMovera : supportCategoryLabel(ticket.category);
  }
}
