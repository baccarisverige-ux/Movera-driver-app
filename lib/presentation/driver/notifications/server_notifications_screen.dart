import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/presentation/driver/notifications/notice_source.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/scheduled rides/scheduled_rides.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/notifications/notice_chips.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/owned_route_exit.dart';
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

  _TabList get _list => _tabs[_tab]!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _counts = widget.account?.unreadCounts.value;
    _changes = _source.changes?..addListener(_onChanged);
    _reload();
  }

  @override
  void dispose() {
    _changes?.removeListener(_onChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) unawaited(_load(_tab));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  /// The list of the chip shown and the counts (pull to refresh, resume,
  /// back from a screen a row opened).
  Future<void> _reload() => Future.wait([_load(_tab), _loadCounts()]);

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
      if (!notice.read) notice.notificationId,
      if (ticket != null)
        for (final tab in _tabs.values)
          for (final item in tab.items)
            if (!item.read && item.ticketId == ticket) item.notificationId,
    };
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

  @override
  Widget build(BuildContext context) {
    // Owner-approved mockup 2026-12-04: no app bar, a big "Notiser"
    // title; a small back arrow above it is the way out (the mockup draws
    // none).
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: IconButton(
                key: const ValueKey('notifications-back'),
                tooltip: tr.back,
                onPressed: () => maybePopOwned(context),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: NoticeTile.ink,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
              child: Semantics(
                header: true,
                // One line: shrinks on a small phone with large text.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr.notifTitle,
                    key: const ValueKey('notifications-title'),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: NoticeTile.ink,
                    ),
                  ),
                ),
              ),
            ),
            NoticeChips(selected: _tab, counts: _counts, onSelect: _select),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final list = _list;
    final key = PageStorageKey<String>('notifications-list-${_tab.name}');
    if (!list.loaded && list.loading && list.error == null) {
      return const Center(
        child: CircularProgressIndicator(color: AccountStyle.ink),
      );
    }
    if (list.items.isEmpty) {
      final error = list.error;
      return RefreshIndicator(
        color: AccountStyle.ink,
        onRefresh: _reload,
        child: ListView(
          key: key,
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            Icon(
              _tab == NoticeTab.messages
                  ? Icons.chat_bubble_outline_rounded
                  : Icons.notifications_none_rounded,
              size: 40,
              color: AuthColors.muted.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text(
              error ?? _tab.emptyText,
              key: ValueKey(
                error == null
                    ? 'notifications-empty-${_tab.name}'
                    : 'notifications-empty',
              ),
              textAlign: TextAlign.center,
              style: AccountStyle.body(),
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              AccountButton(
                label: tr.retry,
                outlined: true,
                onPressed: _reload,
              ),
            ],
          ],
        ),
      );
    }
    final error = list.error;
    final now = DateTime.now();
    final rows = _tab == NoticeTab.messages
        ? collapseByTicket(list.items)
        : list.items;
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
      color: AccountStyle.ink,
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
            final String line => AccountErrorLine(line),
            final _Section section => _sectionHeader(section),
            final _TabList tail => _pageTail(tail),
            final ServerNotification notice => NoticeTile(
              data: _source.tile(notice),
              now: now,
              onTap: () => _open(notice),
            ),
            _ => const SizedBox.shrink(),
          },
        ),
      ),
    );
  }

  Widget _sectionHeader(_Section section) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 18, 24, 4),
    child: Text(
      section == _Section.fresh ? tr.notifSectionNew : tr.notifSectionEarlier,
      key: ValueKey(
        section == _Section.fresh
            ? 'notifications-section-new'
            : 'notifications-section-earlier',
      ),
      style: const TextStyle(
        fontSize: 14,
        color: NoticeTile.grey,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _pageTail(_TabList list) {
    if (!list.pageFailed) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: CircularProgressIndicator(color: AccountStyle.ink),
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
              child: Text(tr.notifPageFailed, style: AccountStyle.body()),
            ),
            Text(
              tr.retry,
              style: AuthText.urbanist(
                size: 14.5,
                weight: FontWeight.w700,
                color: AuthColors.green,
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
