import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/core/support/support_unsent_words.dart';
import 'package:movera/core/support/ticket_error_text.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/newest_message_scroll.dart';
import 'package:movera/presentation/driver/support/support_choices.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/presentation/driver/support/support_opening.dart';
import 'package:movera/presentation/driver/support/support_top_bar.dart';
import 'package:movera/presentation/driver/support/support_words.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/movera_page.dart';

/// Opens Choose trip; null: he went back without choosing.
Future<TripPick?> pickSupportTrip(
  BuildContext context, {
  required String? topic,
  Widget Function(String? topic)? picker,
}) => Navigator.of(context).push<TripPick>(
  MaterialPageRoute(
    builder: (_) =>
        picker?.call(topic) ?? TripPickerPage(withoutTrip: topic == 'safety'),
  ),
);

/// The writing page. It ends when he goes back or when the message is sent;
/// then the conversation has taken its place, so back from there leads to
/// the page this was opened from, never to the form. [onChanged]: something
/// was sent, or he came back from the conversation.
Future<void> openSupportWritePage(
  BuildContext context, {
  required ServerSupportTickets tickets,
  required List<String>? topics,
  String? category,
  SupportTrip? trip,
  LocalSupportRepository? phoneDrafts,
  VoidCallback? onChanged,
  VoidCallback? onNew,
  Widget Function(String? topic)? tripPicker,
  DateTime Function()? clock,
  String? ai,
}) {
  final navigator = Navigator.of(context);
  return navigator.push<void>(
    MaterialPageRoute(
      builder: (_) => SupportWritePage(
        tickets: tickets,
        categories: topics,
        initialCategory: category,
        trip: trip,
        phoneDrafts: phoneDrafts,
        tripPicker: tripPicker,
        clock: clock,
        ai: ai,
        onSent: (ticket, {required open, required opening}) {
          onChanged?.call();
          if (!open) return;
          unawaited(
            navigator
                .pushReplacement<bool, void>(
                  SupportGoesOnRoute(
                    builder: (_) => SupportConversation(
                      ticketId: ticket.id,
                      tickets: tickets,
                      sent: ticket,
                      opening: opening,
                      clock: clock,
                    ),
                  ),
                )
                .then((again) {
                  onChanged?.call();
                  if (again == true) onNew?.call();
                }),
          );
        },
      ),
    ),
  );
}

/// v0.18.226 P1c (owner 2026-12-16, "Få hjälp med resan" on Trip details):
/// the same writing page as Support's, its ticket tied to [trip].
Future<void> openSupportTripHelp(
  BuildContext context, {
  required ServerSupportTickets tickets,
  required SupportTrip trip,
}) async {
  final start = await tickets.start();
  if (!context.mounted) return;
  return openSupportWritePage(
    context,
    tickets: tickets,
    topics: start.topics,
    ai: start.ai,
    trip: trip,
    onNew: () {
      if (!context.mounted) return;
      unawaited(openSupportTripHelp(context, tickets: tickets, trip: trip));
    },
  );
}

/// Owner 2026-12-25 (driver-support-3.mp4, "Approve"): it is a conversation.
/// Movera asks, he chooses, Movera asks what happened, and only then there
/// is a field. With a topic chosen on Support the page starts at Movera's
/// second question. Once the server has his words, [SupportConversation]
/// goes on in its place. The app writes the subject itself; the trip's
/// details go under his words and its id with the ticket.
class SupportWritePage extends StatefulWidget {
  const SupportWritePage({
    super.key,
    required this.tickets,
    required this.categories,
    required this.onSent,
    this.initialCategory,
    this.trip,
    this.phoneDrafts,
    this.tripPicker,
    this.clock,
    this.ai,
  });

  final ServerSupportTickets tickets;

  /// Null: the topics could not be read ("Something else" and "Try again").
  final List<String>? categories;

  /// The topic the driver tapped on Support; null: he chooses here.
  final String? initialCategory;

  /// The trip he has already chosen, or came from.
  final SupportTrip? trip;

  /// Job 19: what an older version kept on the phone fills the field once;
  /// null: the page does not look for it (help with one trip).
  final LocalSupportRepository? phoneDrafts;

  /// [open]: this page is still in front, the conversation takes its place.
  /// [opening]: what stands above his first message there.
  final void Function(
    ServerTicket ticket, {
    required bool open,
    required SupportOpening opening,
  })
  onSent;
  final Widget Function(String? topic)? tripPicker;
  final DateTime Function()? clock;

  /// The AI's name when the server says before his first message that the AI
  /// answers him ([ServerSupportTickets.start]); null: today's page. After
  /// his message only the ticket counts.
  final String? ai;

  @override
  State<SupportWritePage> createState() => _SupportWritePageState();
}

class _SupportWritePageState extends State<SupportWritePage>
    with TickerProviderStateMixin {
  /// The welcome and the choices.
  late final AnimationController _ask = supportClock(this, 2.2);

  /// From his choice to the field.
  late final AnimationController _answer = supportClock(this, 2.75)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && !_field) {
        setState(() => _field = true);
        _rise.forward();
      }
    });
  late final AnimationController _rise;

  /// The field is there; it stays, also when his topic was closed.
  bool _field = false;

  final _scroll = NewestMessageScroll()..opensAtEnd = false;

  /// Choose trip lies over this page.
  bool _picking = false;

  final _message = TextEditingController();
  final _sendKey = SupportSendKey();
  static const _unread = ['other'];
  late List<String> _categories = widget.categories ?? _unread;
  late String? _ai = widget.ai;
  late bool _topicsFailed = widget.categories == null;
  bool _readingTopics = false;

  /// Null: he has not chosen, or his topic is closed and he picks another.
  late String? _category = _categories.contains(widget.initialCategory)
      ? widget.initialCategory
      : null;

  SupportPhoneDraft? _draft;

  /// The trip he chose on this page after choosing the topic here.
  SupportTrip? _picked;

  /// Movera switched his topic off (the trip's zone decides): his trip stays
  /// with the message whatever topic he chooses now.
  bool _keepTrip = false;

  /// The server says the trip is not his: from then on sent without it.
  bool _notHis = false;

  /// The server's details of the trip (the total, its places).
  DriverTripDetails? _facts;

  /// Once he has sent, the text stays as it was: a second try after a lost
  /// answer must be the same message.
  bool _tried = false;

  /// The trip that goes with the message.
  SupportTrip? get _trip {
    final trip =
        widget.trip ??
        (_keepTrip || supportTripTopics.contains(_category) ? _picked : null);
    final facts = _facts;
    return trip == null || facts == null || facts.tripId != trip.tripId
        ? trip
        : trip.withDetails(facts);
  }

  Future<void> _learn(SupportTrip? trip) async {
    if (trip == null || trip.whole) return;
    final facts = await widget.tickets.rideFacts(trip.tripId);
    if (facts == null || !mounted || _tried) return;
    setState(() => _facts = facts);
  }

  DateTime _now() => (widget.clock ?? DateTime.now)();
  late final DateTime _opened = _now();

  /// When he chose his topic (the phone's clock, as [_opened]).
  late DateTime _chose = _opened;

  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_fillFromPhone());
    unawaited(_learn(widget.trip));
    _rise = supportClock(this, .6);
    if (_category == null) {
      _ask.forward();
    } else {
      _alreadyChosen();
    }
  }

  /// His topic is known: the page starts at Movera's second question.
  void _alreadyChosen() {
    _ask.value = _ask.upperBound;
    _answer.forward(from: .6);
  }

  /// He chose here: his choice goes to the right, Movera asks what happened.
  void _goOn() {
    final from = _scroll.hasClients ? _scroll.offset : 0.0;
    void follow() {
      final part = supportGlide(_answer.value / .5);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        _scroll.jumpTo(
          MediaQuery.disableAnimationsOf(context)
              ? end
              : from + (end - from) * part,
        );
      });
      if (part == 1) _answer.removeListener(follow);
    }

    _answer
      ..addListener(follow)
      ..forward(from: 0);
  }

  /// His topic is not offered any more: the choices are there again.
  void _chooseAgain() {
    _category = null;
    _answer.value = 0;
    _ask.forward();
  }

  final _unsent = SupportUnsentWords();

  /// Where the words of this page are kept (SC-9): the topic and the trip
  /// it was opened with.
  late final String _chatName = SupportUnsentWords.newMessage(
    widget.initialCategory,
    widget.trip?.tripId,
  );

  /// The page is open already: a slow phone storage never holds it back, and
  /// what he has begun to write is never replaced.
  Future<void> _fillFromPhone() async {
    final kept = await _unsent.read(_chatName);
    if (!mounted) return;
    if (_message.text.isEmpty && !_sending) {
      if (kept.isNotEmpty) {
        setState(() => _message.text = kept);
      } else {
        await _fillFromDraft();
        if (!mounted) return;
      }
    }
    _message.addListener(_keepUnsent);
    _keepUnsent();
  }

  /// Not the older phone draft that fills the page: that one stays on the
  /// phone as he wrote it and is offered again.
  void _keepUnsent() {
    if (_draft == null) unawaited(_unsent.write(_chatName, _message.text));
  }

  Future<void> _fillFromDraft() async {
    final SupportPhoneDraft? draft;
    try {
      draft = await widget.phoneDrafts?.nextUnhandled();
    } catch (_) {
      return; // Unreadable phone data is kept as it is.
    }
    if (draft == null) return;
    if (!mounted || _sending || _message.text.isNotEmpty) return;
    final kept = draft.category;
    setState(() {
      _draft = draft;
      // One field now: its subject stands first, so he sees all he wrote.
      _message.text = [
        draft!.subject.trim(),
        draft.text.trim(),
      ].where((part) => part.isNotEmpty).join('\n');
      // What he chose now counts before what he chose then.
      if (kept == null || _topicsFailed || _category != null || _picking) {
        return;
      }
      final topic = ServerSupportTickets.categoryOf(kept);
      if (!_categories.contains(topic)) return;
      _category = topic;
      _chose = _now();
      _alreadyChosen();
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

  @override
  void dispose() {
    // He emptied the field and closed the page: he does not want this draft.
    if (_message.text.trim().isEmpty) unawaited(_draftHandled());
    _message.dispose();
    _ask.dispose();
    _answer.dispose();
    _rise.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Job 19: [refused] was switched off; the topics are read again. It is
  /// left out even if the list still names it (a trip in another country
  /// has that country's topics).
  Future<void> _readTopicsAgain(String refused) async {
    setState(() {
      _keepTrip = true;
      _chooseAgain();
      _error = tr.supportTopicClosed;
    });
    final start = await widget.tickets.start();
    if (!mounted) return;
    final on = start.topics;
    final all = on ?? _unread;
    final others = [
      for (final topic in all)
        if (topic != refused) topic,
    ];
    setState(() {
      _ai = start.ai;
      _topicsFailed = on == null;
      _categories = others.isEmpty ? all : others;
      _sending = false;
    });
  }

  /// "Try again" under the topic: only the list changes, not what he wrote.
  Future<void> _retryTopics() async {
    setState(() => _readingTopics = true);
    final start = await widget.tickets.start();
    if (!mounted) return;
    final on = start.topics;
    setState(() {
      _readingTopics = false;
      if (on == null) return;
      _ai = start.ai;
      _topicsFailed = false;
      _categories = on;
      if (_category != null && !on.contains(_category)) _chooseAgain();
    });
  }

  /// A topic about a trip asks for the trip. Back from there keeps the
  /// topic without a trip: he can always write.
  Future<void> _choose(String topic) async {
    if (_picking || _category != null) return;
    if (supportTripTopics.contains(topic) && (widget.trip ?? _picked) == null) {
      _picking = true;
      final pick = await pickSupportTrip(
        context,
        topic: topic,
        picker: widget.tripPicker,
      );
      _picking = false;
      if (!mounted) return;
      if (pick?.trip case final record?) {
        _picked = SupportTrip.ofRecord(record);
        unawaited(_learn(_picked));
      }
    }
    setState(() {
      _category = topic;
      _chose = _now();
      _error = null;
    });
    _goOn();
  }

  Future<void> _send() async {
    if (_sending || _readingTopics) return;
    final words = _message.text.trim();
    if (words.isEmpty) {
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
      _tried = true;
      _error = null;
    });
    final trip = _trip;
    final topic = supportTopics.contains(category)
        ? category
        : ServerSupportTickets.categoryOf(category);
    final subject = supportSubject(
      supportCategoryLabel(topic),
      trip?.at ?? _opened,
    );
    final text = trip == null ? words : trip.under(words);
    Future<ServerTicket> open(String? tripId) => widget.tickets.open(
      category: topic,
      subject: subject,
      text: text,
      tripId: tripId,
      idempotencyKey: _sendKey.of([topic, subject, text, tripId]),
    );
    try {
      ServerTicket ticket;
      try {
        ticket = await open(_notHis ? null : trip?.tripId);
      } catch (error) {
        if (trip == null || _notHis || !tripNotTaken(error)) rethrow;
        // Not his trip on the server: the details are in the text.
        _notHis = true;
        ticket = await open(null);
      }
      // Also when he closed the page meanwhile.
      unawaited(_unsent.write(_chatName, ''));
      await _draftHandled();
      // Job 19 N12: a page he closed is still mounted while it slides away;
      // opening the conversation then would replace the page under it.
      widget.onSent(
        ticket,
        open: mounted && ModalRoute.of(context)?.isCurrent == true,
        opening: SupportOpening(
          day: _opened,
          top: SupportOpeningTop(
            trip: trip,
            topic: supportCategoryLabel(category),
            opened: _opened,
            told: _chose,
            middle: Align(
              alignment: Alignment.centerRight,
              child: SupportChosen(
                supportCategoryLabel(category),
                time: DriverDates.time(_chose),
                sent: true,
              ),
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      if (topicClosed(error)) {
        await _readTopicsAgain(category);
        return;
      }
      setState(() {
        _sending = false;
        // Never "try again" alone when the trip is what was refused.
        _error = _notHis && ticketErrorText(error, tr) == tr.supportSendFailed
            ? tr.supportTripNotYours
            : ticketErrorText(error, tr);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = _trip;
    final category = _category;
    return MoveraDialogTheme(
      // Movera's colours, never the default purple (job 19).
      child: MoveraPage(
        title: tr.supportMovera,
        header: SupportTopBar(ai: _ai),
        white: true,
        resizeToAvoidBottomInset: true,
        body: SupportPageBody(
          scroll: _scroll,
          above: [
            SupportOpeningTop(
              trip: trip,
              topic: category == null ? '' : supportCategoryLabel(category),
              opened: _opened,
              told: category == null ? null : _chose,
              ask: _ask,
              answer: _answer,
              middle: SupportChoices(
                topics: supportTopicsInOrder(_categories),
                chosen: category,
                time: DriverDates.time(_chose),
                onChoose: _sending ? null : _choose,
                ask: _ask,
                answer: _answer,
                below: _topicsFailed
                    ? MoveraTextButton(
                        key: const ValueKey<String>('live-ticket-topics-again'),
                        label: tr.gateTryAgain,
                        onTap: _readingTopics || _sending ? null : _retryTopics,
                      )
                    : null,
              ),
            ),
          ],
          bottom: !_field
              ? const SafeArea(
                  top: false,
                  minimum: EdgeInsets.only(bottom: 12),
                  child: SizedBox(width: double.infinity),
                )
              : AnimatedBuilder(
                  animation: _rise,
                  builder: (context, child) => ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: MediaQuery.disableAnimationsOf(context)
                          ? 1
                          : math.max(0, supportSpring(_rise.value / .6)),
                      child: child,
                    ),
                  ),
                  child: SupportComposer(
                    controller: _message,
                    fieldKey: const ValueKey<String>('live-ticket-message'),
                    sendKey: const ValueKey<String>('live-ticket-send'),
                    onSend: _readingTopics ? null : _send,
                    busy: _sending,
                    maxLength: trip?.room ?? 5000,
                    error: _error,
                  ),
                ),
        ),
      ),
    );
  }
}
