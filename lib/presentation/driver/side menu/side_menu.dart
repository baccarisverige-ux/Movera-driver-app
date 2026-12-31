import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/presentation/driver/profile/app_version_line.dart';
import 'package:movera/presentation/driver/promotions/promotions_badge.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu_v1.dart';
import 'package:movera/presentation/driver/support/support_chat_card.dart';
import 'package:movera/widgets/initials_avatar.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/single_route_entry.dart';

export 'side_menu_v1.dart'
    show DriverMenuRoute, DriverSideMenuV1, MenuPhoto, driverMenuRouteForTest;

/// The main menu in the new design (wmenu5): a white page with the support
/// card, then two pages of rows the driver swipes between, with dots.
/// Same rows, words, keys and handlers as the menu before
/// ([DriverSideMenuV1], kept for Rule 21).
class DriverSideMenu extends StatefulWidget {
  const DriverSideMenu({
    super.key,
    this.isOnline = false,
    this.accountActive = true,
    this.dispatchRepository,
  });

  final bool isOnline;
  final bool accountActive;

  /// Scheduled rides claims open reservations through it.
  final DispatchRepository? dispatchRepository;

  @override
  State<DriverSideMenu> createState() => _DriverSideMenuState();
}

class _DriverSideMenuState extends State<DriverSideMenu> {
  final _pager = PageController();
  int _page = 0;

  /// The profile row's status line: the picture's grey #777C86 reads at
  /// 4.19:1 on white; today's ONLINE / OFFLINE word reads at 4.5:1 or more
  /// (driver-u170), so the nearest grey that keeps it: #70757F, 4.63:1
  /// ([MoveraTokens.textStatus]).
  static TextStyle _statusStyle(BuildContext context) => MoveraPageText.second
      .copyWith(color: MoveraTokens.of(context).textStatus);

  Route<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    moveraOpenMenus.remove(_route);
    _route = route;
    if (route != null) moveraOpenMenus[route] = () => _close(context);
  }

  @override
  void dispose() {
    moveraOpenMenus.remove(_route);
    _pager.dispose();
    super.dispose();
  }

  // The destination opens over the menu, so Back shows the menu again.
  void _open(BuildContext context, Widget page) {
    pushSingle(context, DriverMenuRoute(page), rootNavigator: true);
  }

  /// Back and X close the menu: the drawer when it is one, else its route.
  void _close(BuildContext outer) {
    final scaffold = Scaffold.maybeOf(outer);
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return;
    }
    Navigator.maybePop(outer);
  }

  /// G3-D1: a live build's count is the server's unread count, the same
  /// one Home shows; the demo counts its own list.
  static String? _unreadBadge(DriverAccountSession? session) =>
      driverUnreadBadge(session);

  void _openNotifications(BuildContext context, DriverAccountSession? session) {
    if (session != null) {
      _open(context, notificationsScreen(account: session));
      return;
    }
    _open(
      context,
      notificationsScreen(dispatchRepository: widget.dispatchRepository),
    );
  }

  static bool get _rated => DriverPerformanceConfig.current.rating != null;

  static String _personName(DriverAccountSession? session) {
    if (session == null) return 'Movera Driver';
    final name = session.account?.fullName.trim() ?? '';
    return name.isEmpty ? '—' : name;
  }

  static String _initials(DriverAccountSession? session) {
    if (session == null) return 'MD';
    final letters = initialsOf(session.account?.fullName ?? '');
    return letters.isEmpty ? '—' : letters;
  }

  @override
  Widget build(BuildContext context) {
    final outer = context;
    final session = accountSessionOf(context);
    return Drawer(
      key: const ValueKey<String>('driver-side-menu'),
      width: MediaQuery.sizeOf(context).width,
      elevation: 0,
      backgroundColor: MoveraTokens.of(context).surfaceRaised,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      // Its own navigator: the menu's page is not one of the pages the X
      // of a deeper page closes (that would close Home's ride route too).
      child: HeroControllerScope.none(
        child: Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => MoveraPage(
              title: tr.menu,
              white: true,
              onBack: () => _close(outer),
              onClose: () => _close(outer),
              body: _body(outer, session),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, DriverAccountSession? session) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        SupportChatCard(
          key: const ValueKey<String>('menu-support-card'),
          title: tr.supportChatTitle,
          link: tr.supportStartChat,
          onTap: () => _open(context, supportScreen()),
        ),
        const SizedBox(height: 22),
        Expanded(
          // Walk 2026-12-24, point 14: on the web page a mouse drags the
          // pages too (Flutter's default takes touch only).
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
            child: PageView(
              key: const ValueKey<String>('menu-pages'),
              controller: _pager,
              onPageChanged: (page) => setState(() => _page = page),
              children: [
                _list(0, 'driver-menu-list', [
                  _profileRow(context, session),
                  MoveraRow.thin(
                    icon: MoveraIcon.wallet,
                    title: tr.wallet,
                    onTap: () => _open(context, walletScreen()),
                  ),
                  MoveraRow.thin(
                    icon: MoveraIcon.history,
                    title: tr.rideHistory,
                    onTap: () => _open(context, rideHistoryScreen()),
                  ),
                  _notificationsRow(context, session),
                  MoveraRow.thin(
                    icon: MoveraIcon.calendar,
                    title: tr.scheduledRides,
                    onTap: () => _open(
                      context,
                      ScheduledRidesScreen(
                        dispatchRepository: widget.dispatchRepository,
                      ),
                    ),
                  ),
                ]),
                _list(1, 'driver-menu-list-2', [
                  MoveraRow.thin(
                    // The car-types icon of wmenu5 (wsup1.cjs TX), thin like the rest.
                    leading: SvgPicture.asset(
                      'assets/icons/car_types_thin.svg',
                      width: 24.1,
                      height: 24.1,
                    ),
                    title: tr.ridePreferences,
                    subtitle: tr.chooseCategoriesYouWantToReceive,
                    onTap: () => _open(context, const Preferences()),
                  ),
                  _campaignsRow(context, session),
                  MoveraRow.thin(
                    icon: MoveraIcon.stopwatch,
                    title: tr.drivingLogs,
                    onTap: () => _open(context, drivingLogsScreen()),
                  ),
                  MoveraRow.thin(
                    icon: MoveraIcon.settings,
                    title: tr.settings,
                    onTap: () => _open(context, settingsScreen()),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _list(int page, String key, List<Widget> rows) => ClipRect(
    child: CustomScrollView(
      key: PageStorageKey<String>(key),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // wmenu5: the dots stand under the rows.
            children: [
              MoveraThinList(children: rows),
              // The dots' 48-point touch row takes its middle from this gap,
              // so the dots stand where they stood (wmenu5).
              const SizedBox(height: 70 - (_dotTouch - _dotSize) / 2),
              _dots(),
            ],
          ),
        ),
        // The version at the very bottom of the page; when the rows fill the
        // page, after them.
        SliverFillRemaining(
          hasScrollBody: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: _versionBottom()),
              child: _still(page, const AppVersionLine()),
            ),
          ),
        ),
      ],
    ),
  );

  /// version-small-1.png: the line's middle 33 above the bottom edge, over
  /// iPhone's home line; above a taller bar of buttons (Android).
  double _versionBottom() {
    final bar = MediaQuery.paddingOf(context).bottom;
    return bar > 34 ? bar + 4 : 27.6;
  }

  /// Keeps [child] in its place on the screen while the pages are swiped:
  /// it goes back as far as its page has moved. Each page shows only the part
  /// inside itself (the ClipRect), so the two parts make one line.
  Widget _still(int page, Widget child) => AnimatedBuilder(
    animation: _pager,
    child: child,
    builder: (_, child) {
      final at = _pager.hasClients ? _pager.position : null;
      final moved = at != null && at.hasPixels && at.hasViewportDimension
          ? at.pixels - page * at.viewportDimension
          : 0.0;
      return Transform.translate(offset: Offset(moved, 0), child: child);
    },
  );

  static const double _dotSize = 6.5;
  static const double _dotTouch = 48;

  /// Walk 2026-12-24, point 14: each dot is a button to its page (the web
  /// page with a mouse had no other way to the second page). The look is
  /// the same; the touch areas lie over the dots.
  Widget _dots() => SizedBox(
    height: _dotTouch,
    child: Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: Row(
            key: const ValueKey<String>('menu-page-dots'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 2; i++)
                AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3.2),
                  width: i == _page ? 19.7 : _dotSize,
                  height: _dotSize,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? MoveraTokens.of(context).indicator
                        : MoveraTokens.of(context).switchOff,
                    borderRadius: BorderRadius.circular(3.25),
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 2; i++)
              Semantics(
                button: true,
                selected: i == _page,
                label: tr.positionOfCount(i + 1, 2),
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey<String>('menu-page-dot-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _pager.animateToPage(
                    i,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? const Duration(milliseconds: 1)
                        : const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                  ),
                  child: const SizedBox(width: _dotTouch, height: _dotTouch),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _badge(BuildContext context, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 1.5),
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).badge,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: MoveraPageText.style(13.5).copyWith(
        color: MoveraTokens.of(context).onBrand,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _notificationsRow(
    BuildContext context,
    DriverAccountSession? session,
  ) {
    Widget row() {
      final badge = _unreadBadge(session);
      return MoveraRow.thin(
        icon: MoveraIcon.bell,
        title: tr.notifications,
        trailing: badge == null ? null : _badge(context, badge),
        chevron: true,
        onTap: () => _openNotifications(context, session),
      );
    }

    if (session == null) return row();
    return ValueListenableBuilder<int>(
      valueListenable: session.unreadNotifications,
      builder: (context, _, _) => row(),
    );
  }

  /// On live the Campaigns row's NEW follows the server (BQ-V44), in the
  /// demo the screen's flag.
  Widget _campaignsRow(BuildContext context, DriverAccountSession? session) {
    Widget row(bool isNew) => MoveraRow.thin(
      icon: MoveraIcon.tag,
      title: LiveDriverServices.active ? tr.campaignsTitle : tr.promotions,
      trailing: isNew ? _badge(context, tr.orbNew) : null,
      chevron: true,
      onTap: () => _open(context, promotionsScreen()),
    );
    final live = LiveDriverServices.instance;
    if (live == null) {
      return row(session == null && PromotionsBadge.hasUnopened);
    }
    return CampaignsNewBadge(
      bonuses: live.bonuses,
      builder: (context, isNew) => row(isNew),
    );
  }

  Widget _profileRow(BuildContext context, DriverAccountSession? session) {
    Widget row() {
      final dot = Text(' · ', style: _statusStyle(context));
      final second = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Admin's Show rating off: no rating and no words in its place.
          if (DriverPerformanceConfig.current.showRating) ...[
            Semantics(
              label: DriverPerformanceConfig.current.isSample
                  ? tr.sampleRating(DriverPerformanceConfig.current.ratingLabel)
                  : _rated
                  ? '${tr.rating} ${DriverPerformanceConfig.current.ratingLabel}'
                  : tr.menuNewDriver,
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_rated) Text('★ ', style: _statusStyle(context)),
                  Text(
                    _rated
                        ? DriverPerformanceConfig.current.ratingLabel
                        : tr.menuNewDriver,
                    style: _statusStyle(context),
                  ),
                ],
              ),
            ),
            dot,
          ],
          KeepWordsText(
            widget.accountActive ? tr.active : tr.pending,
            textKey: const ValueKey<String>('menu-account-state'),
            style: _statusStyle(context),
          ),
          dot,
          KeepWordsText(
            widget.isOnline
                ? tr.swDriverOnlineStatusOnline
                : tr.swDriverOnlineStatusOffline,
            textKey: const ValueKey<String>('menu-live-status'),
            style: _statusStyle(context),
          ),
        ],
      );
      return KeyedSubtree(
        key: const ValueKey<String>('menu-profile-header'),
        child: MoveraRow.thin(
          titleKey: const ValueKey<String>('menu-profile-name'),
          leading: SizedBox(
            key: ValueKey<String>(
              widget.accountActive ? 'menu-ring-active' : 'menu-ring-pending',
            ),
            width: 27.7,
            height: 27.7,
            child: KeyedSubtree(
              key: const ValueKey<String>('menu-profile-avatar'),
              child: MenuPhoto(
                session: session,
                initials: Container(
                  decoration: BoxDecoration(
                    color: MoveraTokens.of(context).avatar,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _initials(session),
                    key: const ValueKey<String>('menu-profile-initials'),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.0),
                    style: MoveraPageText.style(10.5).copyWith(
                      color: MoveraTokens.of(context).onBrand,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          title: _personName(session),
          subtitleWidget: second,
          onTap: () => _open(context, driverProfileScreen()),
        ),
      );
    }

    // The name follows the account as it is read (L-a Q1).
    if (session == null) return row();
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => row(),
    );
  }
}

/// G3-D1: the Menu's unread count, the server's on a live build, the
/// demo's own list else; T18: the same on Home's quick pages tile. Null:
/// no badge.
String? driverUnreadBadge(DriverAccountSession? session) {
  final unread = session != null
      ? session.unreadNotifications.value
      : DriverNotificationFeed.instance.unread;
  if (unread == 0) return null;
  return unread > 99 ? '99+' : '$unread';
}
