import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Chooses between iMessage and SMS when starting a new chat.
///
/// Extracted so rebuilds are isolated to just the toggle buttons.
class MessageTypeToggle extends StatelessWidget {
  const MessageTypeToggle({
    super.key,
    required this.selectedService,
    required this.onToggle,
  });

  final ChatServiceType selectedService;
  final Function(int) onToggle;

  @override
  Widget build(BuildContext context) {
    final isIMessage = selectedService.isIMessageService;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.0).add(const EdgeInsets.only(bottom: 5.0)),
      child: ToggleButtons(
        constraints: BoxConstraints(minWidth: (ns.width(context) - 35) / 2),
        fillColor: context.theme.colorScheme.bubble(context, isIMessage).withOpacity(0.2),
        splashColor: context.theme.colorScheme.bubble(context, isIMessage).withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        selectedBorderColor: context.theme.colorScheme.bubble(context, isIMessage),
        selectedColor: context.theme.colorScheme.bubble(context, isIMessage),
        isSelected: [isIMessage, !isIMessage],
        onPressed: onToggle,
        children: [
          const Row(
            children: [
              Padding(
                padding: EdgeInsets.all(8.0),
                child: Text("iMessage"),
              ),
              Icon(CupertinoIcons.chat_bubble, size: 16),
            ],
          ),
          Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(ChatServiceType.sms.description),
              ),
              const Icon(Icons.messenger_outline, size: 16),
            ],
          ),
        ],
      ),
    );
  }
}
