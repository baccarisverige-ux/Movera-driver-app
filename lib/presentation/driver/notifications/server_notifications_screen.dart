import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/notifications/notice_source.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/support_conversations.dart';
import 'package:movera/presentation/driver/scheduled rides/scheduled_rides.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/notifications/notice_chips.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/core/ride/open_trip_screens.dart';

export 'package:movera/presentation/driver/notifications/notice_source.dart'
    show DemoNoticeSource;

/// Round 4b: the server's notifications (`GET /notifications`, newest
/// first). Job 4 step 5c (contract v0.18.202): chips Alla / Resor / Pengar /
/// Konto / Meddelanden, one list per chip (Alla sends
/// `excludeGroup=messages`, a chip its own `group`), paged with the cursor.
/// A tap marks the row read (`POST /notifications/{id}/read`) and opens
/// what the row is about. Step 5d: a demo build opens this same screen over
/// the demo's list ([DemoNoticeSource]).
class ServerNotificationsScreen extends StatefulWidget {
  const ServerNotificationsScreen({
    super.key,
    this.account,
    this.source,
    this.openNotificationId,
    this.loadHistory,
    this.dispatchRepository,
    this.tickets,
  }) : assert(account != null || source != null);

  /// The live account; null in a demo build.
  final DriverAccountSession? account;

  /// Where the rows come from: the server for [account] by default.
  final NoticeSource? source;

  /// Job A7: the rides on this phone, to open the trip of a
  /// `driver_refund_taken` notice ([PrefsTripHistoryRepository] by default).
  final Future<List<TripHistoryRecord>> Function()? loadHistory;

  /// Contract v0.18.3 R7: the notice of the push the driver tapped; it
  /// opens like a tap on its row once the list is read.
  final String? openNotificationId;

  /// Demo builds: "View" on a booked ride.
  final DispatchRepository? dispatchRepository;

  /// The driver's support conversations (wnot2): the live build's own by
  /// default, none in a demo build.
  final ServerSupportTickets? tickets;

  @override
  State<ServerNotificationsScreen> createState() =>
      _ServerNotificationsScreenState();
}

/// The two list sections of the mockup.
enum _Section { fresh, earlier }

/// One chip's list: its rows, the next page's cursor, its own state.
class _TabList {
  List<ServerNotification> items = const [];
  String? cursor;
  bool loaded = false;
  bool loading = false;
  bool loadingMore = false;
  String? error;
  bool pageFailed = false;
}

class _ServerNotificationsScreenState extends State<ServerNotificationsScreen>
    with WidgetsBindingObserver {
  late final NoticeSource _source =
      widget.source ?? LiveNoticeSource(widget.account!);
  final Map<NoticeTab, _TabList> _tabs = {
    for (final tab in noticeTabs) tab: _TabList(),
  };
  NoticeTab _tab = noticeTabs.first;
  NoticeUnreadCounts? _counts;
  late String? _pendingOpen = widget.openNotificationId;
  Listenable? _changes;

  /// wnot2: his support conversations; what was read stays when a later
  /// read fails (offline).
  late final ServerSupportTickets? _support =
      widget.tickets ??
      (widget.account == null ? null : ServerSupportTickets.fromApp());
  List<ServerTicket> _conversations = const [];
  late bool _conversationsRead = _support == null;
  int _conversationReads = 0;

  _TabList get _list => _tabs[_tab]!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _counts = widget.account?.unreadCounts.value;
    _changes = _source.changes?..addListener(_onChanged);
    ForegroundNotices.instance.pushes.addListener(_onPush);
    _reload();
  }

  @override
  void dispose() {
    _changes?.removeListener(_onChanged);
    ForegroundNotices.instance.pushes.removeListener(_onPush);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) unawaited(_load(_tab));
  }

  /// A push came while the list is open: support's answer shows at once.
  /// Under another page the list is read when he comes back to it.
  void _onPush() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      unawaited(_reload());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  /// The list of the chip shown and the counts (pull to refresh, resume,
  /// back from a screen a row opened).
  Future<void> _reload() =>
      Future.wait([_load(_tab), _loadCounts(), _loadConversations()]);

  Future<void> _loadConversations() async {
    final support = _support;
    if (support == null) return;
    final read = ++_conversationReads;
    try {
      final tickets = await support.mine();
      // A late answer never replaces a newer one.
      if (mounted && read == _conversationReads) {
        setState(() => _conversations = tickets);
      }
    } catch (_) {
      // What is known stays; the notices alone show as before.
    } finally {
      if (mounted && !_conversationsRead) {
        setState(() => _conversationsRead = true);
      }
    }
  }

  /// The rows of the chip shown: a conversation stands under Messages, and
  /// his own under All too (wnot2).
  List<ServerNotification> _rows() {
    final list = _list;
    return switch (_tab) {
      NoticeTab.messages => SupportConversations.into(
        collapseByTicket(list.items),
        _conversations,
        more: list.cursor != null,
      ),
      NoticeTab.all => SupportConversations.into(list.items, [
        for (final ticket in _conversations)
          if (!ticket.fromMovera) ticket,
      ], more: list.cursor != null),
      _ => list.items,
    };
  }

  Future<void> _loadCounts() async {
    try {
      final counts = await _source.counts();
      if (mounted) setState(() => _counts = counts);
    } catch (_) {
      // The badges keep their last numbers.
    }
  }

  void _select(NoticeTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    // The cached rows show at once; the first page is read again.
    unawaited(_load(tab));
  }

  /// The first page of [tab]; rows of later pages already read stay.
  Future<void> _load(NoticeTab tab) async {
    final list = _tabs[tab]!;
    if (list.loading) return;
    setState(() {
      list.loading = true;
      list.error = null;
    });
    try {
      final page = await _source.page(
        group: tab.group,
        excludeGroup: tab.excludeGroup,
      );
      if (!mounted) return;
      setState(() {
        final fresh = page.items;
        final ids = {for (final n in fresh) n.notificationId};
        final older = list.loaded && page.nextCursor != null
            ? [
                for (final n in list.items)
                  if (!ids.contains(n.notificationId) &&
                      n.at.isBefore(fresh.last.at))
                    n,
              ]
            : const <ServerNotification>[];
        list.items = [...fresh, ...older];
        if (older.isEmpty) list.cursor = page.nextCursor;
        list.loaded = true;
        list.pageFailed = false;
      });
      _openPushed(list.items);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => list.error = accountErrorMessage(
          error,
          fallback: tr.notifCouldNotLoad,
        ),
      );
    } finally {
      if (mounted) setState(() => list.loading = false);
    }
  }

  /// The next page of the chip shown, by its cursor; no row twice.
  Future<void> _more() async {
    final tab = _tab;
    final list = _tabs[tab]!;
    final cursor = list.cursor;
    if (cursor == null || list.loadingMore || list.pageFailed) return;
    setState(() => list.loadingMore = true);
    try {
      final page = await _source.page(
        group: tab.group,
        excludeGroup: tab.excludeGroup,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        final ids = {for (final n in list.items) n.notificationId};
        list.items = [
          ...list.items,
          for (final n in page.items)
            if (ids.add(n.notificationId)) n,
        ];
        list.cursor = page.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => list.pageFailed = true);
    } finally {
      if (mounted) setState(() => list.loadingMore = false);
    }
  }

  void _retryPage() {
    setState(() => _list.pageFailed = false);
    unawaited(_more());
  }

  void _openPushed(List<ServerNotification> items) {
    final pushed = _pendingOpen;
    if (pushed == null) return;
    _pendingOpen = null;
    for (final notice in items) {
      if (notice.notificationId == pushed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _open(notice);
        });
        break;
      }
    }
  }

  /// Demo builds: a booked ride opens Booked rides, a document Documents.
  Future<void> _openDemo(ServerNotification notice) async {
    if (notice.kind.startsWith('reservation_')) {
      await pushSingle(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ScheduledRidesScreen(
            dispatchRepository: widget.dispatchRepository,
          ),
        ),
      );
    } else if (notice.opensDocuments) {
      await pushSingle(
        context,
        MaterialPageRoute<void>(builder: (_) => driverDocumentsScreen()),
      );
    }
  }

  Future<void> _open(ServerNotification notice) async {
    // Step 6a: a Meddelanden row stands for its whole ticket.
    final ticket = notice.isMessage ? notice.ticketId : null;
    final unread = <String>{
      if (!notice.read && !SupportConversations.isRow(notice))
        notice.notificationId,
      if (ticket != null)
        for (final tab in _tabs.values)
          for (final item in tab.items)
            if (!item.read && item.ticketId == ticket) item.notificationId,
    };
    if (ticket != null && _conversations.any((t) => t.id == ticket)) {
      setState(() {
        _conversations = [
          for (final t in _conversations) t.id == ticket ? t.asRead() : t,
        ];
      });
    }
    if (unread.isNotEmpty) {
      setState(() {
        for (final tab in _tabs.values) {
          tab.items = [
            for (final item in tab.items)
              unread.contains(item.notificationId) ? item.asRead() : item,
          ];
        }
      });
      for (final id in unread) {
        try {
          await _source.markRead(id);
        } catch (_) {
          // Read again next time; the row already shows as read.
        }
      }
      unawaited(_loadCounts());
    }
    if (!mounted) return;
    if (notice.isMessage) {
      // Step 6a: the ticket's chat, by the route a support push takes
      // (live_support_inbox.dart openTicketId); no ticket, nothing opens.
      if (ticket == null) return;
      await pushSingle(
        context,
        RightToLeftTransition(supportScreen(openTicketId: ticket)),
      );
      if (mounted) await _reload();
      return;
    }
    if (!mounted) return;
    final account = widget.account;
    if (account == null) {
      await _openDemo(notice);
      return;
    }
    if (notice.riderPaysInCar) {
      // Decision 122: his trip already = its own screen, which says the
      // cash to take; else Booked rides, where he holds the ride.
      if (OpenTripScreens.bringToFront(notice.tripId ?? '')) return;
      await pushSingle(
        context,
        RightToLeftTransition(const ScheduledRidesScreen()),
      );
      if (mounted) await _reload();
    } else if (notice.opensFleet) {
      await pushSingle(
        context,
        RightToLeftTransition(MyFleetScreen(account: account)),
      );
      if (mounted) await _reload();
    } else if (notice.opensMyBank) {
      await pushSingle(context, RightToLeftTransition(const MyBank()));
      if (mounted) await _reload();
    } else if (notice.kind == 'document_rejected' &&
        notice.documentLink != null) {
      // R6: a rejected document opens its upload guide (a new one).
      final link = notice.documentLink!;
      final me = account.account;
      await pushSingle(
        context,
        RightToLeftTransition(
          UploadGuideScreen(
            account: account,
            type: link.type,
            ownerId: link.vehicleId ?? me?.driverId ?? '',
            isCar: link.vehicleId != null,
            country: me?.country ?? DriverAccountRules.current.country,
            status: 'rejected',
          ),
        ),
      );
      if (mounted) await _reload();
    } else if (notice.kind.startsWith('reservation_')) {
      // Live test HIGH 2: a booked-ride notice opens Booked rides, which
      // reads the server's list and asks "Keep it at the new time?" there.
      await pushSingle(
        context,
        RightToLeftTransition(const ScheduledRidesScreen()),
      );
      if (mounted) await _reload();
    } else if (notice.isRefundTaken) {
      // Job A7 (contract v0.18.91 deep link movera-driver://trips/{tripId}):
      // the trip the refund was taken from; Ride history when it is not
      // on this phone.
      final tripId = notice.tripId;
      final rides =
          await (widget.loadHistory ?? PrefsTripHistoryRepository().list)();
      if (!mounted) return;
      final ride = rides.where((r) => r.tripId == tripId).firstOrNull;
      await pushSingle(
        context,
        RightToLeftTransition(
          ride != null
              ? rideHistoryDetailScreen(record: ride)
              : rideHistoryScreen(loadHistory: widget.loadHistory),
        ),
      );
      if (mounted) await _reload();
    } else if (notice.opensPayMovera) {
      // Contract v0.18.139 (owner 2026-11-20): the monthly pay request
      // opens Pay Movera (the amount is read again from the server there).
      await pushSingle(context, RightToLeftTransition(const PayMoveraScreen()));
      if (mounted) await _reload();
    } else if (notice.opensDocuments) {
      await pushSingle(
        context,
        RightToLeftTransition(LiveDocumentsScreen(account: account)),
      );
      if (mounted) await _reload();
    }
  }

  /// L-DM4-BELL-READS: this screen closed (back, a swipe, the X), wherever
  /// it was opened from: the badges are read once, at once. Home's own read
  /// after the bell shares this one ([refreshHomeBadges]).
  void _onClosed(bool didPop, Object? _) {
    final account = widget.account;
    if (didPop && account != null) unawaited(refreshHomeBadges(account));
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    onPopInvokedWithResult: _onClosed,
    // Approved picture wnot1.
    child: MoveraPage(
      title: tr.notifTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NoticeChips(selected: _tab, counts: _counts, onSelect: _select),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() {
    final list = _list;
    final key = PageStorageKey<String>('notifications-list-${_tab.name}');
    final rows = _rows();
    final waits =
        !_conversationsRead &&
        rows.isEmpty &&
        (_tab == NoticeTab.all || _tab == NoticeTab.messages);
    if ((!list.loaded && list.loading || waits) && list.error == null) {
      return Center(
        child: CircularProgressIndicator(color: MoveraTokens.of(context).brand),
      );
    }
    if (rows.isEmpty) {
      final error = list.error;
      return RefreshIndicator(
        color: MoveraTokens.of(context).brand,
        onRefresh: _reload,
        child: ListView(
          key: key,
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            MoveraPageIcon(
              _tab == NoticeTab.messages
                  ? MoveraIcon.chatRoundLine
                  : MoveraIcon.bell,
              size: 40,
            ),
            const SizedBox(height: 12),
            KeepWordsText(
              error ?? _tab.emptyText,
              textKey: ValueKey(
                error == null
                    ? 'notifications-empty-${_tab.name}'
                    : 'notifications-empty',
              ),
              textAlign: TextAlign.center,
              style: MoveraPageText.notice.copyWith(
                color: MoveraTokens.of(context).notice,
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              MoveraButton.white(label: tr.retry, onTap: _reload),
            ],
          ],
        ),
      );
    }
    final error = list.error;
    final now = DateTime.now();
    // Mockup: "Nytt" (unread) above "Tidigare" (read), newest first in each.
    final fresh = [
      for (final n in rows)
        if (!n.read) n,
    ];
    final earlier = [
      for (final n in rows)
        if (n.read) n,
    ];
    final entries = <Object>[
      if (error != null) error,
      if (fresh.isNotEmpty) _Section.fresh,
      ...fresh,
      if (earlier.isNotEmpty) _Section.earlier,
      ...earlier,
      if (list.pageFailed || list.loadingMore) list,
    ];
    return RefreshIndicator(
      color: MoveraTokens.of(context).brand,
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical &&
              n.metrics.extentAfter < 400 &&
              list.cursor != null) {
            unawaited(_more());
          }
          return false;
        },
        child: ListView.builder(
          key: key,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          itemCount: entries.length,
          itemBuilder: (context, i) => switch (entries[i]) {
            final String line => _errorLine(line),
            final _Section section => _sectionHeader(section, top: i == 0),
            final _TabList tail => _pageTail(tail),
            final ServerNotification notice => NoticeTile(
              data: _source.tile(notice),
              now: now,
              first: entries[i - 1] is _Section,
              last:
                  i + 1 == entries.length ||
                  entries[i + 1] is! ServerNotification,
              onTap: () => _open(notice),
            ),
            _ => const SizedBox.shrink(),
          },
        ),
      ),
    );
  }

  Widget _errorLine(String line) => Padding(
    padding: const EdgeInsets.fromLTRB(15.64, 9, 15.64, 0),
    child: Semantics(
      liveRegion: true,
      child: KeepWordsText(
        line,
        textKey: const ValueKey('account-error'),
        style: MoveraPageText.notice.copyWith(
          color: MoveraTokens.of(context).danger,
        ),
      ),
    ),
  );

  /// [top]: right under the chips, whose touch area has 6 pt of the air.
  Widget _sectionHeader(_Section section, {required bool top}) => Padding(
    padding: EdgeInsets.fromLTRB(15.64, top ? 5.65 : 11.7, 15.64, 5.9),
    child: Semantics(
      header: true,
      child: Text(
        section == _Section.fresh ? tr.notifSectionNew : tr.notifSectionEarlier,
        key: ValueKey(
          section == _Section.fresh
              ? 'notifications-section-new'
              : 'notifications-section-earlier',
        ),
        style: MoveraPageText.section.copyWith(
          color: MoveraTokens.of(context).label,
        ),
      ),
    ),
  );

  Widget _pageTail(_TabList list) {
    if (!list.pageFailed) {
      return Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: CircularProgressIndicator(
            color: MoveraTokens.of(context).brand,
          ),
        ),
      );
    }
    return InkWell(
      key: const ValueKey('notifications-page-retry'),
      onTap: _retryPage,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: KeepWordsText(
                tr.notifPageFailed,
                style: MoveraPageText.notice.copyWith(
                  color: MoveraTokens.of(context).notice,
                ),
              ),
            ),
            Text(
              tr.retry,
              style: MoveraPageText.style(
                14.3,
                weight: FontWeight.w500,
                color: MoveraTokens.of(context).brandText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Step 6a: the notices of one ticket as one row (the newest, in its
/// place), unread when any of them is; rows without a ticket stay as they
/// are.
List<ServerNotification> collapseByTicket(List<ServerNotification> items) {
  final unread = <String>{
    for (final n in items)
      if (!n.read && n.ticketId != null) n.ticketId!,
  };
  final seen = <String>{};
  return [
    for (final n in items)
      if (n.ticketId == null)
        n
      else if (seen.add(n.ticketId!))
        unread.contains(n.ticketId) && n.read ? n.asUnread() : n,
  ];
}
