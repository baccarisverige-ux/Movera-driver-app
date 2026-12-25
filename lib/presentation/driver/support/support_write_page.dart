import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/core/support/support_unsent_words.dart';
import 'package:movera/core/support/ticket_error_text.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/presentation/driver/support/support_trip_card.dart';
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
        onSent: (ticket, {required open}) {
          onChanged?.call();
          if (!open) return;
          unawaited(
            navigator
                .pushReplacement<bool, void>(
                  MaterialPageRoute(
                    builder: (_) => SupportConversation(
                      ticketId: ticket.id,
                      tickets: tickets,
                      sent: ticket,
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
  final topics = await tickets.topics();
  if (!context.mounted) return;
  return openSupportWritePage(
    context,
    tickets: tickets,
    topics: topics,
    trip: trip,
    onNew: () {
      if (!context.mounted) return;
      unawaited(openSupportTripHelp(context, tickets: tickets, trip: trip));
    },
  );
}

/// driver-support-2 (2): the trip card, the writing field and the round blue
/// button. The app writes the subject itself; the trip's details go under
/// his words and its id with the ticket.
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
  final void Function(ServerTicket ticket, {required bool open}) onSent;
  final Widget Function(String? topic)? tripPicker;
  final DateTime Function()? clock;

  @override
  State<SupportWritePage> createState() => _SupportWritePageState();
}

class _SupportWritePageState extends State<SupportWritePage> {
  final _message = TextEditingController();
  final _sendKey = SupportSendKey();
  static const _unread = ['other'];
  late List<String> _categories = widget.categories ?? _unread;
  late bool _topicsFailed = widget.categories == null;
  bool _readingTopics = false;

  /// Null when his topic is closed: he picks another.
  late String? _category = _categories.contains(widget.initialCategory)
      ? widget.initialCategory
      : _firstTopic;

  /// Before he chooses: with a trip the first topic; without one a topic
  /// that needs no trip ("Something else" when it is on).
  String get _firstTopic {
    if (widget.trip != null) return _categories.first;
    if (_categories.contains('other')) return 'other';
    return _categories.firstWhere(
      (topic) => !supportTripTopics.contains(topic),
      orElse: () => _categories.first,
    );
  }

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

  late final DateTime _opened = (widget.clock ?? DateTime.now)();

  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_fillFromPhone());
    unawaited(_learn(widget.trip));
  }

  final _unsent = SupportUnsentWords();

  /// Where the words of this page are kept (SC-9): the topic and the trip
  /// it was opened with, or the older phone draft that fills it.
  late String _chatName = SupportUnsentWords.newMessage(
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

  void _keepUnsent() => unawaited(_unsent.write(_chatName, _message.text));

  Future<void> _fillFromDraft() async {
    final SupportPhoneDraft? draft;
    try {
      draft = await widget.phoneDrafts?.nextUnhandled();
    } catch (_) {
      return; // Unreadable phone data is kept as it is.
    }
    if (draft == null) return;
    final name = SupportUnsentWords.phoneDraft(draft);
    final changed = await _unsent.read(name);
    if (!mounted || _sending || _message.text.isNotEmpty) return;
    final kept = draft.category;
    setState(() {
      _draft = draft;
      _chatName = name;
      // One field now: its subject stands first, so he sees all he wrote.
      _message.text = changed.isNotEmpty
          ? changed
          : [
              draft!.subject.trim(),
              draft.text.trim(),
            ].where((part) => part.isNotEmpty).join('\n');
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

  @override
  void dispose() {
    // He emptied the field and closed the page: he does not want this draft.
    if (_message.text.trim().isEmpty) unawaited(_draftHandled());
    _message.dispose();
    super.dispose();
  }

  /// Job 19: [refused] was switched off; the topics are read again. It is
  /// left out even if the list still names it (a trip in another country
  /// has that country's topics).
  Future<void> _readTopicsAgain(String refused) async {
    setState(() {
      _keepTrip = true;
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

  /// A topic row on Support chose the topic: it is the page's title and
  /// no list is shown. The list comes back when he must choose: from the
  /// card, the topics not read, a topic switched off.
  bool get _chooses =>
      widget.initialCategory == null ||
      _topicsFailed ||
      _category != widget.initialCategory;

  /// A topic about a trip asks for the trip. Back from there keeps the
  /// topic without a trip: he can always write.
  Future<void> _choose(String? topic) async {
    if (topic == null || topic == _category) return;
    setState(() {
      _category = topic;
      _error = null;
    });
    if (!supportTripTopics.contains(topic) || _trip != null) return;
    final pick = await pickSupportTrip(
      context,
      topic: topic,
      picker: widget.tripPicker,
    );
    final record = pick?.trip;
    if (record == null || !mounted) return;
    setState(() => _picked = SupportTrip.ofRecord(record));
    unawaited(_learn(_picked));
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
        title: _chooses
            ? tr.supportWriteToMovera
            : supportCategoryLabel(widget.initialCategory!),
        white: true,
        resizeToAvoidBottomInset: true,
        body: SupportPageBody(
          above: [
            if (_chooses)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: DropdownButtonFormField<String>(
                  // Rebuilt with the topic: the field keeps its own.
                  key: const ValueKey<String>('live-ticket-category'),
                  initialValue: category,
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
                  onChanged: _sending ? null : _choose,
                ),
              ),
            if (_topicsFailed)
              MoveraTextButton(
                key: const ValueKey<String>('live-ticket-topics-again'),
                label: tr.gateTryAgain,
                onTap: _readingTopics || _sending ? null : _retryTopics,
              ),
            if (trip != null)
              SupportTripCard(
                title: supportCategoryLabel(category ?? 'other'),
                trip: trip,
                now: _opened,
              ),
          ],
          bottom: SupportComposer(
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
    );
  }
}
