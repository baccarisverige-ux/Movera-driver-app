import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/movera_page.dart';

/// The end of a finished conversation (contract v0.18.231
/// `supportDesk.feedback`, owner 2026-12-22): 1 to 5 stars, an optional
/// comment and Send; afterwards the given stars and a thank-you.
class SupportRatingPanel extends StatelessWidget {
  const SupportRatingPanel({
    super.key,
    required this.ticket,
    required this.comment,
    required this.stars,
    required this.onStars,
    required this.onSend,
    this.onNewTicket,
    this.error,
  });

  final ServerTicket ticket;
  final TextEditingController comment;

  /// 0: no star chosen.
  final int stars;
  final ValueChanged<int> onStars;

  /// Null while a send is under way.
  final VoidCallback? onSend;

  /// Only on a ticket that closed while he was writing.
  final VoidCallback? onNewTicket;
  final String? error;

  static OutlineInputBorder _box(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    final given = ticket.feedbackStars;
    // Movera black and green, never the default purple.
    return MoveraDialogTheme(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EC))),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15.8, 12.8, 15.8, 0),
            child: _panel(given),
          ),
        ),
      ),
    );
  }

  Widget _panel(int? given) => Column(
    key: const ValueKey<String>('live-ticket-closed'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // The automatic "finished" message already says it.
      if (!ticket.messages.any((m) => m.auto == 'finished'))
        // Job 14: the note names the button that exists ("Write to
        // Movera" on the Support page), in its own words.
        Container(
          margin: const EdgeInsets.only(bottom: 12.8),
          padding: const EdgeInsets.symmetric(horizontal: 13.7, vertical: 10.3),
          decoration: BoxDecoration(
            color: MoveraPageColors.body,
            borderRadius: BorderRadius.circular(14.5),
          ),
          child: Text(
            tr.supportTicketClosedWhere(tr.supportWriteToMovera),
            style: MoveraPageText.style(
              13.2,
              line: 18,
              color: MoveraPageColors.notice,
            ),
          ),
        ),
      if (ticket.feedback != null) ...[
        if (given != null) SupportStars(stars: given),
        Text(
          given == null ? tr.supportCommentThanks : tr.supportRatingThanks,
          key: const ValueKey<String>('live-ticket-comment-done'),
          textAlign: TextAlign.center,
          style: MoveraPageText.style(14.5),
        ),
      ] else ...[
        Text(
          tr.supportRatingTitle,
          textAlign: TextAlign.center,
          style: MoveraPageText.style(15.8, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SupportStars(stars: stars, onChanged: onStars),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('live-ticket-comment'),
          controller: comment,
          maxLength: 2000,
          minLines: 1,
          maxLines: 4,
          style: MoveraPageText.style(15),
          decoration: InputDecoration(
            hintText: tr.supportCommentHint,
            hintStyle: MoveraPageText.style(15, color: MoveraPageColors.second),
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            enabledBorder: _box(const Color(0xFFC3C8CD)),
            focusedBorder: _box(MoveraDialogTheme.ink),
          ),
        ),
        if (error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(error, style: const TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 12),
        // Job 14: off until there is a star or a text (a send with
        // neither did nothing).
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: comment,
          builder: (context, value, _) => FilledButton(
            key: const ValueKey<String>('live-ticket-comment-send'),
            onPressed: stars > 0 || value.text.trim().isNotEmpty
                ? onSend
                : null,
            child: Text(
              tr.supportReplySend,
              style: const TextStyle(fontFamily: MoveraPageText.family),
            ),
          ),
        ),
      ],
      if (onNewTicket case final onNewTicket?) ...[
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey<String>('live-ticket-new-again'),
          onPressed: onNewTicket,
          child: Text(
            tr.supportNewTicket,
            style: const TextStyle(fontFamily: MoveraPageText.family),
          ),
        ),
      ],
    ],
  );
}

/// Five stars as on the trip rating; read-only without [onChanged].
class SupportStars extends StatelessWidget {
  const SupportStars({super.key, required this.stars, this.onChanged});

  final int stars;
  final ValueChanged<int>? onChanged;

  static const Color _on = Color(0xFFF2A12E);
  static const Color _off = Color(0xFFC3C8CD);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var n = 1; n <= 5; n++)
        Semantics(
          button: onChanged != null,
          selected: n <= stars,
          label: tr.g8StarLabel(n),
          child: InkResponse(
            key: ValueKey<String>('live-ticket-star-$n'),
            onTap: onChanged == null ? null : () => onChanged!(n),
            radius: 24,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: SvgPicture.asset(
                n <= stars ? AppAssets.offerStar : AppAssets.solarStar,
                width: 32,
                height: 32,
                colorFilter: ColorFilter.mode(
                  n <= stars ? _on : _off,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
