import 'package:bluebubbles/database/models.dart';
import 'package:bluebubbles/services/services.dart';

/// Represents the messaging service carrying a chat.
///
/// Add new service types here. Set [isVisible] to false to define a service without
/// exposing it in the UI (e.g. RCS, which is defined but not yet shown).
enum ChatServiceType {
  iMessage(label: 'iMessage', isVisible: true),
  sms(label: 'SMS', isVisible: true),
  rcs(label: 'RCS', isVisible: false);

  const ChatServiceType({required this.label, required this.isVisible});

  final String label;
  final bool isVisible;

  /// The service string the backend expects for this type.
  String get method {
    switch (this) {
      case ChatServiceType.iMessage:
        return 'iMessage';
      case ChatServiceType.sms:
        return 'SMS';
      case ChatServiceType.rcs:
        return 'RCS';
    }
  }

  /// Whether chats of this type are iMessage chats.
  bool get isIMessageService => this == ChatServiceType.iMessage;

  /// How this service should be described in the UI right now.
  ///
  /// A green chat means something different depending on how the device is set up: it is
  /// carried by this phone's SIM when local SMS is on, and relayed through another Apple
  /// device when the user only has SMS forwarding configured.
  String get description {
    if (this != ChatServiceType.sms) return label;
    if (ss.settings.localSmsEnabled.value) return 'SMS';
    if (ss.settings.smsForwardingTargets.isNotEmpty) return 'SMS Forwarding';
    return 'Text Message';
  }

  static ChatServiceType fromChat(Chat chat) {
    return chat.isIMessage ? ChatServiceType.iMessage : ChatServiceType.sms;
  }

  /// Parses the service type from a chat GUID by inspecting the prefix before the first
  /// `;-;` or `;+;` separator.
  ///
  /// Examples:
  ///   `iMessage;-;+12345678901` → [ChatServiceType.iMessage]
  ///   `SMS;-;+12345678901`      → [ChatServiceType.sms]
  ///   `chat1a2b3c...`           → [ChatServiceType.iMessage] (group chat, no prefix)
  ///
  /// Chats created by this app use bare uuids and carry their service on the entity
  /// instead, so prefer [fromChat] where a [Chat] is available.
  static ChatServiceType fromGuid(String guid) {
    int sepIdx = guid.indexOf(';-;');
    if (sepIdx == -1) sepIdx = guid.indexOf(';+;');
    if (sepIdx == -1) return ChatServiceType.iMessage;

    final prefix = guid.substring(0, sepIdx).toUpperCase();
    switch (prefix) {
      case 'SMS':
        return ChatServiceType.sms;
      case 'RCS':
        return ChatServiceType.rcs;
      default:
        return ChatServiceType.iMessage;
    }
  }
}

/// Which services the conversation list is filtered to.
enum ChatServiceFilter {
  all(label: 'All'),
  iMessage(label: 'iMessage'),
  other(label: 'SMS & Other');

  const ChatServiceFilter({required this.label});

  final String label;

  bool matches(Chat chat) {
    switch (this) {
      case ChatServiceFilter.all:
        return true;
      case ChatServiceFilter.iMessage:
        return chat.isIMessage;
      case ChatServiceFilter.other:
        return !chat.isIMessage;
    }
  }
}
