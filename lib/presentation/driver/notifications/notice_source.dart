import 'package:flutter/foundation.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';

/// Job 4 step 5d: where the notifications screen reads its rows. A live
/// build reads the server ([LiveNoticeSource]); a demo build the same screen
/// over its own made-up list ([DemoNoticeSource]).
abstract class NoticeSource {
  /// One page of rows, newest first (contract v0.18.202 filters).
  Future<NoticePage> page({
    List<NoticeGroup> group = const [],
    List<NoticeGroup> excludeGroup = const [],
    String? cursor,
  });

  /// The unread counts (the chip badges and the bell).
  Future<NoticeUnreadCounts> counts();

  /// Marks one row read.
  Future<void> markRead(String notificationId);

  /// What the row shows.
  NoticeTileData tile(ServerNotification notice);

  /// Rows changed on this phone (the demo's arrivals); null for none.
  Listenable? get changes;
}

/// The server's notices (`GET /notifications`, `/unread-counts`).
class LiveNoticeSource implements NoticeSource {
  LiveNoticeSource(this.session);

  final DriverAccountSession session;

  @override
  Future<NoticePage> page({
    List<NoticeGroup> group = const [],
    List<NoticeGroup> excludeGroup = const [],
    String? cursor,
  }) => session.repository.notificationsPage(
    group: group,
    excludeGroup: excludeGroup,
    cursor: cursor,
  );

  @override
  Future<NoticeUnreadCounts> counts() => session.refreshCounts();

  @override
  Future<void> markRead(String notificationId) =>
      session.repository.markNotificationRead(notificationId);

  @override
  NoticeTileData tile(ServerNotification notice) =>
      NoticeTileData.server(notice);

  @override
  Listenable? get changes => null;
}

/// A demo build (no server): the demo feed's notices on the same screen.
/// As the demo list always did, opening the list marks every notice read;
/// those that were new keep their dot while the screen is open.
class DemoNoticeSource implements NoticeSource {
  DemoNoticeSource({DriverNotificationFeed? feed})
    : feed = feed ?? DriverNotificationFeed.instance;

  final DriverNotificationFeed feed;
  Set<String>? _fresh;
  final Map<String, DriverNotice> _byId = {};

  /// The server kind and group a demo notice stands for, so taps route
  /// like the server's rows (demand and events have no group: All only).
  static ({String kind, NoticeGroup? group}) wire(DriverNoticeKind kind) =>
      switch (kind) {
        DriverNoticeKind.newScheduledRide => (
          kind: 'reservation_new',
          group: NoticeGroup.trips,
        ),
        DriverNoticeKind.exclusiveOffer => (
          kind: 'reservation_offered',
          group: NoticeGroup.trips,
        ),
        DriverNoticeKind.scheduledReminder => (
          kind: 'reservation_reminder',
          group: NoticeGroup.trips,
        ),
        DriverNoticeKind.leaveNow => (
          kind: 'reservation_leave_now',
          group: NoticeGroup.trips,
        ),
        DriverNoticeKind.scheduledPaused => (
          kind: 'reservation_paused',
          group: NoticeGroup.trips,
        ),
        DriverNoticeKind.highDemand => (kind: 'high_demand', group: null),
        DriverNoticeKind.event => (kind: 'event', group: null),
        DriverNoticeKind.documentExpiring => (
          kind: 'document_expiring',
          group: NoticeGroup.account,
        ),
        DriverNoticeKind.documentApproved => (
          kind: 'document_approved',
          group: NoticeGroup.account,
        ),
        DriverNoticeKind.restOver => (
          kind: 'rest_over',
          group: NoticeGroup.account,
        ),
        DriverNoticeKind.payoutSent => (
          kind: 'payout_sent',
          group: NoticeGroup.money,
        ),
        DriverNoticeKind.bonusProgress => (
          kind: 'bonus_progress',
          group: NoticeGroup.money,
        ),
      };

  ServerNotification _row(DriverNotice notice) {
    final wired = wire(notice.kind);
    return ServerNotification(
      notificationId: notice.id,
      kind: wired.kind,
      title: notice.title,
      body: notice.body,
      at: notice.at,
      read: !_fresh!.contains(notice.id),
      group: wired.group,
    );
  }

  @override
  Future<NoticePage> page({
    List<NoticeGroup> group = const [],
    List<NoticeGroup> excludeGroup = const [],
    String? cursor,
  }) async {
    final fresh = _fresh ??= {
      for (final n in feed.items)
        if (!feed.isRead(n)) n.id,
    };
    for (final n in feed.items) {
      if (!feed.isRead(n)) fresh.add(n.id);
    }
    feed.markAllRead();
    final rows = <ServerNotification>[];
    for (final notice in feed.items) {
      _byId[notice.id] = notice;
      final row = _row(notice);
      if (group.isNotEmpty && !group.contains(row.group)) continue;
      if (row.group != null && excludeGroup.contains(row.group)) continue;
      rows.add(row);
    }
    return NoticePage(items: rows);
  }

  @override
  Future<NoticeUnreadCounts> counts() async =>
      NoticeUnreadCounts(total: feed.unread);

  @override
  Future<void> markRead(String notificationId) async {
    _fresh?.remove(notificationId);
  }

  @override
  NoticeTileData tile(ServerNotification notice) {
    final demo = _byId[notice.notificationId];
    return demo == null
        ? NoticeTileData.server(notice)
        : NoticeTileData.demo(demo, fresh: !notice.read);
  }

  @override
  Listenable? get changes => feed.changes;
}
