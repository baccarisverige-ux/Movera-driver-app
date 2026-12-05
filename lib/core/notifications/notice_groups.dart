import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/content/driver_app_texts.dart';

/// Contract v0.18.202 (`contract.json#driverNoticeGroups`, table
/// `fixtures/notice_groups.json`): the server sets each driver notice's
/// group; the app only reads it and never maps kinds itself. A row without
/// a group (an older server or row) shows under All only.
enum NoticeGroup {
  trips,
  money,
  account,
  messages;

  /// The group of a wire value; null for none or an unknown one.
  static NoticeGroup? parse(Object? value) {
    for (final group in values) {
      if (group.name == value) return group;
    }
    return null;
  }

  /// The tab label, as `fixtures/notice_groups.json#labels` (sv / en / fr;
  /// any other language reads English).
  String get label {
    final words = noticeGroupLabels[name]!;
    return words[DriverAppTexts.language] ?? words['en']!;
  }
}

/// `fixtures/notice_groups.json#labels` (contract v0.18.202), copied as is.
const noticeGroupLabels = <String, Map<String, String>>{
  'trips': {'sv': 'Resor', 'fr': 'Courses', 'en': 'Trips'},
  'money': {'sv': 'Pengar', 'fr': 'Argent', 'en': 'Money'},
  'account': {'sv': 'Konto', 'fr': 'Compte', 'en': 'Account'},
  'messages': {'sv': 'Meddelanden', 'fr': 'Messages', 'en': 'Messages'},
};

/// `NotificationUnreadCounts` (`GET /notifications/unread-counts`): the
/// bell badge ([important]) and the tab badges ([of]). A missing number
/// reads as 0.
class NoticeUnreadCounts {
  const NoticeUnreadCounts({
    this.total = 0,
    this.important = 0,
    this.byGroup = const {},
    this.ungrouped = 0,
  });

  factory NoticeUnreadCounts.fromJson(Map<String, dynamic> json) {
    int number(Object? value) => value is num && value > 0 ? value.toInt() : 0;
    final groups = json['byGroup'];
    return NoticeUnreadCounts(
      total: number(json['total']),
      important: number(json['important']),
      byGroup: {
        for (final group in NoticeGroup.values)
          group: groups is Map ? number(groups[group.name]) : 0,
      },
      ungrouped: number(json['ungrouped']),
    );
  }

  final int total;
  final int important;
  final Map<NoticeGroup, int> byGroup;
  final int ungrouped;

  int of(NoticeGroup group) => byGroup[group] ?? 0;
}

/// One page of `GET /notifications`: the rows and the cursor of the next
/// page (null = the last one).
class NoticePage {
  const NoticePage({required this.items, this.nextCursor});

  final List<ServerNotification> items;
  final String? nextCursor;
}
