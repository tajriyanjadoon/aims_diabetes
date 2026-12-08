import 'chat_message_model.dart';

/// Semantic category of a saved AI Chat conversation matching Figma
/// `02a · Chat History` (`124:434`) icon tiles.
enum ChatConversationCategory {
  general('general'),
  mealScan('meal_scan'),
  glucose('glucose'),
  exercise('exercise'),
  medication('medication');

  const ChatConversationCategory(this.key);

  /// Stable JSON serialization key.
  final String key;

  static ChatConversationCategory fromJson(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final category in ChatConversationCategory.values) {
      if (category.key == normalized || category.name.toLowerCase() == normalized) {
        return category;
      }
    }
    return ChatConversationCategory.general;
  }

  String toJson() => key;
}

/// A saved multi-message AI Chat conversation shown in `ChatHistoryScreen` and
/// loadable back into `ChatProvider`.
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.title,
    required this.preview,
    required this.category,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final String preview;
  final ChatConversationCategory category;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  ChatConversation copyWith({
    String? id,
    String? title,
    String? preview,
    ChatConversationCategory? category,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
  }) {
    return ChatConversation(
      id: id ?? this.id,
      title: title ?? this.title,
      preview: preview ?? this.preview,
      category: category ?? this.category,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final rawMessages = (json['messages'] as List<dynamic>?) ?? const <dynamic>[];
    final parsedMessages = rawMessages
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawUpdated = json['updated_at'] as String;
    final hasTz = rawUpdated.endsWith('Z') ||
        rawUpdated.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(rawUpdated);
    final updatedAt =
        DateTime.parse(hasTz ? rawUpdated : '${rawUpdated}Z').toLocal();

    return ChatConversation(
      id: json['id'] as String,
      title: json['title'] as String,
      preview: (json['preview'] as String?) ?? '',
      category: ChatConversationCategory.fromJson(json['category'] as String?),
      updatedAt: updatedAt,
      messages: parsedMessages,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'preview': preview,
        'category': category.toJson(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };
}
