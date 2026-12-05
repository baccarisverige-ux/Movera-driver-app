import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/notice_groups.dart';

/// Job 4 step 5c: one chip of the notifications screen. Alla (no group)
/// asks for every row but the messages (`excludeGroup=messages`); the
/// others for their own group (contract v0.18.202).
enum NoticeTab {
  all(null),
  trips(NoticeGroup.trips),
  money(NoticeGroup.money),
  account(NoticeGroup.account),
  messages(NoticeGroup.messages);

  const NoticeTab(this.noticeGroup);

  final NoticeGroup? noticeGroup;

  List<NoticeGroup> get group =>
      noticeGroup == null ? const [] : [noticeGroup!];

  List<NoticeGroup> get excludeGroup =>
      noticeGroup == null ? const [NoticeGroup.messages] : const [];

  /// Alla in the app's words; the groups from the contract table.
  String get label => noticeGroup?.label ?? tr.filterAll;

  /// The chip's own empty state (Pengar's speaks of today).
  String get emptyText => switch (this) {
    all => tr.notifNone,
    trips => tr.notifEmptyTrips,
    money => tr.notifEmptyMoney,
    account => tr.notifEmptyAccount,
    messages => tr.notifEmptyMessages,
  };
}

/// The chips in their fixed order.
const List<NoticeTab> noticeTabs = NoticeTab.values;

/// The tab row (owner-approved mockup 2026-12-04): text tabs, the
/// selected one bold ink with a short green underline, the others grey;
/// Meddelanden carries its red unread count (none at zero). Scrolls
/// sideways when it does not fit (320 pt, large text).
class NoticeChips extends StatelessWidget {
  const NoticeChips({
    super.key,
    required this.selected,
    required this.onSelect,
    this.counts,
  });

  final NoticeTab selected;
  final ValueChanged<NoticeTab> onSelect;
  final NoticeUnreadCounts? counts;

  static const Color _ink = Color(0xFF111214);
  static const Color _grey = Color(0xFF8A9096);
  static const Color _green = Color(0xFF147A50);

  int _badge(NoticeTab tab) =>
      tab == NoticeTab.messages ? (counts?.of(NoticeGroup.messages) ?? 0) : 0;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('notifications-chips'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tab in noticeTabs)
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: _tab(tab),
            ),
        ],
      ),
    );
  }

  Widget _tab(NoticeTab tab) {
    final on = tab == selected;
    final badge = _badge(tab);
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        key: ValueKey<String>('notifications-chip-${tab.name}'),
        onTap: () => onSelect(tab),
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tab.label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                      color: on ? _ink : _grey,
                    ),
                  ),
                  if (badge > 0)
                    Transform.translate(
                      offset: const Offset(2, -9),
                      child: Container(
                        key: ValueKey<String>(
                          'notifications-chip-badge-${tab.name}',
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 17,
                          minHeight: 17,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD03A2B),
                          borderRadius: BorderRadius.circular(17),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (on)
                Container(
                  key: const ValueKey('notifications-tab-underline'),
                  height: 2.5,
                  width: 22,
                  decoration: const BoxDecoration(color: _green),
                )
              else
                const SizedBox(height: 2.5),
            ],
          ),
        ),
      ),
    );
  }
}
