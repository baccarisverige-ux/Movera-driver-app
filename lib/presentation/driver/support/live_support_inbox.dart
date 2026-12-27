import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/api/comes_back_online.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/presentation/driver/support/support_inbox_page.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:movera/widgets/single_route_entry.dart';

export 'package:movera/presentation/driver/support/support_conversation.dart'
    show MoveraClosedLine, MoveraSenderLine;
export 'package:movera/presentation/driver/support/support_words.dart';

/// The live build's Support (contract v0.9.0, owner 2026-10-27): the driver
/// writes to Movera, Admin › Support answers, and the answer shows here.
class LiveSupportInbox extends StatefulWidget {
  const LiveSupportInbox({
    super.key,
    required this.tickets,
    this.openTicketId,
    this.tripPicker,
    this.clock,
  });

  /// The trip picker the topics about a trip open (tests give one with
  /// fixed trips); default [TripPickerPage] on the driver's own trips.
  final Widget Function(String? topic)? tripPicker;

  /// Today's clock; tests give a fixed one.
  final DateTime Function()? clock;

  final ServerSupportTickets tickets;

  /// Contract v0.18.53 §75: the ticket a `support_reply` push tap
  /// (`movera-driver://support/{ticketId}`) opens over the list at once.
  final String? openTicketId;

  @override
  State<LiveSupportInbox> createState() => _LiveSupportInboxState();
}

class _LiveSupportInboxState extends State<LiveSupportInbox>
    with
        ReadsSupportAgain<LiveSupportInbox>,
        ComesBackOnline<LiveSupportInbox> {
  late Future<List<ServerTicket>> _list = _mine();

  /// The list; without a connection it is read again by itself
  /// ([ComesBackOnline]) when the connection is back.
  Future<List<ServerTicket>> _mine() => widget.tickets.mine().then(
    (list) {
      backOnline();
      return list;
    },
    onError: (Object error, StackTrace stack) {
      // Back online: the tickets and the topic rows are read again.
      retryWhenOffline(error, _reloadAll);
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
        builder: (_) => SupportConversation(
          ticketId: ticketId,
          tickets: widget.tickets,
          clock: widget.clock,
        ),
      ),
    );
    if (mounted) unawaited(readAgain());
    return again;
  }

  @override
  Future<void> readAgain() => read(widget.tickets.mine, (next) => _list = next);

  void _reload() {
    setState(() {
      _list = _mine();
    });
    shown = ++asked;
  }

  /// driver-support-2 (owner 2026-12-25): a topic about a trip asks for the
  /// trip first; back from there writes nothing. A driver without trips, or
  /// whose trips cannot be read, writes without one.
  Future<void> _write({String? category}) =>
      // Job 34: one page for four quick taps.
      openSingle<void>(context, () async {
        // The topics the page read for its rows: no second read.
        final start = await _start;
        if (!mounted) return;
        SupportTrip? trip;
        if (supportTripTopics.contains(category)) {
          final pick = await pickSupportTrip(
            context,
            topic: category,
            picker: widget.tripPicker,
          );
          if (pick == null || !mounted) return;
          if (pick.trip case final record?) trip = SupportTrip.ofRecord(record);
        }
        await openSupportWritePage(
          context,
          tickets: widget.tickets,
          topics: start.topics,
          ai: start.ai,
          category: category,
          trip: trip,
          tripPicker: widget.tripPicker,
          clock: widget.clock,
          // Help with one trip does not look for an older phone draft.
          phoneDrafts: trip == null ? LocalSupportRepository() : null,
          onChanged: () {
            if (mounted) unawaited(readAgain());
          },
          onNew: () {
            if (mounted) unawaited(_write());
          },
        );
      });

  void _reloadAll() {
    _reload();
    if (!mounted) return;
    // A block, not an arrow: setState must not get the Future back.
    setState(() {
      _start = widget.tickets.start();
      _topics = _start.then((start) => start.topics);
    });
  }

  /// The topics as rows on the page (wsup1), read with the tickets.
  late var _start = widget.tickets.start();
  late Future<List<String>?> _topics = _start.then((start) => start.topics);

  @override
  Widget build(BuildContext context) => SupportInboxPage(
    tickets: _list,
    topics: _topics,
    onWrite: () => _write(),
    onTopic: (category) => _write(category: category),
    onRetry: _reloadAll,
    clock: widget.clock,
    onTicket: (ticket) async {
      // Owner "Can't write": a solved ticket offers "New ticket".
      final again = await _openTicket(ticket.id);
      if (again == true && mounted) await _write();
    },
  );
}
