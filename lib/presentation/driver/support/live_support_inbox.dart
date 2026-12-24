import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/api/comes_back_online.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/content/driver_content_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/presentation/driver/content/content_card.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/ticket_error_text.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/support/support_rating_panel.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/widgets/large_text.dart';

/// The live build's Support (contract v0.9.0, owner 2026-10-27): the driver
/// writes to Movera, Admin › Support answers, and the answer shows here.
class LiveSupportInbox extends StatefulWidget {
  const LiveSupportInbox({super.key, required this.tickets, this.openTicketId});

  final ServerSupportTickets tickets;

  /// Contract v0.18.53 §75: the ticket a `support_reply` push tap
  /// (`movera-driver://support/{ticketId}`) opens over the list at once.
  final String? openTicketId;

  @override
  State<LiveSupportInbox> createState() => _LiveSupportInboxState();
}

/// v0.10.4: the contract word (statusWords ticketStatus); an unknown code
/// reads as open. A finished ticket has the rider app's word (approved
/// picture, 2026-12-22); the contract's English word is "Resolved".
String liveTicketStatus(String status) => status == 'resolved'
    ? tr.supportStatusSolved
    : statusWord(tr, 'ticketStatus', status) ?? tr.swTicketStatusOpen;

/// Job 19 N6: reads the page again when a push comes while the app is open
/// and when the driver comes back to the app. What is on the screen stays
/// until the new answer is there, and stays when the read fails.
mixin _ReadsAgain<T extends StatefulWidget> on State<T> {
  late final AppLifecycleListener _lifecycle;

  /// The reads are numbered: one that comes late never replaces a newer one.
  int _asked = 0;
  int _shown = 0;

  Future<void> _readAgain();

  void _onPush() => unawaited(_readAgain());

  Future<void> _read<R>(
    Future<R> Function() load,
    void Function(Future<R> next) show,
  ) async {
    final number = ++_asked;
    final R next;
    try {
      next = await load();
    } catch (_) {
      return;
    }
    if (!mounted || number < _shown) return;
    _shown = number;
    // Synchronous: no spinner, so the box he may be writing in stays.
    setState(() {
      show(SynchronousFuture<R>(next));
    });
  }

  /// The page got something newer than every read so far (his own
  /// message). A read still under way is asked again.
  void _replaced() {
    final underWay = _asked > _shown;
    _shown = ++_asked;
    if (underWay) unawaited(_readAgain());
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

class _LiveSupportInboxState extends State<LiveSupportInbox>
    with _ReadsAgain<LiveSupportInbox>, ComesBackOnline<LiveSupportInbox> {
  late Future<List<ServerTicket>> _list = _mine();

  /// The list; without a connection it is read again by itself
  /// ([ComesBackOnline]) when the connection is back.
  Future<List<ServerTicket>> _mine() => widget.tickets.mine().then(
    (list) {
      backOnline();
      return list;
    },
    onError: (Object error, StackTrace stack) {
      retryWhenOffline(error, _reload);
      Error.throwWithStackTrace(error, stack);
    },
  );

  @override
  void initState() {
    super.initState();
    if (widget.openTicketId case final ticketId?) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final again = await _openTicket(ticketId);
        if (again == true && mounted) await _write();
      });
    }
  }

  Future<bool?> _openTicket(String ticketId) async {
    final again = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            _LiveTicket(ticketId: ticketId, tickets: widget.tickets),
      ),
    );
    if (mounted) unawaited(_readAgain());
    return again;
  }

  @override
  Future<void> _readAgain() =>
      _read(widget.tickets.mine, (next) => _list = next);

  void _reload() {
    setState(() {
      _list = _mine();
    });
    _shown = ++_asked;
  }

  Future<void> _write() async {
    // Job 34: one write sheet for four quick taps (the topics read first).
    final sent = await openSingle(context, () async {
      // v0.18.15 (owner QO-4): the same seven topics as the rider app, as
      // the server has them on for the driver's country.
      final topics = await widget.tickets.topics();
      if (!mounted) return null;
      return showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        builder: (_) => _WriteSheet(
          tickets: widget.tickets,
          categories: topics,
          phoneDrafts: LocalSupportRepository(),
        ),
      );
    });
    if (sent == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.supportSentToMovera)));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) => MoveraDialogTheme(
    child: Scaffold(
      key: const ValueKey<String>('live-support-inbox'),
      appBar: _supportBar(),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('live-ticket-new'),
        onPressed: _write,
        backgroundColor: MoveraDialogTheme.ink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(tr.supportWriteToMovera),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Contract v0.10.0 §19: the Content page's Help text.
          if (DriverContentStore.instance.help case final help?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: DriverContentCard(item: help),
            ),
          Expanded(child: _tickets()),
        ],
      ),
    ),
  );

  Widget _tickets() => FutureBuilder<List<ServerTicket>>(
    future: _list,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: _reload,
            // No connection is said as such (owner 2026-12-23, item 4).
            child: Text(
              snapshot.error is ApiError &&
                      (snapshot.error as ApiError).neverReachedServer
                  ? tr.authErrOffline
                  : tr.supportCouldNotLoadRetry,
            ),
          ),
        );
      }
      final tickets = snapshot.data ?? const <ServerTicket>[];
      if (tickets.isEmpty) {
        return Center(child: Text(tr.supportNoTicketsYet));
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          for (final ticket in tickets)
            Card(
              color: Colors.white,
              child: ListTile(
                key: ValueKey<String>('live-ticket-${ticket.id}'),
                title: KeepWordsText(
                  ticket.subject,
                  style: ticket.unread
                      ? const TextStyle(fontWeight: FontWeight.w800)
                      : null,
                ),
                subtitle: Text(liveTicketStatus(ticket.status)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // v0.18.231: the dot of an unread notice.
                    if (ticket.unread)
                      Container(
                        key: ValueKey<String>(
                          'live-ticket-unread-${ticket.id}',
                        ),
                        margin: const EdgeInsets.only(right: 6),
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: NoticeTile.dotNormal,
                          shape: BoxShape.circle,
                        ),
                      ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                onTap: () async {
                  // Owner "Can't write": a solved ticket offers "New ticket".
                  final again = await _openTicket(ticket.id);
                  if (again == true && mounted) await _write();
                },
              ),
            ),
        ],
      );
    },
  );
}

/// A topic code (contract.json#support.categories) or an older saved
/// category (kept in English) in the driver's language.
String supportCategoryLabel(String category) => switch (category) {
  'ride_dispute' => tr.supportTopicRideDispute,
  'help' => tr.supportTopicHelp,
  'lost_item' => tr.supportTopicLostItem,
  'payment' => tr.supportTopicPayment,
  'account' => tr.supportTopicAccount,
  'safety' => tr.supportTopicSafety,
  'other' => tr.supportTopicOther,
  'Trip & rider' => tr.supportCatTripRider,
  'Wallet & payments' => tr.supportCatWallet,
  'Scheduled rides' => tr.scheduledRides,
  'Account & documents' => tr.supportCatAccount,
  'Technical issue' => tr.supportCatTechnical,
  'Something else' => tr.cancelReasonSomethingElse,
  _ => category,
};

/// v0.18.15 (owner QO-2 "Agent first name"): "`<first name>` · Movera Support",
/// or "Movera Support" without a name; never an e-mail.
String supportSenderLine(ServerTicketMessage message) {
  final name = message.supportName?.trim();
  return name == null || name.isEmpty || name.contains('@')
      ? tr.supportMovera
      : tr.supportAgentLine(name);
}

/// One ticket as a chat (owner QO-1): Movera's answers and the driver's
/// messages, and a box to write again while the ticket is not closed.
class _LiveTicket extends StatefulWidget {
  const _LiveTicket({required this.ticketId, required this.tickets});

  final String ticketId;
  final ServerSupportTickets tickets;

  @override
  State<_LiveTicket> createState() => _LiveTicketState();
}

class _LiveTicketState extends State<_LiveTicket>
    with _ReadsAgain<_LiveTicket> {
  late Future<ServerTicket> _ticket = widget.tickets.one(widget.ticketId);
  final _reply = TextEditingController();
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((ModalRoute.isCurrentOf(context) ?? true) && _readWhenBack) {
      _readWhenBack = false;
      unawaited(_readAgain());
    }
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Future<void> _readAgain() async {
    // v0.18.231: reading the ticket marks it read, so not while he cannot
    // see it.
    if (ModalRoute.of(context)?.isCurrent == false) {
      _readWhenBack = true;
      return;
    }
    await _read(
      () => widget.tickets.one(widget.ticketId),
      (next) => _ticket = next,
    );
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
      if (!mounted) return;
      _sendKey.sent();
      _reply.clear();
      setState(() {
        _ticket = SynchronousFuture(next);
        _sending = false;
      });
      _replaced();
    } on ApiError catch (error) {
      if (!mounted) return;
      final closed =
          error.statusCode == 409 &&
          (error.reason == 'ticket_closed' || error.reason == 'ticket_solved');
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
      if (!mounted) return;
      _sendKey.sent();
      _reply.clear();
      setState(() {
        _ticket = SynchronousFuture(next);
        _sending = false;
      });
      _replaced();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = tr.supportReplyFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) => MoveraDialogTheme(
    child: Scaffold(
      appBar: _supportBar(),
      body: FutureBuilder<ServerTicket>(
        future: _ticket,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final ticket = snapshot.data;
          if (ticket == null) {
            return Center(child: Text(tr.supportCouldNotLoadRetry));
          }
          final chat = <Widget>[
            Text(
              ticket.subject,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(liveTicketStatus(ticket.status)),
            const SizedBox(height: 16),
            for (final message in ticket.messages)
              Align(
                alignment: message.fromSupport
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 300),
                  decoration: BoxDecoration(
                    color: message.fromSupport
                        ? const Color(0xFFF1F2F4)
                        : const Color(0xFF202A30),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.fromSupport &&
                          ticket.fromMovera &&
                          message.auto == null)
                        const MoveraSenderLine()
                      else if (message.fromSupport)
                        Text(
                          supportSenderLine(message),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      Text(
                        message.text,
                        style: TextStyle(
                          color: message.fromSupport
                              ? const Color(0xFF202A30)
                              : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ];
          final finished =
              _closedOnSend ||
              ticket.status == 'closed' ||
              ticket.status == 'resolved';
          // Owner 2026-11-02 "Can't write": solved and closed tickets take no
          // more messages; the driver opens a new ticket.
          if (finished && !ticket.fromMovera) {
            return SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.topCenter,
                // From the end: the stars show under a long conversation too.
                child: SingleChildScrollView(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...chat,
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
            );
          }
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: chat,
                ),
              ),
              // Step 6b: a message from Movera that Movera closed (or a send
              // the server refused as closed) ends with one line, no box.
              if (finished)
                MoveraClosedLine(unsent: _reply.text.trim())
              else
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null)
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey<String>(
                                  'live-ticket-reply',
                                ),
                                controller: _reply,
                                maxLength: 5000,
                                minLines: 1,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  hintText: tr.supportReplyHint,
                                  counterText: '',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              key: const ValueKey<String>(
                                'live-ticket-reply-send',
                              ),
                              onPressed: _sending ? null : _send,
                              child: Text(tr.supportReplySend),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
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

/// v0.18.226 P1c (owner 2026-12-16, "Få hjälp med resan" on Trip details):
/// the same write sheet as Support's, its ticket tied to [tripId]
/// (`POST /support/tickets` tripId). True when a ticket was sent.
Future<bool?> showSupportWriteSheet(
  BuildContext context, {
  required ServerSupportTickets tickets,
  String? tripId,
}) async {
  final topics = await tickets.topics();
  if (!context.mounted) return null;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (_) =>
        _WriteSheet(tickets: tickets, categories: topics, tripId: tripId),
  );
}

class _WriteSheet extends StatefulWidget {
  const _WriteSheet({
    required this.tickets,
    required this.categories,
    this.tripId,
    this.phoneDrafts,
  });

  final ServerSupportTickets tickets;

  /// Null: the topics could not be read ("Something else" and "Try again").
  final List<String>? categories;

  /// v0.18.226: the trip the ticket is about; null from Support itself.
  final String? tripId;

  /// Job 19: what an older version kept on the phone fills the form once;
  /// null: the form does not look for it (help with one trip).
  final LocalSupportRepository? phoneDrafts;

  @override
  State<_WriteSheet> createState() => _WriteSheetState();
}

class _WriteSheetState extends State<_WriteSheet> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _sendKey = SupportSendKey();
  static const _unread = ['other'];
  late List<String> _categories = widget.categories ?? _unread;
  late bool _topicsFailed = widget.categories == null;
  bool _readingTopics = false;

  /// Null when his topic is closed: he picks another.
  late String? _category = _categories.first;
  SupportPhoneDraft? _draft;

  @override
  void initState() {
    super.initState();
    unawaited(_fillFromPhone());
  }

  /// The form is open already: a slow phone storage never holds it back, and
  /// what he has begun to write is never replaced.
  Future<void> _fillFromPhone() async {
    final SupportPhoneDraft? draft;
    try {
      draft = await widget.phoneDrafts?.nextUnhandled();
    } catch (_) {
      return; // Unreadable phone data is kept as it is.
    }
    if (draft == null || !mounted || _sending) return;
    if (_subject.text.isNotEmpty || _message.text.isNotEmpty) return;
    final kept = draft.category;
    setState(() {
      _draft = draft;
      _subject.text = draft!.subject;
      _message.text = draft.text;
      if (kept == null || _topicsFailed) return;
      final topic = ServerSupportTickets.categoryOf(kept);
      _category = _categories.contains(topic) ? topic : null;
    });
  }

  Future<void> _draftHandled() async {
    final draft = _draft;
    if (draft == null) return;
    try {
      await widget.phoneDrafts?.markHandled(draft);
    } catch (_) {
      // Signed out meanwhile, or the phone could not save: offered again.
    }
  }

  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    // He emptied the form and closed it: he does not want this draft.
    if (_subject.text.trim().isEmpty && _message.text.trim().isEmpty) {
      unawaited(_draftHandled());
    }
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  /// Job 19: [refused] was switched off; the topics are read again. It is
  /// left out even if the list still names it (a trip in another country
  /// has that country's topics).
  Future<void> _readTopicsAgain(String refused) async {
    setState(() {
      _category = null;
      _error = tr.supportTopicClosed;
    });
    final on = await widget.tickets.topics();
    if (!mounted) return;
    final all = on ?? _unread;
    final others = [
      for (final topic in all)
        if (topic != refused) topic,
    ];
    setState(() {
      _topicsFailed = on == null;
      _categories = others.isEmpty ? all : others;
      _sending = false;
    });
  }

  /// "Try again" under the topic: only the list changes, not what he wrote.
  Future<void> _retryTopics() async {
    setState(() => _readingTopics = true);
    final on = await widget.tickets.topics();
    if (!mounted) return;
    setState(() {
      _readingTopics = false;
      if (on == null) return;
      _topicsFailed = false;
      _categories = on;
      if (!on.contains(_category)) _category = null;
    });
  }

  @override
  Widget build(BuildContext context) => MoveraDialogTheme(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            key: const ValueKey<String>('live-ticket-category'),
            initialValue: _category,
            isExpanded: true,
            dropdownColor: Colors.white,
            decoration: InputDecoration(labelText: tr.category),
            items: [
              for (final item in _categories)
                DropdownMenuItem(
                  value: item,
                  child: Text(
                    supportCategoryLabel(item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => _category = value ?? _category,
          ),
          if (_topicsFailed)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey<String>('live-ticket-topics-again'),
                onPressed: _readingTopics || _sending ? null : _retryTopics,
                child: Text(tr.gateTryAgain),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('live-ticket-subject'),
            controller: _subject,
            maxLength: 200,
            decoration: InputDecoration(labelText: tr.subject),
          ),
          TextField(
            key: const ValueKey<String>('live-ticket-message'),
            controller: _message,
            maxLength: 5000,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(labelText: tr.message),
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey<String>('live-ticket-send'),
            onPressed: _sending || _readingTopics
                ? null
                : () async {
                    if (_subject.text.trim().isEmpty ||
                        _message.text.trim().isEmpty) {
                      setState(() => _error = tr.enterMessage);
                      return;
                    }
                    final category = _category;
                    if (category == null) {
                      setState(() => _error = tr.supportTopicClosed);
                      return;
                    }
                    setState(() {
                      _sending = true;
                      _error = null;
                    });
                    final topic = supportTopics.contains(category)
                        ? category
                        : ServerSupportTickets.categoryOf(category);
                    final subject = _subject.text.trim();
                    final text = _message.text.trim();
                    try {
                      await widget.tickets.open(
                        category: topic,
                        subject: subject,
                        text: text,
                        tripId: widget.tripId,
                        idempotencyKey: _sendKey.of([
                          topic,
                          subject,
                          text,
                          widget.tripId,
                        ]),
                      );
                      // Also when he closed the form meanwhile.
                      await _draftHandled();
                      // Job 19 N12: a sheet he closed is still mounted while it
                      // slides away; a pop then would close the page under it.
                      if (mounted &&
                          ModalRoute.of(this.context)?.isActive == true) {
                        Navigator.of(this.context).pop(true);
                      }
                    } catch (error) {
                      if (!mounted) return;
                      if (topicClosed(error)) {
                        await _readTopicsAgain(category);
                        return;
                      }
                      setState(() {
                        _sending = false;
                        _error = ticketErrorText(error, tr);
                      });
                    }
                  },
            child: Text(tr.supportSendToMovera),
          ),
        ],
      ),
    ),
  );
}

/// The top bar in Movera's white and black, not the default purple.
AppBar _supportBar() => AppBar(
  title: Text(tr.support),
  backgroundColor: Colors.white,
  surfaceTintColor: Colors.transparent,
  foregroundColor: MoveraDialogTheme.ink,
);
