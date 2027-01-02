import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';
import 'package:aims_diabetes/services/voice_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChatMessage voice model & backwards compatibility', () {
    test('absent kind parses as text and text toJson stays backwards compatible', () {
      final now = DateTime.now();
      final legacyJson = <String, dynamic>{
        'id': 'm1',
        'role': 'user',
        'text': 'What is my target glucose?',
        'timestamp': now.toIso8601String(),
      };

      final parsed = ChatMessage.fromJson(legacyJson);
      expect(parsed.kind, ChatMessageKind.text);
      expect(parsed.isVoice, isFalse);
      expect(parsed.audioPath, isNull);
      expect(parsed.isAssetAudio, isFalse);
      expect(parsed.durationSeconds, isNull);
      expect(parsed.transcript, isNull);

      final serialized = parsed.toJson();
      expect(serialized.containsKey('kind'), isFalse);
      expect(serialized.containsKey('audio_path'), isFalse);
      expect(serialized.containsKey('is_asset_audio'), isFalse);
      expect(serialized.containsKey('duration_seconds'), isFalse);
      expect(serialized.containsKey('transcript'), isFalse);
      expect(serialized['text'], 'What is my target glucose?');
    });

    test('voice fields round-trip through toJson, fromJson, and copyWith', () {
      final now = DateTime.now();
      final voiceMsg = ChatMessage(
        id: 'v1',
        role: ChatRole.assistant,
        text: 'Sample transcript',
        timestamp: now,
        kind: ChatMessageKind.voice,
        audioPath: MockChatService.assistantVoiceSampleAsset,
        isAssetAudio: true,
        durationSeconds: 3,
        transcript: 'Sample transcript',
      );

      expect(voiceMsg.isVoice, isTrue);

      final roundTrip = ChatMessage.fromJson(voiceMsg.toJson());
      expect(roundTrip.id, 'v1');
      expect(roundTrip.role, ChatRole.assistant);
      expect(roundTrip.kind, ChatMessageKind.voice);
      expect(roundTrip.isVoice, isTrue);
      expect(roundTrip.audioPath, MockChatService.assistantVoiceSampleAsset);
      expect(roundTrip.isAssetAudio, isTrue);
      expect(roundTrip.durationSeconds, 3);
      expect(roundTrip.transcript, 'Sample transcript');

      final updated = roundTrip.copyWith(durationSeconds: 8, isAssetAudio: false);
      expect(updated.durationSeconds, 8);
      expect(updated.isAssetAudio, isFalse);
      expect(updated.kind, ChatMessageKind.voice);
    });
  });

  group('FakeVoiceService', () {
    test('startRecording -> stopRecording returns path and duration', () async {
      final voice = FakeVoiceService(nextRecordingDurationSeconds: 12);
      addTearDown(voice.dispose);

      expect(await voice.hasPermission(), isTrue);
      expect(voice.isRecording, isFalse);

      await voice.startRecording();
      expect(voice.isRecording, isTrue);

      final recording = await voice.stopRecording();
      expect(voice.isRecording, isFalse);
      expect(recording, isNotNull);
      expect(recording!.path, isNotEmpty);
      expect(recording.durationSeconds, 12);

      // Stopping again when idle returns null.
      expect(await voice.stopRecording(), isNull);
    });

    test('cancelRecording clears active recording without producing a file', () async {
      final voice = FakeVoiceService();
      addTearDown(voice.dispose);

      await voice.startRecording();
      expect(voice.isRecording, isTrue);

      await voice.cancelRecording();
      expect(voice.isRecording, isFalse);
      expect(await voice.stopRecording(), isNull);
    });

    test('startRecording throws ApiException when permission is denied', () async {
      final voice = FakeVoiceService(permissionGranted: false);
      addTearDown(voice.dispose);

      expect(await voice.hasPermission(), isFalse);
      await expectLater(
        voice.startRecording(),
        throwsA(isA<ApiException>()),
      );
      expect(voice.isRecording, isFalse);
    });

    test('play, pause, seek, stopPlayback, and completion drive playbackStream', () async {
      final voice = FakeVoiceService(
        defaultPlaybackDuration: const Duration(seconds: 10),
      );
      addTearDown(voice.dispose);

      final events = <VoicePlaybackState>[];
      final sub = voice.playbackStream.listen(events.add);
      addTearDown(sub.cancel);

      await voice.play('audio/assistant_voice_sample.wav', isAsset: true);
      expect(voice.lastPlayedPath, 'audio/assistant_voice_sample.wav');
      expect(voice.lastPlayedIsAsset, isTrue);

      await voice.seek(const Duration(seconds: 4));
      await voice.pause();
      voice.simulatePlaybackComplete();
      await voice.stopPlayback();

      await Future<void>.delayed(Duration.zero);

      expect(events, hasLength(5));
      expect(events[0].isPlaying, isTrue);
      expect(events[0].duration, const Duration(seconds: 10));
      expect(events[0].position, Duration.zero);

      expect(events[1].position, const Duration(seconds: 4));
      expect(events[1].completed, isFalse);

      expect(events[2].isPlaying, isFalse);
      expect(events[2].completed, isFalse);

      expect(events[3].isPlaying, isFalse);
      expect(events[3].completed, isTrue);
      expect(events[3].position, const Duration(seconds: 10));

      expect(events[4].isPlaying, isFalse);
      expect(events[4].position, Duration.zero);
      expect(events[4].completed, isFalse);
    });
  });

  group('MockChatService.sendVoiceMessage', () {
    test('returns an assistant voice message with bundled asset, duration, and transcript',
        () async {
      final now = DateTime.now();
      final service = MockChatService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );

      final first = await service.sendVoiceMessage(
        audioPath: '/tmp/user_clip.m4a',
        durationSeconds: 7,
      );
      final second = await service.sendVoiceMessage(
        audioPath: '/tmp/user_clip_2.m4a',
        durationSeconds: 4,
      );

      expect(first.role, ChatRole.assistant);
      expect(first.kind, ChatMessageKind.voice);
      expect(first.isVoice, isTrue);
      expect(first.isAssetAudio, isTrue);
      expect(first.audioPath, MockChatService.assistantVoiceSampleAsset);
      expect(
        first.durationSeconds,
        MockChatService.assistantVoiceSampleDurationSeconds,
      );
      expect(first.transcript, isNotNull);
      expect(first.transcript, isNotEmpty);
      expect(first.timestamp, now);

      // Rotates to the next canned transcript on subsequent voice replies.
      expect(second.transcript, isNot(first.transcript));
    });

    test('throws ApiException when simulateError is true', () async {
      final service = MockChatService(
        simulatedDelay: Duration.zero,
        simulateError: true,
      );

      await expectLater(
        service.sendVoiceMessage(audioPath: '/tmp/clip.m4a', durationSeconds: 3),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
