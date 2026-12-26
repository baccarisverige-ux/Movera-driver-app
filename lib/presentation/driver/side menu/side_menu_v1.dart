import 'dart:async';
import 'dart:typed_data';

import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/widgets/initials_avatar.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/widgets/movera_radar_orb.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/presentation/driver/promotions/promotions_badge.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/large_text.dart';

class DriverSideMenuV1 extends StatelessWidget {
  const DriverSideMenuV1({
    super.key,
    this.isOnline = false,
    this.accountActive = true,
    this.dispatchRepository,
  });

  final bool isOnline;
  final bool accountActive;

  /// Scheduled rides claims open reservations through it.
  final DispatchRepository? dispatchRepository;

  static const Color _ink = Color(0xFF252E3A);
  static const Color _muted = Color(0xFF7D898F);
  static const Color _green = Color(0xFF19865C);
  static const Color _canvas = Colors.white;
  static const Color _gap = Color(0xFFF1F2F2);

  // Deliberately keep the Drawer open under the destination route.
  // When the driver presses Back, Flutter reveals the menu again instead of
  // dropping them directly onto the map.
  //
  // Uses a non-[PageRoute] so [HeroController] cannot park the page offstage
  // (which would make Back / [Navigator.pop] a no-op in widget tests).
  void _open(BuildContext context, Widget page) {
    pushSingle(context, DriverMenuRoute(page), rootNavigator: true);
  }

  /// G3-D1: a live build's count is the server's unread count, the same
  /// one the Home bell shows; the demo counts its own list.
  static String? _unreadBadge(DriverAccountSession? session) {
    final unread = session != null
        ? session.unreadNotifications.value
        : DriverNotificationFeed.instance.unread;
    if (unread == 0) {
      return null;
    }
    return unread > 99 ? '99+' : '$unread';
  }

  /// G3-D1: live builds open the server's list (`GET /notifications`),
  /// the same screen as the Home bell; the demo keeps its own list.
  void _openNotifications(BuildContext context, DriverAccountSession? session) {
    if (session != null) {
      _open(context, notificationsScreen(account: session));
      return;
    }
    // Job 4 step 5d: the same screen, filled with the demo's notices.
    _open(context, notificationsScreen(dispatchRepository: dispatchRepository));
  }

  /// L-a Q1 (owner 2026-11-06): a live build shows the driver's own first
  /// and last name from `GET /driver/profile`, "—" until it is read; the
  /// demo keeps its brand stand-in.
  /// The driver has a rating (the demo's sample always has one).
  static bool get _rated => DriverPerformanceConfig.current.rating != null;

  static String _personName(DriverAccountSession? session) {
    if (session == null) return 'Movera Driver';
    final name = session.account?.fullName.trim() ?? '';
    return name.isEmpty ? '—' : name;
  }

  /// The initials of [_personName]; "—" while a live name is unknown.
  static String _initials(DriverAccountSession? session) {
    if (session == null) return 'MD';
    final letters = initialsOf(session.account?.fullName ?? '');
    return letters.isEmpty ? '—' : letters;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final session = accountSessionOf(context);

    return Drawer(
      key: const ValueKey<String>('driver-side-menu'),
      width: width * 0.90,
      elevation: 0,
      backgroundColor: _canvas,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      child: ColoredBox(
        color: _canvas,
        child: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // The name follows the account as it is read (L-a Q1).
                  if (session == null)
                    _buildHeader(context)
                  else
                    ListenableBuilder(
                      listenable: session,
                      builder: (context, _) => _buildHeader(context),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const PageStorageKey<String>('driver-menu-list'),
                padding: const EdgeInsets.only(bottom: 14),
                physics: const ClampingScrollPhysics(),
                children: [
                  _groupGap(),
                  _sectionLabel(tr.driver2),
                  _menuCard(
                    children: [
                      _MenuAction(
                        asset: AppAssets.menuProfile,
                        title: tr.profile,
                        subtitle: tr.accountVehicleAndDocuments,
                        onTap: () => _open(context, driverProfileScreen()),
                      ),
                      _MenuAction(
                        asset: AppAssets.menuWallet,
                        title: tr.wallet,
                        subtitle: tr.earningsAndWeeklyPayouts,
                        onTap: () => _open(context, walletScreen()),
                      ),
                      _MenuAction(
                        asset: AppAssets.menuHistory,
                        title: tr.rideHistory,
                        subtitle: tr.completedAndPreviousRides,
                        onTap: () => _open(context, rideHistoryScreen()),
                      ),
                      // Q31: ride alerts, demand and account messages.
                      _MenuAction(
                        asset: AppAssets.solarBellBing,
                        badge: _unreadBadge(session),
                        title: tr.notifications,
                        subtitle: tr.rideAlertsDemandAndAccount,
                        onTap: () => _openNotifications(context, session),
                      ),
                    ],
                  ),
                  _groupGap(),
                  _sectionLabel(tr.work),
                  _workMenu(
                    context,
                    session,
                    (campaignsNew) => _menuCard(
                      children: [
                        _MenuAction(
                          asset: AppAssets.menuScheduledRide,
                          highlight: true,
                          title: tr.scheduledRides,
                          subtitle: tr.reservationsAndAcceptedTrips,
                          onTap: () => _open(
                            context,
                            ScheduledRidesScreen(
                              dispatchRepository: dispatchRepository,
                            ),
                          ),
                        ),
                        _MenuAction(
                          asset: AppAssets.navMenuBranch,
                          title: tr.ridePreferences,
                          subtitle: tr.chooseCategoriesYouWantToReceive,
                          onTap: () => _open(context, const Preferences()),
                        ),
                        _MenuAction(
                          asset: AppAssets.menuTag,
                          // G3-D6: "NEW" only for an unopened campaign; on
                          // live the server's isNew (BQ-V44).
                          badge: campaignsNew ? tr.orbNew : null,
                          title: LiveDriverServices.active
                              ? tr.campaignsTitle
                              : tr.promotions,
                          subtitle: tr.bonusesAndCampaignOffers,
                          onTap: () => _open(context, promotionsScreen()),
                        ),
                        _MenuAction(
                          asset: AppAssets.menuTimer,
                          title: tr.drivingLogs,
                          subtitle: tr.hoursOnlineAndRestRules,
                          onTap: () => _open(context, drivingLogsScreen()),
                        ),
                      ],
                    ),
                  ),
                  _groupGap(),
                  _sectionLabel(tr.supportApp),
                  _menuCard(
                    children: [
                      _MenuAction(
                        asset: AppAssets.menuSupport,
                        title: tr.support,
                        subtitle: tr.messagesAndSupportTickets,
                        onTap: () => _open(context, supportScreen()),
                      ),
                      _MenuAction(
                        asset: AppAssets.menuSettings,
                        title: tr.settings,
                        subtitle: tr.appAndDriverSettings,
                        onTap: () => _open(context, settingsScreen()),
                      ),
                    ],
                  ),
                  // Audit 2026-11-01: the status card scrolls with the list
                  // so it can never cover "Support" / "Settings" on short
                  // phones (it used to be pinned under the list).
                  _groupGap(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(14, 0, 14, bottomInset + 12),
                    child: _buildMoveraFooter(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final session = accountSessionOf(context);
    const orange = Color(0xFFF08C2B);
    const green = Color(0xFF1FA463);
    final statusColor = isOnline
        ? MoveraRadarOrb.onlineGreen
        : const Color(0xFF8A9390);
    // The pill's word in a darker tone of its tint: 4.5:1 or more.
    final statusInk = isOnline
        ? const Color(0xFF1C6B45)
        : const Color(0xFF5F6B72);
    final statusText = isOnline ? tr.menuOnline : tr.menuOffline;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 310;
        final photo = compact ? 60.0 : 72.0;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 20,
            16,
            compact ? 10 : 16,
            10,
          ),
          child: Row(
            children: [
              // The ring tells the account state: orange while pending or on
              // hold, white once active.
              InkWell(
                key: const ValueKey<String>('menu-profile-avatar'),
                onTap: () => _open(context, driverProfileScreen()),
                customBorder: const CircleBorder(),
                child: Container(
                  key: ValueKey<String>(
                    accountActive ? 'menu-ring-active' : 'menu-ring-pending',
                  ),
                  height: photo,
                  width: photo,
                  padding: const EdgeInsets.all(3.5),
                  decoration: BoxDecoration(
                    color: accountActive ? Colors.white : orange,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(
                          0xFF172027,
                        ).withValues(alpha: accountActive ? 0.18 : 0.10),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  // Owner 2026-11-29: the driver's own sign-up photo when he
                  // added one; else his initials (also while it loads).
                  child: MenuPhoto(
                    session: session,
                    initials: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF1C2421),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      // Job 35: the initials stand in for the photo: held at
                      // text 1.5 so they stay inside their circle.
                      child: Text(
                        _initials(session),
                        key: const ValueKey<String>('menu-profile-initials'),
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.5),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 19 : 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: compact ? 10 : 16),
              Expanded(
                child: InkWell(
                  key: const ValueKey<String>('menu-profile-header'),
                  onTap: () => _open(context, driverProfileScreen()),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _personName(session),
                          key: const ValueKey<String>('menu-profile-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFF111614),
                            fontSize: compact ? 19 : 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 7),
                        // Wraps to two lines when the drawer is narrow.
                        Wrap(
                          spacing: compact ? 10 : 16,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // The same rating as Home (UI-10): the demo's
                            // sample, a live driver's real one (G3-D2).
                            // BQ-V15 (owner driver-g12.md:4): "New driver"
                            // until the first rating.
                            // Admin's Show rating off: nothing here.
                            if (DriverPerformanceConfig.current.showRating)
                              Semantics(
                                label: DriverPerformanceConfig.current.isSample
                                    ? tr.sampleRating(
                                        DriverPerformanceConfig
                                            .current
                                            .ratingLabel,
                                      )
                                    : _rated
                                    ? '${tr.rating} ${DriverPerformanceConfig.current.ratingLabel}'
                                    : tr.menuNewDriver,
                                excludeSemantics: true,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_rated) ...const [
                                      Icon(
                                        Icons.star_rounded,
                                        size: 16,
                                        color: Color(0xFF111614),
                                      ),
                                      SizedBox(width: 4),
                                    ],
                                    Flexible(
                                      child: Text(
                                        _rated
                                            ? DriverPerformanceConfig
                                                  .current
                                                  .ratingLabel
                                            : tr.menuNewDriver,
                                        style: const TextStyle(
                                          color: Color(0xFF111614),
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 8,
                                  width: 8,
                                  decoration: BoxDecoration(
                                    color: accountActive ? green : orange,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    accountActive ? tr.active : tr.pending,
                                    key: const ValueKey<String>(
                                      'menu-account-state',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: accountActive
                                          ? green
                                          : const Color(0xFFB8661A),
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: compact ? 6 : 8),
              Container(
                key: const ValueKey<String>('menu-live-status'),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 8 : 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isOnline
                      ? statusColor.withValues(alpha: 0.10)
                      : const Color(0xFFF1F2F2),
                  borderRadius: BorderRadius.circular(99),
                ),
                // Round 4: "EN LIGNE" / "HORS LIGNE" are longer than
                // "ONLINE"; the pill keeps its size and the word shrinks.
                constraints: BoxConstraints(maxWidth: compact ? 64 : 84),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    compact ? (isOnline ? tr.orbOn : tr.orbOff) : statusText,
                    maxLines: 1,
                    style: TextStyle(
                      color: statusInk,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: compact ? 0.4 : 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 8, 4),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF9AA4A9),
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.15,
        ),
      ),
    );
  }

  Widget _groupGap() {
    return Container(
      height: 8,
      margin: const EdgeInsets.only(top: 8, bottom: 6),
      color: _gap,
    );
  }

  /// The Work card; on live the Campaigns row's NEW follows the server
  /// (BQ-V44 `GET /driver/bonuses` isNew), in the demo the screen's flag.
  Widget _workMenu(
    BuildContext context,
    DriverAccountSession? session,
    Widget Function(bool campaignsNew) card,
  ) {
    final live = LiveDriverServices.instance;
    if (live == null) {
      return card(session == null && PromotionsBadge.hasUnopened);
    }
    return CampaignsNewBadge(
      bonuses: live.bonuses,
      builder: (context, isNew) => card(isNew),
    );
  }

  Widget _menuCard({required List<_MenuAction> children}) {
    return Column(
      children: [for (final action in children) _buildMenuAction(action)],
    );
  }

  Widget _buildMenuAction(_MenuAction action) =>
      Builder(builder: (context) => _buildMenuActionIn(context, action));

  Widget _buildMenuActionIn(BuildContext context, _MenuAction action) {
    // Job 35: from text 1.6 the badge goes under the subtitle, so the title
    // keeps the width of the row and never breaks inside a word.
    final badgeUnder = isLargeText(context);
    Widget badge() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE0474C),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        action.badge!,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: action.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 11, 18, 11),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                height: 30,
                child: action.highlight
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: _green,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: action.asset.endsWith('.png')
                              ? Image.asset(
                                  action.asset,
                                  width: 21,
                                  height: 21,
                                  color: Colors.white,
                                )
                              : SvgPicture.asset(
                                  action.asset,
                                  width: 19,
                                  height: 19,
                                  colorFilter: const ColorFilter.mode(
                                    Colors.white,
                                    BlendMode.srcIn,
                                  ),
                                ),
                        ),
                      )
                    : Center(
                        child: SvgPicture.asset(
                          action.asset,
                          width: 25,
                          height: 25,
                          colorFilter: const ColorFilter.mode(
                            Color(0xFF3B4246),
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeepWordsText(
                      action.title,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      action.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    if (action.badge != null && badgeUnder) ...[
                      const SizedBox(height: 6),
                      badge(),
                    ],
                  ],
                ),
              ),
              if (action.badge != null && !badgeUnder) ...[
                const SizedBox(width: 8),
                badge(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMoveraFooter() {
    final ready = accountActive;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(
        color: _gap,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            height: 32,
            width: 32,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.local_taxi_rounded,
              color: _green,
              size: 18,
            ),
          ),
          const SizedBox(width: 9),
          const Expanded(
            child: KeepWordsText(
              'Movera Driver',
              style: TextStyle(
                color: _ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            ready ? tr.menuReady : tr.menuPending,
            style: TextStyle(
              color: ready ? _green : const Color(0xFFB9801F),
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuAction {
  const _MenuAction({
    required this.asset,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
    this.badge,
  });

  final String asset;

  /// The one coloured icon in the menu (green tile).
  final bool highlight;

  /// Small red pill after the text, e.g. "NEW".
  final String? badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

/// The side menu's own route, for tests (e.g. the online strip tap).
@visibleForTesting
Route<void> driverMenuRouteForTest(Widget page) => DriverMenuRoute(page);

class DriverMenuRoute extends ModalRoute<void> {
  DriverMenuRoute(this.page);

  final Widget page;

  @override
  bool get opaque => true;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return DriverPageTop(child: page);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    );
  }
}

/// The menu header's photo: the sign-up photo through the same loader and
/// cache as Profile ([DriverAccountRepository.profilePhotoBytes]), else
/// [initials] (no photo, rejected, still loading, or the demo).
class MenuPhoto extends StatefulWidget {
  const MenuPhoto({super.key, required this.session, required this.initials});

  final DriverAccountSession? session;
  final Widget initials;

  @override
  State<MenuPhoto> createState() => MenuPhotoState();
}

class MenuPhotoState extends State<MenuPhoto> {
  Uint8List? _photo;
  String? _photoFor;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(MenuPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    _read();
  }

  void _read() {
    final live = widget.session;
    if (live == null) return;
    final key = [
      for (final d in live.account?.documents ?? const <DocumentSummary>[])
        if (d.type == 'profile_photo') '${d.documentId}:${d.status}',
    ].join(',');
    if (key == _photoFor) return;
    _photoFor = key;
    if (key.isEmpty) {
      _photo = null;
      return;
    }
    unawaited(
      live.repository.profilePhotoBytes(live.account).then((bytes) {
        if (mounted && _photoFor == key) setState(() => _photo = bytes);
      }, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    if (photo == null) return widget.initials;
    return Container(
      key: const ValueKey<String>('menu-profile-photo'),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2421),
        shape: BoxShape.circle,
        image: DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover),
      ),
    );
  }
}
