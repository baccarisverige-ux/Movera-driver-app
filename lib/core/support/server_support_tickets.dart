import 'dart:convert';

import 'package:movera/core/history/driver_trip_details.dart';

import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/live/live_driver_services.dart';

/// One message on a support ticket (contract v0.9.0 `TicketMessage`).
class ServerTicketMessage {
  const ServerTicketMessage({
    required this.fromSupport,
    required this.text,
    this.adminName,
    this.supportName,
    this.auto,
    this.at,
  });

  factory ServerTicketMessage.fromJson(Map<dynamic, dynamic> item) =>
      ServerTicketMessage(
        fromSupport: item['from'] == 'support',
        text: item['text']?.toString() ?? '',
        adminName: item['adminName']?.toString(),
        supportName: item['supportName']?.toString(),
        auto: item['auto']?.toString(),
        at: _time(item['at']),
      );

  final bool fromSupport;
  final String text;
  final String? adminName;

  /// v0.18.15 (owner QO-2 "Agent first name"): the answering admin's first
  /// name only; never an e-mail.
  final String? supportName;

  /// v0.18.231: an automatic message (`person_wrote`, `support_took`,
  /// `support_silent`, `person_silent`, `finished`); null: a person wrote it.
  final String? auto;

  /// v0.18.305 (`supportDesk.joinedLine`): "Anna has joined the
  /// conversation", a line in the chat and not a message. Known by its mark,
  /// never by the words; another unknown mark is an ordinary message.
  bool get joined => fromSupport && auto == 'support_joined';

  /// v0.18.323 (`supportDesk.aiFirst`): the AI wrote it. Its [supportName]
  /// is the AI's name, never a person's.
  bool get byAi => fromSupport && auto == 'ai';

  /// The AI's words and the server's line that a person takes over.
  bool get ofAiPart => byAi || (fromSupport && auto == 'ai_handed');

  /// The bubbles of the message. The server puts its own lines (the
  /// emergency number, its question) into the AI's message, each after an
  /// empty line; every other message is one bubble.
  List<String> get parts {
    if (!byAi) return [text];
    final parts = [
      for (final part in text.split(RegExp(r'\n\s*\n')))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    return parts.isEmpty ? [text] : parts;
  }

  /// When it was written; null when the server does not say.
  final DateTime? at;
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// v0.18.15 (contract.json#supportDesk, owner QO-4): the same seven topics in
/// both apps; the server says which are on for the driver's country.
const supportTopics = <String>[
  'ride_dispute',
  'help',
  'lost_item',
  'payment',
  'account',
  'safety',
  'other',
];

/// Job 19 N3: one Idempotency-Key per written message. The same words sent
/// again after a failed send keep their key, so a message the server took
/// although its answer was lost is not written twice. Changed words are
/// another message (the server refuses one key with two bodies).
class SupportSendKey {
  String? _written;
  String _key = '';

  /// The key of [parts] (everything the request carries).
  String of(List<String?> parts) {
    final written = jsonEncode(parts);
    if (written != _written) {
      _written = written;
      _key = 'ticket-${ApiClient.randomKey()}';
    }
    return _key;
  }

  /// The message was sent: the same words again are a new message.
  void sent() => _written = null;
}

/// The driver's own support ticket (contract v0.9.0 `SupportTicket`).
class ServerTicket {
  const ServerTicket({
    required this.id,
    required this.subject,
    required this.category,
    required this.status,
    this.messages = const <ServerTicketMessage>[],
    this.feedback,
    this.feedbackStars,
    this.origin = 'person',
    this.unread = false,
    this.tripId,
    this.lastMessage,
    this.lastMessageAt,
    this.aiState,
  });

  final String id;

  /// SC-2: the trip the ticket is about (POST tripId, given back by the
  /// server); the sent chat shows its ride card. Null: no trip.
  final String? tripId;

  /// Contract v0.18.202 `SupportTicket.origin`: `movera` = a message from
  /// Movera (a ticket Movera opened), `person` = opened by the driver (the
  /// default and every older ticket).
  final String origin;

  bool get fromMovera => origin == 'movera';
  final String subject;
  final String category;

  /// `open`, `pending` (Movera answered), `resolved` or `closed`.
  final String status;
  final List<ServerTicketMessage> messages;

  /// v0.18.15 (owner "Not rating only comment suggestions"): the driver's
  /// optional comment after the ticket was solved.
  /// v0.18.231: an empty text when he gave only stars.
  final String? feedback;

  /// v0.18.231 (owner 2026-12-22): 1 to 5; null: a comment without stars.
  final int? feedbackStars;

  /// v0.18.231: support wrote after he last opened the ticket. Reading the
  /// one ticket ([ServerSupportTickets.one]) marks it read on the server.
  final bool unread;

  /// v0.18.268 (`supportDesk.lastWords`): the newest message, in the list
  /// too; null from an older server.
  final ServerTicketMessage? lastMessage;

  /// When that message was written (`lastMessageAt`, every server).
  final DateTime? lastMessageAt;

  /// v0.18.323 (`supportDesk.aiFirst.state`): who has the conversation.
  /// Null (a person, or the AI does not work), `handed`, `solved` and every
  /// word this app does not know: an ordinary chat.
  final String? aiState;

  /// The AI has it: it writes, waits for him or asks him.
  bool get aiHas => aiWrites || aiState == 'talking' || aiQuestion != null;
  bool get aiWrites => aiState == 'thinking';

  /// The server's open question, by the name of its answer in
  /// [ServerSupportTickets.answer]: `solved` ("Is your problem solved?") or
  /// `person` ("Do you want to talk to an agent?").
  String? get aiQuestion => switch (aiState) {
    'asked' => 'solved',
    'offered' => 'person',
    _ => null,
  };

  /// The AI has it, or it ended with the AI.
  bool get aiOnly => aiHas || aiState == 'solved';

  /// The same ticket once he has opened it.
  ServerTicket asRead() => ServerTicket(
    id: id,
    subject: subject,
    category: category,
    status: status,
    messages: messages,
    feedback: feedback,
    feedbackStars: feedbackStars,
    origin: origin,
    tripId: tripId,
    lastMessage: lastMessage,
    lastMessageAt: lastMessageAt,
    aiState: aiState,
  );

  static ServerTicket fromJson(Map<String, dynamic> json) => ServerTicket(
    id: json['ticketId']?.toString() ?? '',
    subject: json['subject']?.toString() ?? '',
    category: json['category']?.toString() ?? '',
    status: json['status']?.toString() ?? 'open',
    feedback: (json['feedback'] as Map?)?['text']?.toString(),
    feedbackStars: ((json['feedback'] as Map?)?['stars'] as num?)?.toInt(),
    unread: json['unread'] == true,
    tripId: switch (json['tripId']) {
      final String id when id.isNotEmpty => id,
      _ => null,
    },
    origin: json['origin'] == 'movera' ? 'movera' : 'person',
    messages: [
      for (final item in (json['messages'] as List? ?? const []))
        if (item is Map) ServerTicketMessage.fromJson(item),
    ],
    lastMessage: switch (json['lastMessage']) {
      final Map<dynamic, dynamic> last => ServerTicketMessage.fromJson(last),
      _ => null,
    },
    lastMessageAt: _time(json['lastMessageAt']),
    aiState: json['aiState']?.toString(),
  );
}

/// Contract v0.9.0 §16 (owner, 2026-10-27): the driver's help requests are
/// support tickets on movera-server; Admin › Support answers them and the
/// driver reads the answer here.
class ServerSupportTickets {
  ServerSupportTickets({required ApiClient api}) : _api = api;

  /// The live build's tickets; null in the demo (local drafts only).
  static ServerSupportTickets? fromApp() {
    final api = LiveDriverServices.instance?.api;
    return api == null ? null : ServerSupportTickets(api: api);
  }

  final ApiClient _api;

  /// The driver app's support categories (kept in English in the drafts)
  /// as `contract.json#support.categories`.
  static String categoryOf(String appCategory) => switch (appCategory) {
    'Wallet & payments' => 'payment',
    'Account & documents' => 'account',
    'Something else' => 'other',
    _ => 'help',
  };

  /// v0.18.226: [tripId] ties the ticket to a trip (Trip details' "Få hjälp
  /// med resan"); left out of the body when null, as before.
  /// [idempotencyKey]: the written message's [SupportSendKey].
  Future<ServerTicket> open({
    required String category,
    required String subject,
    required String text,
    String? tripId,
    String? idempotencyKey,
  }) async {
    final answer = await _api.post(
      '/api/v1/support/tickets',
      body: {
        'category': category,
        'subject': subject.trim(),
        'text': text.trim(),
        'tripId': ?tripId,
      },
      idempotencyKey: idempotencyKey ?? 'ticket-${ApiClient.randomKey()}',
    );
    return ServerTicket.fromJson(answer);
  }

  Future<List<ServerTicket>> mine() async {
    final page = await _api.get('/api/v1/support/tickets?limit=50');
    return [
      for (final item in (page['items'] as List? ?? const []))
        if (item is Map) ServerTicket.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// The ride card's facts (whelp1): the same `GET /driver/trips/{id}/
  /// details` that Trip details reads (no new server call). Null when it
  /// cannot be read (offline, not found, an older server): the card then
  /// shows the trip number alone.
  Future<DriverTripDetails?> rideFacts(String tripId) async {
    try {
      return DriverTripDetails.tryParse(
        await _api.get(
          '/api/v1/driver/trips/${Uri.encodeComponent(tripId)}/details',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<ServerTicket> one(String ticketId) async => ServerTicket.fromJson(
    await _api.get('/api/v1/support/tickets/${Uri.encodeComponent(ticketId)}'),
  );

  /// v0.18.15 (owner QO-1, chat-style): the driver writes again on the
  /// ticket; the answer is the ticket with every message.
  Future<ServerTicket> write(
    String ticketId,
    String text, {
    String? idempotencyKey,
  }) async => ServerTicket.fromJson(
    await _api.post(
      '/api/v1/support/tickets/${Uri.encodeComponent(ticketId)}/messages',
      body: {'text': text.trim()},
      idempotencyKey: idempotencyKey ?? 'ticket-msg-${ApiClient.randomKey()}',
    ),
  );

  /// v0.18.323: Yes or No to the server's open question
  /// ([ServerTicket.aiQuestion]); 409 `ticket_not_asked` when it is not open
  /// any more. His choice comes back as his own message.
  Future<ServerTicket> answer(
    String ticketId,
    String question, {
    required bool yes,
    required String idempotencyKey,
  }) async => ServerTicket.fromJson(
    await _api.post(
      '/api/v1/support/tickets/${Uri.encodeComponent(ticketId)}/solved',
      body: {question: yes},
      idempotencyKey: idempotencyKey,
    ),
  );

  /// v0.18.231: 1 to 5 stars and an optional comment once the ticket is
  /// solved; the server needs at least one of the two and takes it once.
  Future<ServerTicket> comment(
    String ticketId,
    String text, {
    int? stars,
    String? idempotencyKey,
  }) async => ServerTicket.fromJson(
    await _api.post(
      '/api/v1/support/tickets/${Uri.encodeComponent(ticketId)}/feedback',
      body: {'stars': ?stars, if (text.trim().isNotEmpty) 'text': text.trim()},
      idempotencyKey: idempotencyKey ?? 'ticket-fb-${ApiClient.randomKey()}',
    ),
  );

  /// v0.18.15: the topics that are on (contract order); all seven when the
  /// server is older (404). Job 19: null when the list could not be read; the
  /// app then does not offer topics that may be off.
  Future<List<String>?> topics() async => (await start()).topics;

  /// The same read for the page he writes on, with `supportAi` of v0.18.323
  /// (`supportDesk.aiFirst.beforeWriting`). [ai]: the AI's name when it
  /// answers first if he writes now; null in every other case, and nothing
  /// says which. Only a hint: after his first message [ServerTicket.aiState]
  /// decides.
  Future<({List<String>? topics, String? ai})> start() async {
    try {
      final answer = await _api.get('/api/v1/support/topics');
      final on = [
        for (final item in (answer['topics'] as List? ?? const []))
          if (supportTopics.contains(item)) item.toString(),
      ];
      return (
        topics: on.isEmpty ? supportTopics : on,
        ai: switch (answer['supportAi']) {
          {'answersFirst': true, 'name': final String name}
              when name.trim().isNotEmpty =>
            name.trim(),
          _ => null,
        },
      );
    } on ApiError catch (error) {
      return (topics: error.statusCode == 404 ? supportTopics : null, ai: null);
    } catch (_) {
      return (topics: null, ai: null);
    }
  }
}
