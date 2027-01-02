import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/chat_conversation_model.dart';
import '../services/chat_history_service.dart';
import '../services/mock_chat_history_service.dart';

/// State management provider for saved AI Chat conversations (`02a · Chat History`).
///
/// Manages the newest-first list of [ChatConversation]s, case-insensitive
/// search filtering across title + preview, upsert/delete mutations, and
/// logout cleanup via [clear].
class ChatHistoryProvider extends ChangeNotifier {
  ChatHistoryProvider([ChatHistoryService? service])
      : _service = service ?? MockChatHistoryService();

  final ChatHistoryService _service;

  List<ChatConversation> _conversations = <ChatConversation>[];
  String _searchQuery = '';
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  UnmodifiableListView<ChatConversation> get conversations =>
      UnmodifiableListView<ChatConversation>(_conversations);

  /// Conversations filtered case-insensitively by [searchQuery] across both
  /// `title` and `preview` (preserves newest-first ordering).
  List<ChatConversation> get filteredConversations {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return List<ChatConversation>.unmodifiable(_conversations);
    }
    return List<ChatConversation>.unmodifiable(
      _conversations.where(
        (c) =>
            c.title.toLowerCase().contains(q) ||
            c.preview.toLowerCase().contains(q),
      ),
    );
  }

  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;

  /// Loads saved conversations from [_service].
  ///
  /// Guarded against duplicate concurrent loads and redundant fetches unless
  /// [refresh] is `true`.
  Future<void> loadInitial({bool refresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final loaded = await _service.getConversations();
      _conversations = List<ChatConversation>.of(loaded)
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates the active search filter query.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Adds a new conversation or updates an existing one by `id`, then re-sorts
  /// newest-first by `updatedAt`.
  Future<bool> upsertConversation(ChatConversation conversation) async {
    try {
      final saved = await _service.saveConversation(conversation);
      final index = _conversations.indexWhere((c) => c.id == saved.id);
      if (index >= 0) {
        _conversations[index] = saved;
      } else {
        _conversations.add(saved);
      }
      _conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      _hasLoaded = true;
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Deletes the saved conversation matching [id].
  Future<bool> deleteConversation(String id) async {
    try {
      await _service.deleteConversation(id);
      _conversations.removeWhere((c) => c.id == id);
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Clears all cached conversations and resets state for logout.
  void clear() {
    _conversations = <ChatConversation>[];
    _searchQuery = '';
    _isLoading = false;
    _hasLoaded = false;
    _errorMessage = null;
    notifyListeners();
  }
}
