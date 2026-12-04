import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/chat_message_model.dart';
import '../services/chat_service.dart';
import '../services/mock_chat_service.dart';

/// State management provider for the offline AI Chat assistant.
///
/// Manages the conversation thread, sending/typing state, errors, new-chat
/// resets, and logout cleanup via [clear].
class ChatProvider extends ChangeNotifier {
  ChatProvider([
    ChatService? service,
    DateTime Function()? clock,
  ])  : _service = service ?? MockChatService(),
        _clock = clock ?? DateTime.now;

  final ChatService _service;
  final DateTime Function() _clock;

  final List<ChatMessage> _messages = <ChatMessage>[];
  bool _isSending = false;
  String? _errorMessage;
  bool _hasLoaded = false;
  int _nextUserMsgId = 1;

  UnmodifiableListView<ChatMessage> get messages =>
      UnmodifiableListView<ChatMessage>(_messages);

  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;
  bool get hasLoaded => _hasLoaded;

  /// Seeds the initial welcome message if the thread has not been loaded yet.
  void loadInitial({String? userName}) {
    if (_hasLoaded && _messages.isNotEmpty) return;

    _messages
      ..clear()
      ..addAll(_service.initialMessages(userName: userName));
    _hasLoaded = true;
    _errorMessage = null;
    notifyListeners();
  }

  /// Appends the user's message immediately, requests a scripted assistant
  /// reply, and appends it on success.
  ///
  /// Guards against empty input and duplicate concurrent sends. On failure,
  /// keeps the user's message in the thread and surfaces [errorMessage].
  Future<bool> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isSending) return false;

    final userMessage = ChatMessage(
      id: 'user_${_nextUserMsgId++}',
      role: ChatRole.user,
      text: trimmed,
      timestamp: _clock(),
    );

    _messages.add(userMessage);
    _hasLoaded = true;
    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final reply = await _service.sendMessage(trimmed);
      _messages.add(reply);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  /// Resets the conversation to a fresh welcome message (e.g. header `+`).
  void startNewChat({String? userName}) {
    _messages
      ..clear()
      ..addAll(_service.initialMessages(userName: userName));
    _hasLoaded = true;
    _isSending = false;
    _errorMessage = null;
    notifyListeners();
  }

  /// Clears all messages and resets state for logout.
  void clear() {
    _messages.clear();
    _hasLoaded = false;
    _isSending = false;
    _errorMessage = null;
    notifyListeners();
  }
}
