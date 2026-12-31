import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/core/support/support_unsent_words.dart';
import 'package:movera/presentation/driver/support/newest_message_scroll.dart';
import 'package:movera/presentation/driver/support/support_ai.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/presentation/driver/support/support_opening.dart';
import 'package:movera/presentation/driver/support/support_rating_panel.dart';
import 'package:movera/presentation/driver/support/support_top_bar.dart';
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

  /// While the AI writes (contract 0.18.323): its answer takes seconds.
  static const readWhileAiWrites = Duration(seconds: 3);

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

  /// The key of his Yes or No, and whether the last one was not taken.
  final _answerKey = SupportSendKey();
  bool _answerFailed = false;

  /// The newest ticket says that the AI writes.
  bool _aiWrites = false;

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
    _follow(_ticket);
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

  /// The pace of the quiet reads follows the newest ticket.
  void _follow(Future<ServerTicket> next) => unawaited(
    next.then((ticket) {
      if (!mounted || next != _ticket || ticket.aiWrites == _aiWrites) return;
      _aiWrites = ticket.aiWrites;
      _wait();
    }, onError: (_) {}),
  );

  /// The next quiet read: 20 s (3 s while the AI writes), slower while the server does not answer.
  void _wait() {
    _again?.cancel();
    final every = _aiWrites
        ? SupportConversation.readWhileAiWrites
        : SupportConversation.readEvery;
    final pause = every * (1 << _noAnswer.clamp(0, 4));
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
        _follow(next);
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
    _follow(next);
  }

  /// Yes or No to the server's open question: once for each question.
  Future<void> _answer(ServerTicket ticket, String question, bool yes) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
      _answerFailed = false;
    });
    try {
      final next = await widget.tickets.answer(
        widget.ticketId,
        question,
        yes: yes,
        // A later question may get the same answer: that is another one.
        idempotencyKey: _answerKey.of([
          question,
          '$yes',
          '${ticket.messages.length}',
        ]),
      );
      if (!mounted) return;
      _answerKey.sent();
      _scroll.showNewest();
      setState(() {
        _ticket = SynchronousFuture(next);
        _sending = false;
      });
      _follow(_ticket);
      replaced();
    } catch (error) {
      if (!mounted) return;
      // Not open any more: what the server has now says why.
      final over =
          error is ApiError &&
          error.statusCode == 409 &&
          const {
            'ticket_not_asked',
            'ticket_closed',
            'ticket_solved',
          }.contains(error.reason);
      setState(() {
        _sending = false;
        _answerFailed = !over;
      });
      if (over) await readAgain();
    }
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
      _answerFailed = false;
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
      _follow(_ticket);
      replaced();
    } on ApiError catch (error) {
      if (!mounted) return;
      final closed =
          error.statusCode == 409 &&
          (error.reason == 'ticket_closed' || error.reason == 'ticket_solved');
      // Asked before the page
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

  /// The card, then every message of the server's list in its order; the day
  /// stands over the first message of each day (the phone's day). A message
  /// Movera started has its subject on the card.
  List<Widget> _chat(ServerTicket ticket, {required bool finished}) {
    final first = ticket.messages.where((m) => !m.joined).firstOrNull;
    final read = ticket.fromMovera || first == null || first.fromSupport
        ? (words: first?.text ?? '', trip: null)
        : readSupportMessage(first.text);
    final opening = widget.opening;
    final now = (widget.clock ?? DateTime.now)();
    var day = opening?.day;
    return [
      opening?.top ?? _card(ticket, read.trip, now),
      SupportGrows(
        clock: _story,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final message in ticket.messages) ...[
              if (message.at case final at?
                  when day == null || !DateUtils.isSameDay(at, day))
                SupportDateLine(DriverDates.wholeDay(day = at, now)),
              if (message.joined)
                SupportSystemLine(message.text)
              else
                _message(
                  ticket,
                  message,
                  // The details stand on the card, not again in the bubble.
                  text: identical(message, first) ? read.words : message.text,
                  first: identical(message, first),
                ),
            ],
            if (!finished && ticket.aiWrites)
              SupportPop(
                clock: _story,
                at: .75,
                child: const SupportAiWrites(),
              ),
            if (ticket.aiQuestion case final question? when !finished)
              SupportYesNo(
                onAnswer: _sending
                    ? null
                    : (yes) => unawaited(_answer(ticket, question, yes)),
              ),
            if (finished)
              SupportSystemLine(
                liveTicketStatus('closed'),
                textKey: const ValueKey<String>('support-chat-ended'),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _card(ServerTicket ticket, SupportTrip? said, DateTime now) {
    final tripId = said?.tripId ?? ticket.tripId;
    if (!ticket.fromMovera) _lookUp(tripId);
    final facts = _facts?.tripId == tripId ? _facts : null;
    return SupportTripCard(
      topic: ticket.fromMovera
          ? ticket.subject
          : supportTicketTitle(ticket).title,
      trip: ticket.fromMovera
          ? null
          : switch ((said, facts, tripId)) {
              (final said?, final facts?, _) => said.withTimes(facts),
              (final said?, null, _) => said,
              (null, final facts?, _) => SupportTrip.ofDetails(facts),
              (null, null, final id?) => SupportTrip(tripId: id),
              _ => null,
            },
      now: now,
    );
  }

  Widget _message(
    ServerTicket ticket,
    ServerTicketMessage message, {
    required String text,
    required bool first,
  }) {
    final time = supportMessageTime(message);
    // Movera's automatic answer to the message he has just sent.
    if (_story != null && message.auto == 'person_wrote') {
      return SupportMoveraRow(
        text: text,
        time: time,
        clock: _story,
        dotsAt: .75,
        bubbleAt: 1.83,
      );
    }
    if (message.byAi) {
      final parts = message.parts;
      return Semantics(
        container: true,
        liveRegion: identical(message, ticket.messages.last),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, part) in parts.indexed)
              SupportBubble(
                text: part,
                mine: false,
                above: i == 0 ? 11.3 : 4.7,
                time: i == parts.length - 1 ? time : null,
              ),
          ],
        ),
      );
    }
    return SupportPop(
      clock: first ? _story : null,
      at: 0,
      origin: Alignment.bottomRight,
      child: SupportBubble(
        text: text,
        mine: !message.fromSupport,
        sender: _byMovera(ticket, message) ? const MoveraSenderLine() : null,
        time: time,
        // It is in the server's answer.
        sent: !message.fromSupport,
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
          title: tr.supportMovera,
          header: SupportTopBar(
            person: ticket == null ? null : supportPerson(ticket),
            ai: ticket == null ? null : supportAiName(ticket),
            aiWrites: ticket?.aiWrites ?? false,
          ),
          white: true,
          resizeToAvoidBottomInset: true,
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
        final finished = _closedOnSend || _ended(ticket);
        final chat = _chat(ticket, finished: finished);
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
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: supportInset,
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
                    error:
                        _error ??
                        (_answerFailed && ticket.aiQuestion != null
                            ? tr.supportReplyFailed
                            : null),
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

  /// Dark mode G5: SupportColours.moveraMark (light 1C6B45 as before).
  static Color get green => SupportColours.light.moveraMark;

  @override
  Widget build(BuildContext context) => Row(
    key: const ValueKey<String>('live-ticket-sender-movera'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 18,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: SupportColours.of(context).moveraMarkGround,
          shape: BoxShape.circle,
        ),
        child: Text(
          'M',
          style: TextStyle(
            color: SupportColours.of(context).moveraMark,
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
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey<String>('live-ticket-closed-by-movera'),
    decoration: BoxDecoration(
      color: SupportColours.of(context).panel,
      boxShadow: SupportLook.footShadow,
    ),
    child: SafeArea(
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
                  color: SupportColours.of(context).field,
                  borderRadius: BorderRadius.circular(15.3),
                ),
                child: SelectableText(unsent),
              ),
            Text(
              tr.supportClosedByMovera,
              textAlign: TextAlign.center,
              style: SupportLook.text(
                13,
                line: 18,
                color: SupportColours.of(context).meta,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
