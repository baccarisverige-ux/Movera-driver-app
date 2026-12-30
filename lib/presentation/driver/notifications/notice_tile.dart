import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/presentation/driver/notifications/support_conversations.dart';
import 'package:movera/presentation/driver/support/support_words.dart';
import 'package:movera/styles/movera_map_palette.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

const Color _ink = Color(0xFF111614);
const Color _green = Color(0xFF1C6B45);

/// The mark of a notice: a solid grey icon of the driver pages (approved
/// picture wnot1).
@immutable
class NoticeMark {
  const NoticeMark.icon(this.icon);

  final MoveraIcon icon;

  @override
  bool operator ==(Object other) => other is NoticeMark && other.icon == icon;

  @override
  int get hashCode => icon.hashCode;
}

/// The colours of a notice's mark.
typedef NoticeTone = ({Color ink, Color tint});

const NoticeTone _blue = (ink: Color(0xFF1F5FAE), tint: Color(0xFFEAF2FC));
const NoticeTone _orange = (ink: Color(0xFFB4441E), tint: Color(0xFFFDF0EA));
const NoticeTone _amber = (ink: Color(0xFF9B6B24), tint: Color(0xFFFFF6E6));
const NoticeTone _greenTone = (ink: _green, tint: Color(0xFFEAF5EF));
const NoticeTone _grey = (ink: _ink, tint: Color(0xFFF2F4F5));

/// Job 4 step 5b: the mark of a server notice, by its group first (contract
/// v0.18.202 `Notification.group`), then by its kind; a row without a group
/// (an older server) by its kind as before.
NoticeMark noticeMark({NoticeGroup? group, required String kind}) {
  switch (group) {
    case NoticeGroup.messages:
      return const NoticeMark.icon(MoveraIcon.letter);
    case NoticeGroup.trips:
      return NoticeMark.icon(
        _warning(kind) ? MoveraIcon.dangerTriangle : _tripIcon(kind),
      );
    case NoticeGroup.money:
      return NoticeMark.icon(switch (kind) {
        'driver_pay_movera' ||
        BankDetailsWire.approvedNotice ||
        BankDetailsWire.refusedNotice => MoveraIcon.card,
        _ => MoveraIcon.wallet,
      });
    case NoticeGroup.account:
      return NoticeMark.icon(switch (kind) {
        'signed_in_elsewhere' => MoveraIcon.shieldWarning,
        BankDetailsWire.approvedNotice ||
        BankDetailsWire.refusedNotice => MoveraIcon.card,
        'vehicle_approved' => MoveraIcon.checkCircle,
        'fleet_invitation' || 'fleet_membership' => MoveraIcon.buildings2,
        _ when kind.endsWith('_changed') => MoveraIcon.shieldCheck,
        _ => MoveraIcon.documentText,
      });
    case null:
      return NoticeMark.icon(switch (kind) {
        _ when _warning(kind) => MoveraIcon.dangerTriangle,
        'driver_refund_taken' || 'payout_sent' => MoveraIcon.wallet,
        'driver_pay_movera' ||
        BankDetailsWire.approvedNotice ||
        BankDetailsWire.refusedNotice => MoveraIcon.card,
        'fleet_invitation' ||
        'fleet_membership' ||
        'vehicle_approved' ||
        'vehicle_rejected' ||
        'vehicle_blocked' => MoveraIcon.buildings2,
        'document_expiring' ||
        'document_expired' ||
        'document_approved' ||
        'document_rejected' ||
        'finish_sign_up' => MoveraIcon.documentText,
        'support_reply' => MoveraIcon.letter,
        _ when kind.startsWith('reservation_') => MoveraIcon.calendar,
        _ => MoveraIcon.bell,
      });
  }
}

bool _warning(String kind) =>
    kind == 'driver_trip_update' ||
    kind == 'heading_not_to_rider' ||
    kind == 'reservation_taken_back' ||
    kind == 'trip_taken_back';

MoveraIcon _tripIcon(String kind) => switch (kind) {
  _ when kind.contains('cancel') => MoveraIcon.closeCircle,
  'reservation_reminder' => MoveraIcon.alarm,
  'reservation_leave_now' => MoveraIcon.routing2,
  _ => MoveraIcon.calendar,
};

NoticeTone _serverTone(NoticeGroup? group, String kind) => switch (group) {
  NoticeGroup.trips => _warning(kind) ? _amber : _blue,
  NoticeGroup.money => _greenTone,
  NoticeGroup.account =>
    kind == 'document_expiring' ||
            kind == 'document_expired' ||
            kind == 'signed_in_elsewhere'
        ? _amber
        : _greenTone,
  NoticeGroup.messages => (ink: _green, tint: const Color(0xFFF2F4F5)),
  null => _warning(kind) ? _amber : _grey,
};

NoticeTone _demoTone(DriverNoticeKind kind) => switch (kind.group) {
  DriverNoticeGroup.rideAlerts => _blue,
  DriverNoticeGroup.demand => _orange,
  DriverNoticeGroup.account =>
    kind == DriverNoticeKind.documentExpiring ||
            kind == DriverNoticeKind.scheduledPaused
        ? _amber
        : _greenTone,
};

/// Contract v0.18.202 `data.deviceName` (signed_in_elsewhere): the other
/// phone before the server's text, unless the text names it already.
String _withDevice(ServerNotification notice) {
  final device = notice.deviceName;
  if (device == null || notice.body.contains(device)) return notice.body;
  return notice.body.isEmpty ? device : '$device · ${notice.body}';
}

/// What one notice row shows (job 4 step 5b): the same tile for the
/// server's rows and the demo's.
@immutable
class NoticeTileData {
  const NoticeTileData({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    required this.unread,
    required this.mark,
    required this.tone,
    this.important = false,
    this.area,
    this.actionLabel,
    this.short = false,
  });

  /// A server notice (`GET /notifications`).
  factory NoticeTileData.server(ServerNotification notice) => NoticeTileData(
    id: notice.notificationId,
    title: notice.title.isEmpty && notice.isRefundTaken
        ? tr.noticeRefundTakenTitle
        : notice.title.isEmpty && notice.riderPaysInCar
        ? tr.noticePaysInCarTitle
        : notice.title,
    body: notice.body.isEmpty && notice.isRefundTaken
        ? tr.noticeRefundTakenBody
        : notice.body.isEmpty && notice.riderPaysInCar && notice.amount != null
        ? tr.noticePaysInCarBody(notice.amount!.formatted)
        : _withDevice(notice),
    at: notice.at,
    unread: !notice.read,
    short: SupportConversations.isRow(notice),
    important: notice.important,
    // Decision 122: the mark and colour of cash, not of a trip that ended.
    mark: notice.riderPaysInCar
        ? const NoticeMark.icon(MoveraIcon.banknote)
        : noticeMark(group: notice.group, kind: notice.kind),
    tone: notice.riderPaysInCar
        ? _greenTone
        : _serverTone(notice.group, notice.kind),
  );

  /// A demo notice ([fresh]: new since the list opened).
  factory NoticeTileData.demo(DriverNotice notice, {required bool fresh}) =>
      NoticeTileData(
        id: notice.id,
        title: notice.title,
        body: notice.body,
        at: notice.at,
        unread: fresh,
        mark: NoticeMark.icon(noticeIcon(notice.kind)),
        tone: _demoTone(notice.kind),
        area: notice.area,
        actionLabel: notice.actionLabel,
      );

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final bool unread;
  final bool important;
  final NoticeMark mark;
  final NoticeTone tone;
  final DemandArea? area;
  final String? actionLabel;

  /// A support conversation: the start of the text only (all of it is in
  /// the chat).
  final bool short;

  @override
  bool operator ==(Object other) =>
      other is NoticeTileData &&
      other.id == id &&
      other.title == title &&
      other.body == body &&
      other.at == at &&
      other.unread == unread &&
      other.important == important &&
      other.mark == mark &&
      other.tone == tone &&
      other.area == area &&
      other.actionLabel == actionLabel &&
      other.short == short;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    body,
    at,
    unread,
    important,
    mark,
    tone,
    area,
    actionLabel,
    short,
  );
}

/// "Just now" (wnot2), "12 min ago", "3 h ago", "Yesterday", "4 days ago".
String noticeTimeLabel(DateTime at, DateTime now) {
  final ago = now.difference(at);
  if (ago.inMinutes < 1) {
    return tr.justNow;
  }
  if (ago.inMinutes < 60) {
    return tr.minutesAgo(ago.inMinutes);
  }
  if (ago.inHours < 24) {
    return tr.hoursAgo(ago.inHours);
  }
  // Calendar days, not 24 h spans: 26 h back at 01:00 is two days ago.
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  if (days <= 1) {
    return tr.yesterday;
  }
  return tr.daysAgo(days);
}

/// The icon of each kind.
MoveraIcon noticeIcon(DriverNoticeKind kind) => switch (kind) {
  DriverNoticeKind.newScheduledRide => MoveraIcon.calendar,
  DriverNoticeKind.exclusiveOffer => MoveraIcon.bolt,
  DriverNoticeKind.scheduledReminder => MoveraIcon.alarm,
  DriverNoticeKind.leaveNow => MoveraIcon.routing2,
  DriverNoticeKind.highDemand => MoveraIcon.graphUp,
  DriverNoticeKind.event => MoveraIcon.mapPoint,
  DriverNoticeKind.documentExpiring => MoveraIcon.documentText,
  DriverNoticeKind.documentApproved => MoveraIcon.documentText,
  DriverNoticeKind.restOver => MoveraIcon.clockCircle,
  DriverNoticeKind.scheduledPaused => MoveraIcon.moonSleep,
  DriverNoticeKind.payoutSent => MoveraIcon.wallet,
  DriverNoticeKind.bonusProgress => MoveraIcon.medalRibbonStar,
};

/// The time on the right (owner-approved mockup 2026-12-04): the clock
/// time today, "Igår" yesterday, the short weekday ("Mån") within the last
/// days, else the date ("28 nov").
String noticeClockLabel(DateTime at, DateTime now) {
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  if (days <= 0) return DriverDates.time(at);
  if (days == 1) return tr.notifYesterday;
  String clean(String text) {
    final bare = text.endsWith('.') ? text.substring(0, text.length - 1) : text;
    return bare;
  }

  if (days < 6) {
    final day = clean(DriverDates.weekdayShort(at));
    return day.isEmpty ? day : day[0].toUpperCase() + day.substring(1);
  }
  return clean(DriverDates.dayMonth(at));
}

/// One notice row of the approved picture wnot1: the grey icon with a red
/// dot while unread, the title (bold ink; grey once read) with how long ago
/// on the right, the text below; the demo's area map and button under it.
/// It draws the lines of its white band: above the [first] row, under the
/// [last] one and between two rows from the text.
class NoticeTile extends StatelessWidget {
  const NoticeTile({
    super.key,
    required this.data,
    required this.now,
    required this.onTap,
    this.onAction,
    this.first = true,
    this.last = true,
  });

  final NoticeTileData data;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback? onAction;
  final bool first;
  final bool last;

  static const Color ink = MoveraPageColors.ink;
  static const Color readTitle = MoveraPageColors.notice;
  static const Color grey = MoveraPageColors.second;
  static const Color dot = Color(0xFFE8493F);

  /// The support list's dot (live_support_inbox.dart).
  static const Color dotNormal = Color(0xFF147A50);

  static const double _textLeft = 58.65;

  @override
  Widget build(BuildContext context) {
    final area = data.area;
    final k = MoveraTokens.of(context);
    // A support conversation says the date and the time, as Support's list.
    final when = data.short
        ? supportRowTime(data.at, now)
        : noticeTimeLabel(data.at, now);
    final large = isLargeText(context);
    final title = KeepWordsText(
      data.title,
      style: MoveraPageText.style(
        15.3,
        weight: data.unread ? FontWeight.w600 : FontWeight.w500,
        color: data.unread ? k.text : k.notice,
        line: 20.2,
        spacing: -.2,
      ),
    );
    final time = Text(
      when,
      key: ValueKey<String>('notification-time-${data.id}'),
      style: MoveraPageText.style(12.06, color: k.textSecond),
    );
    final line = BorderSide(color: k.bandLine, width: .98);
    return Semantics(
      key: ValueKey<String>('notice-${data.id}'),
      button: true,
      label: '${data.title}. ${data.body}. $when',
      onTap: onTap,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            top: first ? line : BorderSide.none,
            bottom: last ? line : BorderSide.none,
          ),
        ),
        child: Material(
          color: k.surfaceRaised,
          child: InkWell(
            key: ValueKey<String>('notification-${data.id}'),
            onTap: onTap,
            child: Stack(
              children: [
                if (!first)
                  Positioned(
                    left: _textLeft,
                    right: 15.64,
                    top: 0,
                    height: .98,
                    child: ColoredBox(color: k.line),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15.64,
                    vertical: 11.4,
                  ),
                  child: Row(
                    children: [
                      _mark(context),
                      const SizedBox(width: 15.6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (large) ...[
                              title,
                              time,
                            ] else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Expanded(child: title),
                                  const SizedBox(width: 6.5),
                                  time,
                                ],
                              ),
                            KeepWordsText(
                              data.body,
                              maxLines: data.short ? (large ? 4 : 2) : null,
                              overflow: data.short
                                  ? TextOverflow.ellipsis
                                  : null,
                              style: MoveraPageText.style(
                                13.36,
                                color: data.unread ? k.notice : k.textSecond,
                                line: 18.25,
                              ),
                            ),
                            if (area != null) ...[
                              const SizedBox(height: 10),
                              DemandAreaMap(area: area),
                            ],
                            if (data.actionLabel case final label?)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: MoveraPillButton(
                                  key: ValueKey<String>(
                                    'notice-action-${data.id}',
                                  ),
                                  label: label,
                                  kind: MoveraButtonKind.white,
                                  onTap: onAction ?? onTap,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The icon; unread: the red dot with its white ring at the top right.
  Widget _mark(BuildContext context) => Stack(
    key: ValueKey<String>('notification-mark-${data.id}'),
    clipBehavior: Clip.none,
    children: [
      MoveraPageIcon(data.mark.icon),
      if (data.unread)
        Positioned(
          left: 18.9,
          top: -5.9,
          child: Container(
            key: ValueKey<String>('notification-unread-${data.id}'),
            width: 11.7,
            height: 11.7,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
              border: Border.all(
                color: MoveraTokens.of(context).surfaceRaised,
                width: 1.95,
              ),
            ),
          ),
        ),
    ],
  );
}

/// A small drawn map of a demand area: the zone in red, the water and a
/// few streets around it. It is a picture, not a live map.
class DemandAreaMap extends StatelessWidget {
  const DemandAreaMap({super.key, required this.area});

  final DemandArea area;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr.mapOfArea(area.name),
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 112,
          width: double.infinity,
          child: Stack(
            children: [
              const Positioned.fill(
                child: CustomPaint(painter: _AreaMapPainter()),
              ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: const [
                      BoxShadow(color: Color(0x1A000000), blurRadius: 6),
                    ],
                  ),
                  child: Text(
                    area.name,
                    style: const TextStyle(
                      color: MoveraMapPalette.label,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AreaMapPainter extends CustomPainter {
  const _AreaMapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Movera map colours (MoveraMapPalette): near-white land, grey blocks,
    // a park with a path, water, grey streets and one darker highway.
    canvas.drawRect(Offset.zero & size, Paint()..color = MoveraMapPalette.land);
    final blocks = Paint()..color = MoveraMapPalette.building;
    for (final block in [
      Rect.fromLTWH(w * 0.08, h * 0.04, w * 0.16, h * 0.11),
      Rect.fromLTWH(w * 0.47, h * 0.06, w * 0.14, h * 0.12),
      Rect.fromLTWH(w * 0.1, h * 0.27, w * 0.15, h * 0.13),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(block, const Radius.circular(2)),
        blocks,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.74, h * 0.06, w * 0.2, h * 0.3),
        const Radius.circular(8),
      ),
      Paint()..color = MoveraMapPalette.park,
    );
    canvas.drawLine(
      Offset(w * 0.77, h * 0.1),
      Offset(w * 0.91, h * 0.3),
      MoveraMapPalette.footpath(1.5),
    );
    final water = Path()
      ..moveTo(0, h * 0.72)
      ..quadraticBezierTo(w * 0.25, h * 0.58, w * 0.48, h * 0.7)
      ..quadraticBezierTo(w * 0.7, h * 0.82, w, h * 0.62)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(water, Paint()..color = MoveraMapPalette.water);
    final street = MoveraMapPalette.street(4);
    canvas
      ..drawLine(
        Offset(w * 0.05, h * 0.2),
        Offset(w * 0.95, h * 0.32),
        MoveraMapPalette.mainStreet(4),
      )
      ..drawLine(Offset(w * 0.3, 0), Offset(w * 0.42, h * 0.66), street)
      ..drawLine(Offset(w * 0.7, 0), Offset(w * 0.62, h * 0.78), street);
    MoveraMapPalette.drawHighway(
      canvas,
      Path()
        ..moveTo(0, h * 0.48)
        ..lineTo(w, h * 0.44),
      4,
    );
    final center = Offset(w * 0.52, h * 0.4);
    canvas
      ..drawCircle(center, h * 0.34, Paint()..color = const Color(0x33E0474C))
      ..drawCircle(
        center,
        h * 0.34,
        Paint()
          ..color = const Color(0xFFE0474C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..drawCircle(center, 5, Paint()..color = const Color(0xFFE0474C));
  }

  @override
  bool shouldRepaint(_AreaMapPainter oldDelegate) => false;
}
