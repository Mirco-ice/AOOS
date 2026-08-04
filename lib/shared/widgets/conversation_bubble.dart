import 'package:flutter/material.dart';
import '../localization/localization_service.dart';

/// A single message in a conversation history.
class ConversationEntry {
  final bool fromUser;
  final String text;

  const ConversationEntry.user(this.text) : fromUser = true;
  const ConversationEntry.agent(this.text) : fromUser = false;
}

/// A chat-style message bubble shared by the Department and the Board
/// conversations.
///
/// Messages are chat bubbles: plain selectable text on both sides. A Markdown
/// document is never rendered inside a conversation.
class ConversationBubble extends StatelessWidget {
  final bool fromUser;
  final String text;

  const ConversationBubble({super.key, required this.fromUser, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayText =
        text.isEmpty ? LocalizationService.instance.t('working') : text;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        margin: const EdgeInsets.symmetric(vertical: 4.0),
        padding: const EdgeInsets.all(10.0),
        decoration: BoxDecoration(
          color: fromUser
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SelectableText(displayText, style: theme.textTheme.bodySmall),
      ),
    );
  }
}
