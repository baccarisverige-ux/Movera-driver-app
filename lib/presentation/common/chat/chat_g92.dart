import 'package:flutter/material.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/trip_chat_options.dart';
import 'package:movera/presentation/common/chat/components/chat_look.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_support_colours.dart';

/// Contract v0.18.56 §78 (G9 part 2, owner Q79–Q85): the chat's extra
/// pieces, kept out of chat.dart (Rule 25).

/// Owner Q81: one line under the chat header, "Problem? Use Support or
/// SOS"; the chat has no Report and no Block button.
class ChatHeaderLine extends StatelessWidget {
  const ChatHeaderLine({super.key, this.options});

  final TripChatOptions? options;

  /// The server's line in the driver's language, else the app's own.
  static String textOf(TripChatOptions? options) =>
      options?.headerLine[DriverAppTexts.language] ?? tr.chatHeaderLine;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('chat-header-line'),
    width: double.infinity,
    color: SupportColours.of(context).chatTile,
    padding: const EdgeInsets.fromLTRB(15.6, 9.6, 15.6, 8),
    child: Row(
      children: [
        Icon(
          Icons.shield_outlined,
          size: 16,
          color: MoveraTokens.of(context).label,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: KeepWordsText(
            textOf(options),
            style: MoveraPageText.style(
              12.7,
              weight: FontWeight.w500,
              color: MoveraTokens.of(context).label,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The quick-reply chips (G9-2.5): a tap sends the chip as a message.
class QuickReplyChips extends StatelessWidget {
  const QuickReplyChips({
    super.key,
    required this.replies,
    required this.onTap,
    this.dark = false,
  });

  final List<QuickReply> replies;
  final void Function(QuickReply reply) onTap;

  /// On the trip sheet's dark card.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    if (replies.isEmpty) return const SizedBox.shrink();
    return Semantics(
      container: true,
      label: tr.chatQuickReplies,
      child: SingleChildScrollView(
        key: const ValueKey<String>('chat-quick-replies'),
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final reply in replies)
              Padding(
                padding: EdgeInsets.only(right: dark ? 8 : 6.5),
                child: dark
                    ? _onDark(context, reply)
                    : _onWhite(context, reply),
              ),
          ],
        ),
      ),
    );
  }

  /// wmsg1: white with a thin line, 31.3 high in a touch area of 48.
  Widget _onWhite(BuildContext context, QuickReply reply) => OutlinedButton(
    key: ValueKey<String>('chat-quick-reply-${reply.id}'),
    onPressed: () => onTap(reply),
    style: OutlinedButton.styleFrom(
      backgroundColor: SupportColours.of(context).chipGround,
      foregroundColor: MoveraTokens.of(context).text,
      minimumSize: const Size(44, 31.3),
      padding: const EdgeInsets.symmetric(horizontal: 13.4, vertical: 4),
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      side: BorderSide(color: SupportColours.of(context).chipLine),
      shape: const StadiumBorder(),
      textStyle: MoveraPageText.style(13.7, weight: FontWeight.w500),
    ),
    child: Text(reply.textIn(DriverAppTexts.language)),
  );

  Widget _onDark(BuildContext context, QuickReply reply) => ActionChip(
    key: ValueKey<String>('chat-quick-reply-${reply.id}'),
    label: Text(reply.textIn(DriverAppTexts.language)),
    onPressed: () => onTap(reply),
    backgroundColor: SupportColours.of(context).chipOnDark,
    labelStyle: TextStyle(
      color: SupportColours.of(context).onChatToast,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    ),
    side: BorderSide.none,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  );
}

/// Under a message from the other side: "Translate to (language)", or,
/// while the translation shows, "See original" (owner 2026-11-10).
class ChatTranslateLink extends StatelessWidget {
  const ChatTranslateLink({
    super.key,
    required this.showingTranslation,
    required this.busy,
    required this.onTap,
  });

  final bool showingTranslation;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: ValueKey<String>(
      showingTranslation ? 'chat-see-original' : 'chat-translate',
    ),
    onTap: busy ? null : onTap,
    child: Padding(
      padding: chatLineRoom,
      child: Text(
        showingTranslation
            ? tr.chatSeeOriginal
            : tr.chatTranslateTo(tr.chatOwnLanguageName),
        style: MoveraPageText.style(
          12.05,
          weight: FontWeight.w500,
          color: busy
              ? MoveraTokens.of(context).textMuted
              : MoveraTokens.of(context).brandText,
          line: 14.6,
        ),
      ),
    ),
  );
}

/// What a translate tap says when nothing was translated.
String? translateNotice(TranslateResult result) => switch (result) {
  TranslateResult.translated => null,
  TranslateResult.comingSoon => tr.chatTranslationComingSoon,
  TranslateResult.off => tr.chatTranslationOff,
  TranslateResult.failed => tr.chatTranslationFailed,
};

/// §78: "120/2000" over the chat input, shown only in the last 10% of the
/// country's chat max length (no new wording: numbers only).
class ChatLengthCounter extends StatelessWidget {
  const ChatLengthCounter({
    super.key,
    required this.controller,
    required this.maxLength,
  });

  final TextEditingController controller;
  final int maxLength;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (_, value, _) {
      final length = value.text.characters.length;
      if (length < maxLength * 0.9) return const SizedBox.shrink();
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4, right: 12),
          child: Text(
            '$length/$maxLength',
            key: const ValueKey<String>('chat-length-counter'),
            style: MoveraPageText.style(
              12.05,
              color: length >= maxLength
                  ? MoveraTokens.of(context).danger
                  : MoveraTokens.of(context).label,
            ),
          ),
        ),
      );
    },
  );
}
