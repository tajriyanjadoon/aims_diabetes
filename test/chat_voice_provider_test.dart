import 'dart:async';

import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/providers/chat_provider.dart';
import 'package:aims_diabetes/services/chat_service.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';
import 'package:aims_diabetes/services/voice_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedVoiceChatService implements ChatService {
  _DelayedVoiceChatService(this.completer);

  final Completer<ChatMessage> completer;

  @override
  List<ChatMessage> initialMessages({String? userName}) => <ChatMessage>[
        ChatMessage(
          id: 'w1',
          role: ChatRole.assistant,
          text: 'Welcome!',
          timestamp: DateTime.now(),
        ),
      ];

  @override
  Future<ChatMessage> sendMessage(String text) => completer.future;

  @override
  Future<ChatMessage> sendVoiceMessage({
    required String audioPath,
    required int durationSeconds,
  }) =>
      completer.future;
}

void main() {
  group('ChatProvider voice recording', () {
    test('startRecording sets isRecording when permission is granted', () async {
      final voice = FakeVoiceService(permissionGranted: true);
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      expect(provider.isRecording, isFalse);
      final started = await provider.startRecording();

      expect(started, isTrue);
      expect(provider.isRecording, isTrue);
      expect(voice.isRecording, isTrue);
      expect(provider.errorMessage, isNull);
    });

    test('permission-denied sets clear errorMessage and does not record', () async {
      final voice = FakeVoiceService(permissionGranted: false);
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      final started = await provider.startRecording();

      expect(started, isFalse);
      expect(provider.isRecording, isFalse);
      expect(voice.isRecording, isFalse);
      expect(provider.errorMessage, isNotNull);
      expect(provider.errorMessage!.toLowerCase(), contains('permission'));
    });

    test('stopAndSendRecording appends user voice message, drives isSending, and appends assistant voice reply',
        () async {
      final now = DateTime.now();
      final completer = Completer<ChatMessage>();
      final voice = FakeVoiceService(nextRecordingDurationSeconds: 9);
      final provider = ChatProvider(
        _DelayedVoiceChatService(completer),
        () => now,
        voice,
      );
      addTearDown(provider.dispose);

      provider.loadInitial();
      expect(await provider.startRecording(), isTrue);

      final sendFuture = provider.stopAndSendRecording();
      await Future<void>.delayed(Duration.zero);

      // Immediately after stopping: recording stopped, user voice message added, isSending true.
      expect(provider.isRecording, isFalse);
      expect(provider.isSending, isTrue);
      expect(provider.messages, hasLength(2));
      final userVoice = provider.messages.last;
      expect(userVoice.isUser, isTrue);
      expect(userVoice.isVoice, isTrue);
      expect(userVoice.audioPath, isNotNull);
      expect(userVoice.isAssetAudio, isFalse);
      expect(userVoice.durationSeconds, 9);
      expect(userVoice.transcript, isNull);

      completer.complete(
        ChatMessage(
          id: 'av1',
          role: ChatRole.assistant,
          text: 'Assistant transcript',
          timestamp: now,
          kind: ChatMessageKind.voice,
          audioPath: MockChatService.assistantVoiceSampleAsset,
          isAssetAudio: true,
          durationSeconds: 3,
          transcript: 'Assistant transcript',
        ),
      );
      final ok = await sendFuture;

      expect(ok, isTrue);
      expect(provider.isSending, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.messages, hasLength(3));
      final assistantVoice = provider.messages.last;
      expect(assistantVoice.isAssistant, isTrue);
      expect(assistantVoice.isVoice, isTrue);
      expect(assistantVoice.isAssetAudio, isTrue);
      expect(assistantVoice.transcript, 'Assistant transcript');
    });

    test('cancelRecording resets state and appends no message', () async {
      final voice = FakeVoiceService();
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      provider.loadInitial();
      expect(await provider.startRecording(), isTrue);
      expect(provider.isRecording, isTrue);

      await provider.cancelRecording();

      expect(provider.isRecording, isFalse);
      expect(provider.recordingSeconds, 0);
      expect(voice.isRecording, isFalse);
      expect(provider.messages, hasLength(1));
    });
  });

  group('ChatProvider voice playback & cleanup', () {
    ChatMessage makeVoiceMsg(String id, String path, {bool isAsset = false}) {
      return ChatMessage(
        id: id,
        role: isAsset ? ChatRole.assistant : ChatRole.user,
        text: '',
        timestamp: DateTime.now(),
        kind: ChatMessageKind.voice,
        audioPath: path,
        isAssetAudio: isAsset,
        durationSeconds: 8,
        transcript: isAsset ? 'Canned transcript' : null,
      );
    }

    test('togglePlayback starts, updates position from playbackStream, pauses, and resets on completed',
        () async {
      final voice = FakeVoiceService(
        defaultPlaybackDuration: const Duration(seconds: 8),
      );
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      final msg = makeVoiceMsg(
        'v1',
        MockChatService.assistantVoiceSampleAsset,
        isAsset: true,
      );

      await provider.togglePlayback(msg);
      await Future<void>.delayed(Duration.zero);

      expect(provider.playingMessageId, 'v1');
      expect(provider.isAudioPlaying, isTrue);
      expect(provider.playbackDuration, const Duration(seconds: 8));
      expect(voice.lastPlayedPath, MockChatService.assistantVoiceSampleAsset);
      expect(voice.lastPlayedIsAsset, isTrue);

      // Position updates from playbackStream.
      voice.emitPlaybackState(
        const VoicePlaybackState(
          isPlaying: true,
          position: Duration(seconds: 3),
          duration: Duration(seconds: 8),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.playbackPosition, const Duration(seconds: 3));

      // Toggling the same message pauses playback.
      await provider.togglePlayback(msg);
      await Future<void>.delayed(Duration.zero);
      expect(provider.playingMessageId, 'v1');
      expect(provider.isAudioPlaying, isFalse);

      // Completion resets playback state cleanly.
      voice.simulatePlaybackComplete();
      await Future<void>.delayed(Duration.zero);
      expect(provider.playingMessageId, isNull);
      expect(provider.isAudioPlaying, isFalse);
      expect(provider.playbackPosition, Duration.zero);
      expect(provider.playbackDuration, Duration.zero);
    });

    test('starting playback on a second message stops the first (single-active)', () async {
      final voice = FakeVoiceService();
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      final first = makeVoiceMsg('v1', '/tmp/first.m4a');
      final second = makeVoiceMsg('v2', '/tmp/second.m4a');

      await provider.togglePlayback(first);
      expect(provider.playingMessageId, 'v1');
      expect(voice.lastPlayedPath, '/tmp/first.m4a');

      await provider.togglePlayback(second);
      expect(provider.playingMessageId, 'v2');
      expect(provider.isAudioPlaying, isTrue);
      expect(voice.lastPlayedPath, '/tmp/second.m4a');
    });

    test('startNewChat and clear stop playback and cancel active recording', () async {
      final voice = FakeVoiceService();
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      provider.loadInitial();
      final msg = makeVoiceMsg('v1', '/tmp/clip.m4a');
      await provider.togglePlayback(msg);
      expect(provider.playingMessageId, 'v1');

      provider.startNewChat();
      await Future<void>.delayed(Duration.zero);
      expect(provider.playingMessageId, isNull);
      expect(provider.isAudioPlaying, isFalse);

      expect(await provider.startRecording(), isTrue);
      expect(provider.isRecording, isTrue);

      provider.clear();
      await Future<void>.delayed(Duration.zero);
      expect(provider.isRecording, isFalse);
      expect(voice.isRecording, isFalse);
      expect(provider.messages, isEmpty);
    });
  });
}
