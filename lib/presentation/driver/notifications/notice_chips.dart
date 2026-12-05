import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/notice_groups.dart';

const Color _ink = Color(0xFF111614);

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

/// The chip row: scrolls sideways when it does not fit (320 pt, large
/// text). Meddelanden carries its unread count (none at zero).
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

  int _badge(NoticeTab tab) =>
      tab == NoticeTab.messages ? (counts?.of(NoticeGroup.messages) ?? 0) : 0;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('notifications-chips'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
      child: Row(
        children: [
          for (final tab in noticeTabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _chip(tab),
            ),
        ],
      ),
    );
  }

  Widget _chip(NoticeTab tab) {
    final on = tab == selected;
    final badge = _badge(tab);
    return ChoiceChip(
      key: ValueKey<String>('notifications-chip-${tab.name}'),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tab.label),
          if (badge > 0) ...[
            const SizedBox(width: 6),
            Container(
              key: ValueKey<String>('notifications-chip-badge-${tab.name}'),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFD03A2B),
                borderRadius: BorderRadius.circular(18),
              ),
              alignment: Alignment.center,
              child: Text(
                badge > 99 ? '99+' : '$badge',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
      selected: on,
      showCheckmark: false,
      onSelected: (_) => onSelect(tab),
      selectedColor: _ink,
      backgroundColor: const Color(0xFFF2F4F5),
      side: BorderSide.none,
      labelStyle: TextStyle(
        color: on ? Colors.white : _ink,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
