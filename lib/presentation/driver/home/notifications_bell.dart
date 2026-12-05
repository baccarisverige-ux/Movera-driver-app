import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/widgets/map_control_button.dart';

/// Job 4 step 6c: the bell's badge: nothing at 0, the number for 1 to 10,
/// "+10" above.
String? bellBadgeText(int count) => count <= 0
    ? null
    : count > 10
    ? '+10'
    : '$count';

/// The bell on the Home map (contract v0.18.202): the badge is the
/// `important` unread count (`GET /notifications/unread-counts`, read by
/// [DriverAccountSession.refreshUnread]); a push that comes while the app
/// is open reads it again. A failed read keeps the last number.
class NotificationsBell extends StatefulWidget {
  const NotificationsBell({
    super.key,
    required this.session,
    required this.onTap,
    this.size = 48,
  });

  final DriverAccountSession session;
  final VoidCallback onTap;
  final double size;

  @override
  State<NotificationsBell> createState() => _NotificationsBellState();
}

class _NotificationsBellState extends State<NotificationsBell> {
  @override
  void initState() {
    super.initState();
    ForegroundNotices.instance.pushes.addListener(_onPush);
  }

  @override
  void dispose() {
    ForegroundNotices.instance.pushes.removeListener(_onPush);
    super.dispose();
  }

  void _onPush() => unawaited(widget.session.refreshUnread());

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.session.unreadNotifications,
      builder: (context, unread, _) {
        final text = bellBadgeText(unread);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            MapControlButton(
              key: const ValueKey<String>('home-notifications-bell'),
              tooltip: text != null
                  ? '${tr.notifications} · $text'
                  : tr.notifications,
              size: widget.size,
              onTap: widget.onTap,
              child: const Icon(
                Icons.notifications_none_rounded,
                color: Color(0xFF172027),
                size: 24,
              ),
            ),
            if (text != null)
              Positioned(
                right: -4,
                top: -4,
                child: IgnorePointer(
                  child: Container(
                    key: const ValueKey<String>('home-notifications-count'),
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD03A2B),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
