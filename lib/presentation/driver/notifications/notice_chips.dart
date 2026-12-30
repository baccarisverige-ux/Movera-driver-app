import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/widgets/movera_page.dart';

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

/// The chips of the approved picture wnot1: white pills, the selected one
/// black; Meddelanden carries its red unread count (none at zero). Scrolls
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

  int _badge(NoticeTab tab) =>
      tab == NoticeTab.messages ? (counts?.of(NoticeGroup.messages) ?? 0) : 0;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: const ValueKey('notifications-chips'),
    scrollDirection: Axis.horizontal,
    // 11.7 pt above the pill; it is touched 6 pt above and below too.
    padding: const EdgeInsets.fromLTRB(15.64, 5.7, 15.64, 0),
    child: Row(
      children: [
        for (final (i, tab) in noticeTabs.indexed) ...[
          if (i > 0) const SizedBox(width: 5.2),
          _chip(context, tab),
        ],
      ],
    ),
  );

  Widget _chip(BuildContext context, NoticeTab tab) {
    final on = tab == selected;
    final badge = _badge(tab);
    return Semantics(
      selected: on,
      button: true,
      child: GestureDetector(
        key: ValueKey<String>('notifications-chip-${tab.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(tab),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6.05),
          constraints: const BoxConstraints(minHeight: 31.9),
          padding: const EdgeInsets.symmetric(horizontal: 11.1, vertical: 4),
          decoration: BoxDecoration(
            color: on
                ? MoveraTokens.of(context).text
                : MoveraTokens.of(context).surfaceRaised,
            borderRadius: BorderRadius.circular(40),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tab.label,
                style: MoveraPageText.style(
                  13.7,
                  weight: on ? FontWeight.w600 : FontWeight.w500,
                  color: on
                      ? MoveraTokens.of(context).surfaceRaised
                      : MoveraTokens.of(context).text,
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: 4.6),
                Container(
                  key: ValueKey<String>('notifications-chip-badge-${tab.name}'),
                  constraints: const BoxConstraints(
                    minWidth: 16.3,
                    minHeight: 16.3,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8493F),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: MoveraPageText.style(
                        10.4,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
