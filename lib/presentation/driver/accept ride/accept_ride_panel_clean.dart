part of 'accept_ride.dart';

class _CleanSheet extends StatelessWidget {
  const _CleanSheet({super.key, this.scrolls = false, required this.child});

  /// The child scrolls when large text leaves it too little room (not for a
  /// child that has its own list).
  final bool scrolls;
  final Widget child;

  static const TextStyle title = TextStyle(
    color: Color(0xFF111614),
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );
  static const TextStyle note = TextStyle(
    color: Color(0xFF8A9390),
    fontSize: 14,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DDDB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (scrolls)
                Flexible(child: SingleChildScrollView(child: child))
              else
                child,
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of a clean sheet: title, optional short line, chevron, and a
/// thin line under it. No icons.
class _CleanRow extends StatelessWidget {
  const _CleanRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.danger = false,
    this.last = false,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0xFFECEEEF))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: danger
                          ? const Color(0xFFC2453A)
                          : const Color(0xFF111614),
                      fontSize: 16.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF8A9390),
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFFB4BBB8),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

/// v0.18.186 (contract.json#cancelScreens; owner 2026-11-29 mockup-v1): one
/// cancel reason as a bordered row: icon box, title, detail line, radio.
/// "Räknas inte" only on the no-show: every give-back counts (L-c, owner
/// 2026-11-06), a no-show is not a cancel on the driver's record.
class _CancelReasonRow extends StatelessWidget {
  const _CancelReasonRow({
    super.key,
    required this.reason,
    required this.onTap,
  });

  final _TripCancellationReason reason;
  final VoidCallback onTap;

  /// Tap = this reason (the confirm sheet follows), so no row is preselected.
  static const bool selected = false;

  @override
  Widget build(BuildContext context) {
    final noShow = reason.code == CancelReasons.current.noShow.code;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? const Color(0xFF111111) : const Color(0xFFEDEEF0),
            width: 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F5F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: MoveraLineIcon(
                    mark: reason.icon,
                    size: 19,
                    color: const Color(0xFF111111),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          KeepWordsText(
                            reason.title,
                            style: const TextStyle(
                              color: Color(0xFF111111),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (noShow)
                            Container(
                              key: const ValueKey<String>(
                                'cancel-reason-not-counted',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF4F5F6),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                tr.doesnTCount,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF111111),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (reason.detail.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            reason.detail,
                            style: const TextStyle(
                              color: Color(0xFF7A8085),
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF111111)
                          : const Color(0xFFC9CDD1),
                      width: selected ? 6 : 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// v0.18.186: the grey info note of the cancel sheets.
class _CancelNoteBox extends StatelessWidget {
  const _CancelNoteBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: Color(0xFF3C4146),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: KeepWordsText(
              text,
              style: const TextStyle(
                fontSize: 12.8,
                height: 1.45,
                color: Color(0xFF3C4146),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pieces of the ride panel that belong to the wait.
extension _AcceptRideWaitPanel on _AcceptRideState {
  /// "I'm back at the pickup / stop" under the paused note.
  Widget _backButton({
    required Key key,
    required String label,
    required Future<void> Function() onTap,
  }) => HeightOrMore(
    width: double.infinity,
    height: 48,
    from: 1.2,
    child: OutlinedButton(
      key: key,
      onPressed: _stepBusy ? null : () => unawaited(onTap()),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF146B45),
        side: const BorderSide(color: Color(0xFF146B45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: ButtonLabel(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
  );

  Widget _waitPhaseChip({Key key = const ValueKey('active-ride-wait-phase')}) {
    final color = _waitBarColor;
    return InkWell(
      key: key,
      onTap: _openWaitingTime,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          _waitBarStatus,
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
