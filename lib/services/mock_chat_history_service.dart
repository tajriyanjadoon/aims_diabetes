import '../core/dummy_data/dummy_chat_history.dart';
import '../core/network/api_exception.dart';
import '../models/chat_conversation_model.dart';
import 'chat_history_service.dart';

/// In-memory offline implementation of [ChatHistoryService].
///
/// - Seeds the 6 Figma `02a · Chat History` conversations relative to [clock]
///   (`DateTime.now` default).
/// - Supports [simulatedDelay] and [simulateError] / [simulatedErrorMessage]
///   for testing loading skeletons and error states.
/// - Zero network calls and zero persistence packages.
class MockChatHistoryService implements ChatHistoryService {
  MockChatHistoryService({
    List<ChatConversation>? initialConversations,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load chat history. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _store = initialConversations != null
            ? List<ChatConversation>.of(initialConversations)
            : dummyChatHistoryJson(now: (clock ?? DateTime.now)())
                .map(ChatConversation.fromJson)
                .toList();

  final Duration simulatedDelay;
  final bool simulateError;
  final String simulatedErrorMessage;
  final DateTime Function() _clock;
  final List<ChatConversation> _store;

  Future<void> _delayAndCheckError() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }
  }

  /// Current clock timestamp exposed for internal/test consistency.
  DateTime now() => _clock();

  @override
  Future<List<ChatConversation>> getConversations() async {
    await _delayAndCheckError();
    final sorted = List<ChatConversation>.of(_store)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List<ChatConversation>.unmodifiable(sorted);
  }

  @override
  Future<ChatConversation> saveConversation(
    ChatConversation conversation,
  ) async {
    await _delayAndCheckError();
    final index = _store.indexWhere((c) => c.id == conversation.id);
    if (index >= 0) {
      _store[index] = conversation;
    } else {
      _store.add(conversation);
    }
    return conversation;
  }

  @override
  Future<void> deleteConversation(String id) async {
    await _delayAndCheckError();
    _store.removeWhere((c) => c.id == id);
  }
}
