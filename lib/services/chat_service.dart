import '../models/chat_message_model.dart';

/// Contract for the AI Chat assistant service.
///
/// Offline mock implementations return scripted, non-diagnostic educational
/// replies without calling any external LLM or network backend.
abstract class ChatService {
  /// Returns the initial welcome message(s) for a fresh chat thread.
  List<ChatMessage> initialMessages({String? userName});

  /// Sends a user prompt [text] and returns the assistant's reply.
  Future<ChatMessage> sendMessage(String text);

  /// Sends a recorded user voice clip and returns the assistant's voice reply
  /// (with bundled audio and transcript in mock mode).
  Future<ChatMessage> sendVoiceMessage({
    required String audioPath,
    required int durationSeconds,
  });
}
