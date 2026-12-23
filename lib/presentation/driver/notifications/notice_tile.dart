import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/styles/movera_map_palette.dart';

const Color _ink = Color(0xFF111614);
const Color _green = Color(0xFF1C6B45);

/// The round mark of a notice: a Solar icon, or a letter (Movera's green
/// "M" on a message from Movera, mockup 2026-12-04).
@immutable
class NoticeMark {
  const NoticeMark.icon(String this.asset) : monogram = null;
  const NoticeMark.letter(String this.monogram) : asset = null;

  final String? asset;
  final String? monogram;

  @override
  bool operator ==(Object other) =>
      other is NoticeMark && other.asset == asset && other.monogram == monogram;

  @override
  int get hashCode => Object.hash(asset, monogram);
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
      return kind == 'movera_message'
          ? const NoticeMark.letter('M')
          : const NoticeMark.icon(AppAssets.solarChatRoundDots);
    case NoticeGroup.trips:
      return NoticeMark.icon(
        _warning(kind) ? AppAssets.solarDangerTriangle : _tripIcon(kind),
      );
    case NoticeGroup.money:
      return NoticeMark.icon(
        kind == 'driver_pay_movera'
            ? AppAssets.solarCard
            : AppAssets.solarWallet,
      );
    case NoticeGroup.account:
      return NoticeMark.icon(switch (kind) {
        'signed_in_elsewhere' => AppAssets.solarShieldUser,
        'document_approved' || 'vehicle_approved' => AppAssets.solarCheckCircle,
        'fleet_invitation' || 'fleet_membership' => AppAssets.solarBuildings2,
        _ when kind.endsWith('_changed') => AppAssets.solarShieldUser,
        _ => AppAssets.solarDocumentText,
      });
    case null:
      return NoticeMark.icon(switch (kind) {
        _ when _warning(kind) => AppAssets.solarDangerTriangle,
        'driver_refund_taken' || 'payout_sent' => AppAssets.solarWallet,
        'driver_pay_movera' => AppAssets.solarCard,
        'fleet_invitation' ||
        'fleet_membership' ||
        'vehicle_approved' ||
        'vehicle_rejected' ||
        'vehicle_blocked' => AppAssets.solarBuildings2,
        'document_expiring' ||
        'document_expired' ||
        'document_approved' ||
        'document_rejected' ||
        'finish_sign_up' => AppAssets.solarDocumentText,
        'support_reply' => AppAssets.solarChatRoundDots,
        _ when kind.startsWith('reservation_') => AppAssets.solarCalendarMark,
        _ => AppAssets.solarBellBing,
      });
  }
}

bool _warning(String kind) =>
    kind == 'driver_trip_update' ||
    kind == 'heading_not_to_rider' ||
    kind == 'reservation_taken_back' ||
    kind == 'trip_taken_back';

String _tripIcon(String kind) => switch (kind) {
  _ when kind.contains('cancel') => AppAssets.solarClose,
  'reservation_reminder' => AppAssets.solarAlarm,
  'reservation_leave_now' => AppAssets.solarRouting2,
  _ => AppAssets.solarCalendarMark,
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
    important: notice.important,
    // Decision 122: the mark and colour of cash, not of a trip that ended.
    mark: notice.riderPaysInCar
        ? const NoticeMark.icon(AppAssets.solarWadOfMoney)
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
      other.actionLabel == actionLabel;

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
  );
}

/// "Now", "12 min ago", "3 h ago", "Yesterday", "4 days ago".
String noticeTimeLabel(DateTime at, DateTime now) {
  final ago = now.difference(at);
  if (ago.inMinutes < 1) {
    return tr.now;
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

/// The Solar icon of each kind.
String noticeIcon(DriverNoticeKind kind) => switch (kind) {
  DriverNoticeKind.newScheduledRide => AppAssets.solarCalendarMark,
  DriverNoticeKind.exclusiveOffer => AppAssets.solarBolt,
  DriverNoticeKind.scheduledReminder => AppAssets.solarAlarm,
  DriverNoticeKind.leaveNow => AppAssets.solarRouting2,
  DriverNoticeKind.highDemand => AppAssets.solarGraphUp,
  DriverNoticeKind.event => AppAssets.solarMapPointWave,
  DriverNoticeKind.documentExpiring => AppAssets.solarDocumentText,
  DriverNoticeKind.documentApproved => AppAssets.solarCheckCircle,
  DriverNoticeKind.restOver => AppAssets.solarClockCircle,
  DriverNoticeKind.scheduledPaused => AppAssets.solarPauseCircle,
  DriverNoticeKind.payoutSent => AppAssets.solarWallet,
  DriverNoticeKind.bonusProgress => AppAssets.solarMedalRibbonStar,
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

/// One notice row as the owner-approved mockup draws it (2026-12-04): a
/// monochrome mark on a light-grey circle (Movera's "M" green), the title
/// (bold ink while unread, grey once read), the dot (red when important,
/// green otherwise) and the time on the right, the text below; the demo's
/// area map and button under it.
class NoticeTile extends StatelessWidget {
  const NoticeTile({
    super.key,
    required this.data,
    required this.now,
    required this.onTap,
    this.onAction,
  });

  final NoticeTileData data;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback? onAction;

  static const Color ink = Color(0xFF111214);
  static const Color grey = Color(0xFF8A9096);
  static const Color green = Color(0xFF147A50);
  static const Color markTint = Color(0xFFF1F4F2);
  static const Color dotNormal = green;
  static const Color dotImportant = Color(0xFFE0474C);

  @override
  Widget build(BuildContext context) {
    final area = data.area;
    final when = noticeClockLabel(data.at, now);
    final titleColor = data.unread ? ink : grey;
    return Semantics(
      key: ValueKey<String>('notice-${data.id}'),
      button: true,
      label: '${data.title}. ${data.body}. $when',
      onTap: onTap,
      child: InkWell(
        key: ValueKey<String>('notification-${data.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                key: ValueKey<String>('notification-mark-${data.id}'),
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: markTint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: data.mark.asset != null
                    ? SvgPicture.asset(
                        data.mark.asset!,
                        width: 22,
                        height: 22,
                        colorFilter: const ColorFilter.mode(
                          ink,
                          BlendMode.srcIn,
                        ),
                      )
                    : ExcludeSemantics(
                        child: Text(
                          data.mark.monogram!,
                          style: const TextStyle(
                            color: green,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            data.title,
                            style: TextStyle(
                              color: titleColor,
                              fontSize: 17,
                              fontWeight: data.unread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (data.unread)
                          Container(
                            key: ValueKey<String>(
                              'notification-unread-${data.id}',
                            ),
                            margin: const EdgeInsets.only(
                              left: 8,
                              right: 6,
                              top: 7,
                            ),
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: data.important ? dotImportant : dotNormal,
                              shape: BoxShape.circle,
                            ),
                          )
                        else
                          const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            when,
                            key: ValueKey<String>(
                              'notification-time-${data.id}',
                            ),
                            style: const TextStyle(
                              color: grey,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.body,
                      style: const TextStyle(
                        color: grey,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (area != null) ...[
                      const SizedBox(height: 10),
                      DemandAreaMap(area: area),
                    ],
                    if (data.actionLabel case final label?) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        key: ValueKey<String>('notice-action-${data.id}'),
                        onPressed: onAction ?? onTap,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ink,
                          side: const BorderSide(color: Color(0xFFD5D9DB)),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(label),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
