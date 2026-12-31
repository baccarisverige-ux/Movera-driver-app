part of 'accept_ride.dart';

class _CleanSheet extends StatelessWidget {
  const _CleanSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MoveraTokens.of(context).surfaceRaised,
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
                    color: MoveraTokens.of(context).cleanHandle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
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
              : Border(
                  bottom: BorderSide(color: MoveraTokens.of(context).cleanLine),
                ),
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
                          ? MoveraTokens.of(context).cleanDanger
                          : MoveraTokens.of(context).cleanInk,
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
                        style: TextStyle(
                          color: MoveraTokens.of(context).cleanSub,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: MoveraTokens.of(context).cleanChevron,
              size: 22,
            ),
          ],
        ),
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
        foregroundColor: MoveraTokens.of(context).waitGreen,
        side: BorderSide(color: MoveraTokens.of(context).waitGreen),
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
