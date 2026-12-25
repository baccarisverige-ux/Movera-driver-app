import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/core/support/support_unsent_words.dart';
import 'package:movera/presentation/driver/support/newest_message_scroll.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_opening.dart';
import 'package:movera/presentation/driver/support/support_rating_panel.dart';
import 'package:movera/presentation/driver/support/support_trip_card.dart';
import 'package:movera/presentation/driver/support/support_words.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/movera_page.dart';

/// Job 19 N6: reads the page again when a push comes while the app is open
/// and when the driver comes back to the app. What is on the screen stays
/// until the new answer is there, and stays when the read fails.
mixin ReadsSupportAgain<T extends StatefulWidget> on State<T> {
  late final AppLifecycleListener _lifecycle;

  /// The reads are numbered: one that comes late never replaces a newer one.
  int asked = 0;
  int shown = 0;

  Future<void> readAgain();

  void _onPush() => unawaited(readAgain());

  /// False: the server did not answer.
  Future<bool> read<R>(
    Future<R> Function() load,
    void Function(Future<R> next) show,
  ) async {
    final number = ++asked;
    final R next;
    try {
      next = await load();
    } catch (_) {
      return false;
    }
    if (!mounted || number < shown) return true;
    shown = number;
    // Synchronous: no spinner, so the box he may be writing in stays.
    setState(() {
      show(SynchronousFuture<R>(next));
    });
    return true;
  }

  /// The page got something newer than every read so far (his own
  /// message). A read still under way is asked again.
  void replaced() {
    final underWay = asked > shown;
    shown = ++asked;
    if (underWay) unawaited(readAgain());
  }

  @override
  void initState() {
    super.initState();
    ForegroundNotices.instance.pushes.addListener(_onPush);
    _lifecycle = AppLifecycleListener(onResume: _onPush);
  }

  @override
  void dispose() {
    ForegroundNotices.instance.pushes.removeListener(_onPush);
    _lifecycle.dispose();
    super.dispose();
  }
}

/// One ticket as a chat (owner QO-1): Movera's answers and the driver's
/// messages, and a box to write again while the ticket is not closed.
class SupportConversation extends StatefulWidget {
  const SupportConversation({
    super.key,
    required this.ticketId,
    required this.tickets,
    this.sent,
    this.opening,
    this.clock,
  });

  final String ticketId;
  final ServerSupportTickets tickets;

  /// The conversation he has just opened by sending: shown at once, without
  /// asking the server for it again.
  final ServerTicket? sent;

  /// The page this conversation began on: it goes on here.
  final SupportOpening? opening;

  /// Today's clock; tests give a fixed one.
  final DateTime Function()? clock;

  /// An answer or a close comes with a push; without one the conversation he
  /// looks at is read again this often.
  static const readEvery = Duration(seconds: 20);

  /// While the server does not answer the pause doubles, up to this.
  static const readSlowest = Duration(minutes: 5);

  @override
  State<SupportConversation> createState() => _SupportConversationState();
}

class _SupportConversationState extends State<SupportConversation>
    with
        ReadsSupportAgain<SupportConversation>,
        SingleTickerProviderStateMixin {
  /// From the first message: his bubble, then the server's automatic answer.
  late final AnimationController? _story = widget.opening == null
      ? null
      : supportClock(this, 2.3);

  late Future<ServerTicket> _ticket = switch (widget.sent) {
    final sent? => SynchronousFuture(sent),
    null => widget.tickets.one(widget.ticketId),
  };
  Timer? _again;

  /// Reads in a row without an answer.
  int _noAnswer = 0;

  /// The trip as the server knows it (SC-2): the car, and the card of a
  /// conversation whose first message has no details.
  DriverTripDetails? _facts;
  String? _askedTrip;
  final _reply = TextEditingController();
  final _scroll = NewestMessageScroll();
  final _sendKey = SupportSendKey();
  bool _sending = false;
  String? _error;

  /// Step 6b: the server said the ticket is closed (409 ticket_closed or
  /// ticket_solved) while the driver wrote; what he typed stays shown.
  bool _closedOnSend = false;

  /// The stars he chose for the finished conversation; 0: none.
  int _stars = 0;

  /// A read was due while another page lay over this one.
  bool _readWhenBack = false;

  @override
  void initState() {
    super.initState();
    _story?.forward();
    _wait();
    unawaited(_readUnsent());
  }

  final _unsent = SupportUnsentWords();
  late final String _chatName = SupportUnsentWords.ticket(widget.ticketId);

  /// SC-9: what he wrote here and did not send; never over what he has
  /// begun to write.
  Future<void> _readUnsent() async {
    final kept = await _unsent.read(_chatName);
    if (!mounted) return;
    if (kept.isNotEmpty && _reply.text.isEmpty) {
      setState(() => _reply.text = kept);
    }
    _reply.addListener(_keepUnsent);
    _keepUnsent();
  }

  void _keepUnsent() => unawaited(_unsent.write(_chatName, _reply.text));

  /// The next quiet read: 20 s, slower while the server does not answer.
  void _wait() {
    _again?.cancel();
    final pause = SupportConversation.readEvery * (1 << _noAnswer.clamp(0, 4));
    _again = Timer(
      pause < SupportConversation.readSlowest
          ? pause
          : SupportConversation.readSlowest,
      () async {
        final state = WidgetsBinding.instance.lifecycleState;
        // A finished one too: support can open it again.
        if (!_sending &&
            (state == null || state == AppLifecycleState.resumed)) {
          await readAgain();
        }
        if (mounted) _wait();
      },
    );
  }

  void _lookUp(String? tripId) {
    if (tripId == null || tripId == _askedTrip) return;
    _askedTrip = tripId;
    unawaited(() async {
      // Not read: the card then has only what the conversation says.
      final facts = await widget.tickets.rideFacts(tripId);
      if (facts != null && mounted) setState(() => _facts = facts);
    }());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((ModalRoute.isCurrentOf(context) ?? true) && _readWhenBack) {
      _readWhenBack = false;
      unawaited(readAgain());
    }
  }

  @override
  void dispose() {
    _again?.cancel();
    _story?.dispose();
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static bool _ended(ServerTicket ticket) =>
      ticket.status == 'closed' || ticket.status == 'resolved';

  @override
  Future<void> readAgain() async {
    // v0.18.231: reading the ticket marks it read, so not while he cannot
    // see it.
    if (ModalRoute.of(context)?.isCurrent == false) {
      _readWhenBack = true;
      return;
    }
    final refused = _closedOnSend;
    late ServerTicket got;
    final answered = await read(
      () async => got = await widget.tickets.one(widget.ticketId),
      (next) {
        _ticket = next;
        // Asked on a page the server had closed, and open again.
        if (refused && !_ended(got)) _closedOnSend = false;
      },
    );
    _noAnswer = answered ? 0 : _noAnswer + 1;
  }

  /// The conversation did not load and he asks for it again.
  void _loadAgain() {
    // It may fail before the page listens to it; the page shows it then.
    final next = widget.tickets.one(widget.ticketId)..ignore();
    setState(() {
      _ticket = next;
    });
    shown = ++asked;
    _noAnswer = 0;
    _wait();
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final next = await widget.tickets.write(
        widget.ticketId,
        text,
        idempotencyKey: _sendKey.of(['write', text]),
      );
      // Also when he left the page meanwhile.
      unawaited(_unsent.write(_chatName, ''));
      if (!mounted) return;
      _sendKey.sent();
      _reply.clear();
      _scroll.showNewest();
      setState(() {
        _ticket = SynchronousFuture(next);
        _sending = false;
      });
      replaced();
    } on ApiError catch (error) {
      if (!mounted) return;
      final closed =
          error.statusCode == 409 &&
          (error.reason == 'ticket_closed' || error.reason == 'ticket_solved');
      // The card then says "Solved" or "Closed" too. Asked before the page
      // is marked: only a later read opens it again (see [readAgain]).
      if (closed) unawaited(readAgain());
      setState(() {
        _sending = false;
        _closedOnSend = closed;
        _error = closed ? null : tr.supportReplyFailed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = tr.supportReplyFailed;
      });
    }
  }

  /// v0.18.231 (owner 2026-12-22): stars and an optional comment once the
  /// conversation is finished.
  Future<void> _rate() async {
    final text = _reply.text.trim();
    final stars = _stars == 0 ? null : _stars;
    if ((stars == null && text.isEmpty) || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      ServerTicket next;
      try {
        next = await widget.tickets.comment(
          widget.ticketId,
          text,
          stars: stars,
          idempotencyKey: _sendKey.of(['comment', stars?.toString(), text]),
        );
      } on ApiError catch (error) {
        if (error.reason != 'feedback_given') rethrow;
        // Rated already, on another phone: show that.
        next = await widget.tickets.one(widget.ticketId);
      }
      unawaited(_unsent.write(_chatName, ''));
      if (!mounted) return;
      _sendKey.sent();
      _reply.clear();
      setState(() {
        _ticket = SynchronousFuture(next);
        _sending = false;
      });
      replaced();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = tr.supportReplyFailed;
      });
    }
  }

  /// driver-support-2 (3, 4). A message Movera started keeps its own rules:
  /// its subject as the title, the state under it, no card.
  List<Widget> _chat(ServerTicket ticket) {
    final first = ticket.messages.where((m) => !m.joined).firstOrNull;
    final read = ticket.fromMovera || first == null || first.fromSupport
        ? (words: first?.text ?? '', trip: null)
        : readSupportMessage(first.text);
    final tripId = read.trip?.tripId ?? ticket.tripId;
    if (!ticket.fromMovera) _lookUp(tripId);
    final facts = _facts?.tripId == tripId ? _facts : null;
    final (:title, :rest) = supportTicketTitle(ticket);
    final trip = switch ((read.trip, facts, tripId)) {
      (final said?, _, _) => SupportTrip(
        tripId: said.tripId,
        at: said.at,
        pickup: said.pickup,
        dropoff: said.dropoff,
        money: said.money,
        category: facts?.categoryText ?? '',
      ),
      (null, final facts?, _) => SupportTrip.ofDetails(facts),
      (null, null, final id?) => SupportTrip(tripId: id),
      _ => null,
    };
    return [
      if (widget.opening case final begun?)
        begun.top(_ended(ticket) ? liveTicketStatus(ticket.status) : '')
      else if (ticket.fromMovera)
        Text(
          liveTicketStatus(ticket.status),
          textAlign: TextAlign.center,
          style: MoveraPageText.style(15, color: MoveraPageColors.label),
        )
      else
        SupportTripCard(
          title: title,
          sub: rest,
          trip: trip,
          status: liveTicketStatus(ticket.status),
          now: (widget.clock ?? DateTime.now)(),
        ),
      if (widget.opening == null) const SizedBox(height: 6.8),
      for (final message in ticket.messages)
        if (message.joined)
          SupportJoinedLine(text: message.text, name: message.supportName)
        else if (widget.opening != null)
          _goesOn(
            message,
            first: identical(message, first),
            text: identical(message, first) ? read.words : message.text,
          )
        else
          SupportBubble(
            // The details stand on the card, not again in the bubble.
            text: identical(message, first) ? read.words : message.text,
            mine: !message.fromSupport,
            sender: _byMovera(ticket, message)
                ? const MoveraSenderLine()
                : null,
            under: supportMessageLine(
              message,
              name: !message.fromSupport || _byMovera(ticket, message)
                  ? null
                  : supportSenderName(message),
            ),
          ),
    ];
  }

  /// A message of a conversation that began on the writing page
  /// (driver-support-3): Movera beside the car, his own on the right.
  Widget _goesOn(
    ServerTicketMessage message, {
    required bool first,
    required String text,
  }) {
    if (message.fromSupport) {
      final greeting = message.auto == 'person_wrote';
      return SupportMoveraRow(
        text: text,
        under: greeting
            ? null
            : supportMessageLine(message, name: supportSenderName(message)),
        clock: greeting ? _story : null,
        pictureAt: .65,
        dotsAt: .75,
        bubbleAt: 1.83,
      );
    }
    return SupportPop(
      clock: first ? _story : null,
      at: 0,
      origin: Alignment.bottomRight,
      child: SupportBubble(
        text: text,
        mine: true,
        under: first ? null : supportMessageLine(message),
        opening: true,
      ),
    );
  }

  /// Its sender stands above the words (Movera's green "M").
  static bool _byMovera(ServerTicket ticket, ServerTicketMessage message) =>
      ticket.fromMovera && message.fromSupport && message.auto == null;

  @override
  Widget build(BuildContext context) => MoveraDialogTheme(
    child: FutureBuilder<ServerTicket>(
      future: _ticket,
      builder: (context, snapshot) {
        final ticket = snapshot.data;
        Widget page(Widget body) => MoveraPage(
          title:
              widget.opening?.title ??
              (ticket != null && ticket.fromMovera
                  ? ticket.subject
                  : tr.support),
          white: true,
          resizeToAvoidBottomInset: true,
          onBack: () => Navigator.of(context).maybePop(),
          onClose: () => closeMoveraPages(context),
          body: body,
        );
        if (snapshot.connectionState != ConnectionState.done) {
          return page(const Center(child: CircularProgressIndicator()));
        }
        if (ticket == null) {
          // The button and the words of Support's own list.
          final error = snapshot.error;
          return page(
            Center(
              child: MoveraInset(
                child: MoveraTextButton(
                  key: const ValueKey<String>('live-ticket-load-again'),
                  label: error is ApiError && error.neverReachedServer
                      ? tr.authErrOffline
                      : tr.supportCouldNotLoadRetry,
                  onTap: _loadAgain,
                ),
              ),
            ),
          );
        }
        const inset = EdgeInsets.fromLTRB(15.8, 18, 15.8, 16);
        final chat = _chat(ticket);
        final finished = _closedOnSend || _ended(ticket);
        // Owner 2026-11-02 "Can't write": solved and closed tickets take no
        // more messages; the driver opens a new ticket.
        if (finished && !ticket.fromMovera) {
          return page(
            LayoutBuilder(
              // From the end: the stars show under a long conversation too;
              // under a short one they stand at the bottom of the page.
              builder: (context, room) => SingleChildScrollView(
                reverse: true,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: room.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: inset,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: chat,
                        ),
                      ),
                      SupportRatingPanel(
                        ticket: ticket,
                        comment: _reply,
                        stars: _stars,
                        onStars: (stars) => setState(() {
                          _stars = stars;
                        }),
                        onSend: _sending ? null : _rate,
                        onNewTicket: _closedOnSend
                            ? () => Navigator.of(context).pop(true)
                            : null,
                        error: _error,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        // SC-14: one message is read from its beginning.
        _scroll.opensAtEnd =
            widget.opening != null ||
            ticket.messages.where((m) => !m.joined).length > 1;
        return page(
          SupportPageBody(
            scroll: _scroll,
            above: chat,
            // Step 6b: a message from Movera that Movera closed (or a send
            // the server refused as closed) ends with one line, no box.
            bottom: finished
                ? MoveraClosedLine(unsent: _reply.text.trim())
                : SupportComposer(
                    controller: _reply,
                    fieldKey: const ValueKey<String>('live-ticket-reply'),
                    sendKey: const ValueKey<String>('live-ticket-reply-send'),
                    onSend: _send,
                    busy: _sending,
                    error: _error,
                    greyWhenEmpty: widget.opening != null,
                  ),
          ),
        );
      },
    ),
  );
}

/// Step 6b: the sender of a message from Movera: Movera's green "M" and
/// "Movera" (mockup 2026-12-04).
class MoveraSenderLine extends StatelessWidget {
  const MoveraSenderLine({super.key});

  static const Color green = Color(0xFF1C6B45);

  @override
  Widget build(BuildContext context) => Row(
    key: const ValueKey<String>('live-ticket-sender-movera'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 18,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFFEAF5EF),
          shape: BoxShape.circle,
        ),
        child: const Text(
          'M',
          style: TextStyle(
            color: green,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(width: 6),
      const Text(
        'Movera',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

/// Step 6b: "Closed by Movera" in place of the reply box; [unsent] (what
/// the driver typed when the server said closed) stays visible.
class MoveraClosedLine extends StatelessWidget {
  const MoveraClosedLine({super.key, this.unsent = ''});

  final String unsent;

  @override
  Widget build(BuildContext context) => SafeArea(
    key: const ValueKey<String>('live-ticket-closed-by-movera'),
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (unsent.isNotEmpty)
            Container(
              key: const ValueKey<String>('live-ticket-unsent'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F2F4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SelectableText(unsent),
            ),
          Text(
            tr.supportClosedByMovera,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF6F7A80)),
          ),
        ],
      ),
    ),
  );
}
