import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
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

  @override
  Widget build(BuildContext context) {
    final given = ticket.feedbackStars;
    // Movera black and green, never the default purple.
    return MoveraDialogTheme(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: SupportColours.of(context).panel,
          boxShadow: SupportLook.footShadow,
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 17.3, 16, 0),
            child: _panel(context, given),
          ),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, int? given) => Column(
    key: const ValueKey<String>('live-ticket-closed'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // The automatic "finished" message already says it.
      if (!ticket.messages.any((m) => m.auto == 'finished'))
        // Job 14: the note names the button that exists ("Write to
        // Movera" on the Support page), in its own words.
        Padding(
          padding: const EdgeInsets.only(bottom: 12.7),
          child: Text(
            tr.supportTicketClosedWhere(tr.supportWriteToMovera),
            textAlign: TextAlign.center,
            style: SupportLook.text(
              13,
              line: 18,
              color: SupportColours.of(context).meta,
            ),
          ),
        ),
      if (ticket.feedback != null) ...[
        if (given != null) SupportStars(stars: given),
        Text(
          given == null ? tr.supportCommentThanks : tr.supportRatingThanks,
          key: const ValueKey<String>('live-ticket-comment-done'),
          textAlign: TextAlign.center,
          style: SupportLook.text(14.5, color: SupportColours.of(context).ink),
        ),
      ] else ...[
        Text(
          tr.supportRatingTitle,
          textAlign: TextAlign.center,
          style: SupportLook.text(
            17.3,
            weight: FontWeight.w700,
            spacing: -.3,
            color: SupportColours.of(context).ink,
          ),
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
          style: SupportLook.text(
            15,
            spacing: -.13,
            color: SupportColours.of(context).ink,
          ),
          decoration: supportFieldLook(
            context,
            tr.supportCommentHint,
            height: 42.7,
          ),
        ),
        if (error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error,
              style: TextStyle(color: SupportColours.of(context).error),
            ),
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
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              shape: const StadiumBorder(),
              backgroundColor: SupportColours.of(context).send,
              foregroundColor: SupportColours.of(context).blue,
              disabledBackgroundColor: SupportColours.of(context).rateOffGround,
              disabledForegroundColor: SupportColours.of(context).rateOffInk,
              textStyle: SupportLook.text(
                15,
                weight: FontWeight.w500,
                color: SupportColours.of(context).ink,
              ),
            ),
            child: Text(tr.supportReplySend),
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
                  n <= stars
                      ? SupportColours.of(context).starOn
                      : SupportColours.of(context).starOff,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
