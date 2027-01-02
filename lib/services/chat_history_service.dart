import '../models/chat_conversation_model.dart';

/// Abstract contract for managing saved AI Chat conversations.
///
/// Offline development uses [MockChatHistoryService] (in-memory only, no
/// persistence package).
abstract class ChatHistoryService {
  /// Returns all saved conversations ordered newest-first by `updatedAt`.
  Future<List<ChatConversation>> getConversations();

  /// Inserts a new conversation or updates an existing one matching `id`.
  Future<ChatConversation> saveConversation(ChatConversation conversation);

  /// Deletes the saved conversation with [id].
  Future<void> deleteConversation(String id);
}
