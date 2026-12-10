import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/chat_conversation_model.dart';
import '../models/chat_message_model.dart';
import '../services/chat_service.dart';
import '../services/mock_chat_service.dart';
import '../services/voice_service.dart';

/// State management provider for the offline AI Chat assistant.
///
/// Manages the conversation thread, sending/typing state, voice recording and
/// single-active voice playback via [VoiceService], errors, new-chat resets,
/// and logout cleanup via [clear].
class ChatProvider extends ChangeNotifier {
  ChatProvider([
    ChatService? service,
    DateTime Function()? clock,
    VoiceService? voiceService,
  ])  : _service = service ?? MockChatService(),
        _clock = clock ?? DateTime.now,
        _voiceService = voiceService;

  final ChatService _service;
  final DateTime Function() _clock;
  VoiceService? _voiceService;

  /// Lazily instantiates [DeviceVoiceService] only when voice functionality is
  /// actually used so tests exercising text-only chat never touch audio
  /// platform channels.
  VoiceService get _voice => _voiceService ??= DeviceVoiceService();

  final List<ChatMessage> _messages = <ChatMessage>[];
  String? _activeConversationId;
  bool _isSending = false;
  String? _errorMessage;
  bool _hasLoaded = false;
  int _nextUserMsgId = 1;

  // ── Voice Recording State ─────────────────────────────────────────────────
  bool _isRecording = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;

  // ── Voice Playback State (single-active) ──────────────────────────────────
  String? _playingMessageId;
  bool _isAudioPlaying = false;
  Duration _playbackPosition = Duration.zero;
  Duration _playbackDuration = Duration.zero;
  StreamSubscription<VoicePlaybackState>? _playbackSubscription;

  UnmodifiableListView<ChatMessage> get messages =>
      UnmodifiableListView<ChatMessage>(_messages);

  /// Identifier of the saved [ChatConversation] currently loaded, or `null`
  /// when viewing a brand-new unsaved thread.
  String? get activeConversationId => _activeConversationId;

  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;
  bool get hasLoaded => _hasLoaded;

  bool get isRecording => _isRecording;
  int get recordingSeconds => _recordingSeconds;

  String? get playingMessageId => _playingMessageId;
  bool get isAudioPlaying => _isAudioPlaying;
  Duration get playbackPosition => _playbackPosition;
  Duration get playbackDuration => _playbackDuration;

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

  // ── Voice Recording Actions ───────────────────────────────────────────────

  /// Checks microphone permission and starts recording a voice message.
  ///
  /// If permission is denied, sets a clear [errorMessage] and returns `false`
  /// without starting the recorder or timer.
  Future<bool> startRecording() async {
    if (_isRecording || _isSending) return false;

    await stopPlayback();

    try {
      final allowed = await _voice.hasPermission();
      if (!allowed) {
        _errorMessage =
            'Microphone permission is required to record voice messages.';
        notifyListeners();
        return false;
      }

      await _voice.startRecording();
      _isRecording = true;
      _recordingSeconds = 0;
      _errorMessage = null;
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_isRecording) return;
        _recordingSeconds++;
        notifyListeners();
      });
      notifyListeners();
      return true;
    } catch (e) {
      _recordingTimer?.cancel();
      _recordingTimer = null;
      _isRecording = false;
      _recordingSeconds = 0;
      _errorMessage = e is ApiException ? e.message : e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Stops the active recording, appends the user's voice message to the
  /// thread, requests the assistant's voice reply, and appends it on success.
  Future<bool> stopAndSendRecording() async {
    if (!_isRecording || _isSending) return false;

    _recordingTimer?.cancel();
    _recordingTimer = null;
    _isRecording = false;
    _recordingSeconds = 0;

    VoiceRecording? recording;
    try {
      recording = await _voice.stopRecording();
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      notifyListeners();
      return false;
    }

    if (recording == null) {
      notifyListeners();
      return false;
    }

    final userVoiceMessage = ChatMessage(
      id: 'user_voice_${_nextUserMsgId++}',
      role: ChatRole.user,
      text: '',
      timestamp: _clock(),
      kind: ChatMessageKind.voice,
      audioPath: recording.path,
      isAssetAudio: false,
      durationSeconds: recording.durationSeconds,
    );

    _messages.add(userVoiceMessage);
    _hasLoaded = true;
    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final reply = await _service.sendVoiceMessage(
        audioPath: recording.path,
        durationSeconds: recording.durationSeconds,
      );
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

  /// Cancels the active recording, deletes any temporary audio file, and resets
  /// recording state without adding a message to the thread.
  Future<void> cancelRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final wasRecording = _isRecording;
    _isRecording = false;
    _recordingSeconds = 0;
    if (wasRecording) {
      try {
        await _voiceService?.cancelRecording();
      } catch (_) {
        // Best-effort cleanup of temp recording.
      }
      notifyListeners();
    }
  }

  // ── Voice Playback Actions ────────────────────────────────────────────────

  void _ensurePlaybackSubscription() {
    if (_playbackSubscription != null) return;
    _playbackSubscription = _voice.playbackStream.listen((state) {
      if (state.completed) {
        _playingMessageId = null;
        _isAudioPlaying = false;
        _playbackPosition = Duration.zero;
        _playbackDuration = Duration.zero;
        notifyListeners();
        return;
      }
      if (_playingMessageId == null) return;
      _isAudioPlaying = state.isPlaying;
      _playbackPosition = state.position;
      if (state.duration > Duration.zero) {
        _playbackDuration = state.duration;
      }
      notifyListeners();
    });
  }

  /// Toggles playback for a voice [message].
  ///
  /// - If [message] is already playing, pauses playback.
  /// - Otherwise stops any other active playback and starts playing [message].
  Future<void> togglePlayback(ChatMessage message) async {
    if (!message.isVoice ||
        message.audioPath == null ||
        message.audioPath!.isEmpty) {
      return;
    }

    if (_playingMessageId == message.id && _isAudioPlaying) {
      try {
        await _voice.pause();
        _isAudioPlaying = false;
        notifyListeners();
      } catch (e) {
        _errorMessage = e is ApiException ? e.message : e.toString();
        notifyListeners();
      }
      return;
    }

    if (_playingMessageId != null && _playingMessageId != message.id) {
      try {
        await _voice.stopPlayback();
      } catch (_) {
        // Proceed to start the new clip.
      }
    }

    _ensurePlaybackSubscription();
    _playingMessageId = message.id;
    _isAudioPlaying = true;
    _playbackPosition = Duration.zero;
    _playbackDuration = Duration(seconds: message.durationSeconds ?? 0);
    _errorMessage = null;
    notifyListeners();

    try {
      await _voice.play(message.audioPath!, isAsset: message.isAssetAudio);
    } catch (e) {
      _playingMessageId = null;
      _isAudioPlaying = false;
      _playbackPosition = Duration.zero;
      _playbackDuration = Duration.zero;
      _errorMessage = e is ApiException ? e.message : e.toString();
      notifyListeners();
    }
  }

  /// Stops active voice playback and resets playback state.
  Future<void> stopPlayback() async {
    if (_playingMessageId == null && !_isAudioPlaying) return;
    _playingMessageId = null;
    _isAudioPlaying = false;
    _playbackPosition = Duration.zero;
    _playbackDuration = Duration.zero;
    notifyListeners();
    try {
      await _voiceService?.stopPlayback();
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  void _cleanupVoiceResources() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final wasRecording = _isRecording;
    _isRecording = false;
    _recordingSeconds = 0;

    final wasPlaying = _playingMessageId != null || _isAudioPlaying;
    _playingMessageId = null;
    _isAudioPlaying = false;
    _playbackPosition = Duration.zero;
    _playbackDuration = Duration.zero;

    final sub = _playbackSubscription;
    _playbackSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }

    if (wasRecording && _voiceService != null) {
      unawaited(_voiceService!.cancelRecording().catchError((_) {}));
    }
    if (wasPlaying && _voiceService != null) {
      unawaited(_voiceService!.stopPlayback().catchError((_) {}));
    }
  }

  /// Loads a saved [conversation] into the active thread.
  ///
  /// Stops any active voice playback or recording first, replaces [_messages]
  /// with [conversation.messages], records [activeConversationId], and marks
  /// the thread as loaded.
  void loadConversation(ChatConversation conversation) {
    _cleanupVoiceResources();
    _messages
      ..clear()
      ..addAll(conversation.messages);
    _activeConversationId = conversation.id;
    _hasLoaded = true;
    _isSending = false;
    _errorMessage = null;
    notifyListeners();
  }

  /// Resets the conversation to a fresh welcome message (e.g. header `+`).
  void startNewChat({String? userName}) {
    _cleanupVoiceResources();
    _messages
      ..clear()
      ..addAll(_service.initialMessages(userName: userName));
    _activeConversationId = null;
    _hasLoaded = true;
    _isSending = false;
    _errorMessage = null;
    notifyListeners();
  }

  /// Clears all messages and resets state for logout.
  void clear() {
    _cleanupVoiceResources();
    _messages.clear();
    _activeConversationId = null;
    _hasLoaded = false;
    _isSending = false;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _cleanupVoiceResources();
    final voice = _voiceService;
    _voiceService = null;
    if (voice != null) {
      unawaited(voice.dispose().catchError((_) {}));
    }
    super.dispose();
  }
}
