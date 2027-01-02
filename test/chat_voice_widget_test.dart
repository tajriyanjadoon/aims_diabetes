import 'dart:async';

import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/providers/chat_provider.dart';
import 'package:aims_diabetes/screens/chat/chat_screen.dart';
import 'package:aims_diabetes/services/chat_service.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';
import 'package:aims_diabetes/services/voice_service.dart';
import 'package:aims_diabetes/widgets/chat/chat_message_bubble.dart';
import 'package:aims_diabetes/widgets/chat/chat_typing_indicator.dart';
import 'package:aims_diabetes/widgets/chat/chat_voice_bubble.dart';
import 'package:aims_diabetes/widgets/chat/voice_waveform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _DelayedVoiceReplyChatService implements ChatService {
  _DelayedVoiceReplyChatService(this.completer);

  final Completer<ChatMessage> completer;

  @override
  List<ChatMessage> initialMessages({String? userName}) => <ChatMessage>[
        ChatMessage(
          id: 'w1',
          role: ChatRole.assistant,
          text: 'Hi there — I\'m your AIMS assistant.',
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
  group('ChatVoiceBubble widget tests', () {
    testWidgets(
      'renders user and assistant voice bubbles with waveform, duration, playback toggle, and transcript toggle',
      (tester) async {
        final voice = FakeVoiceService(
          defaultPlaybackDuration: const Duration(seconds: 8),
        );
        final provider = ChatProvider(
          MockChatService(simulatedDelay: Duration.zero),
          DateTime.now,
          voice,
        );
        addTearDown(provider.dispose);

        final now = DateTime.now();
        final userVoice = ChatMessage(
          id: 'uv1',
          role: ChatRole.user,
          text: '',
          timestamp: now,
          kind: ChatMessageKind.voice,
          audioPath: '/tmp/user_voice.m4a',
          isAssetAudio: false,
          durationSeconds: 12,
        );
        final assistantVoice = ChatMessage(
          id: 'av1',
          role: ChatRole.assistant,
          text: 'Pair fiber-rich carbs with lean protein.',
          timestamp: now,
          kind: ChatMessageKind.voice,
          audioPath: MockChatService.assistantVoiceSampleAsset,
          isAssetAudio: true,
          durationSeconds: 8,
          transcript: 'Pair fiber-rich carbs with lean protein.',
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<ChatProvider>.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ChatMessageBubble(message: userVoice),
                    const SizedBox(height: 12),
                    ChatMessageBubble(message: assistantVoice),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(ChatVoiceBubble), findsNWidgets(2));
        expect(find.byType(VoiceWaveform), findsNWidgets(2));
        expect(find.text('0:12'), findsOneWidget);
        expect(find.text('0:08'), findsOneWidget);
        expect(find.text('View transcript'), findsOneWidget);
        expect(
          find.text('Pair fiber-rich carbs with lean protein.'),
          findsNothing,
        );

        // Tap play on assistant voice bubble -> toggles playback + shows pause icon.
        await tester.tap(find.byKey(const Key('voice_play_button_av1')));
        await tester.pump();

        expect(provider.playingMessageId, 'av1');
        expect(provider.isAudioPlaying, isTrue);
        expect(
          find.descendant(
            of: find.byKey(const Key('voice_play_button_av1')),
            matching: find.byIcon(Icons.pause_rounded),
          ),
          findsOneWidget,
        );

        // Tap again -> pauses and returns to play icon.
        await tester.tap(find.byKey(const Key('voice_play_button_av1')));
        await tester.pump();

        expect(provider.isAudioPlaying, isFalse);
        expect(
          find.descendant(
            of: find.byKey(const Key('voice_play_button_av1')),
            matching: find.byIcon(Icons.play_arrow_rounded),
          ),
          findsOneWidget,
        );

        // Toggle "View transcript" -> reveals inline transcript card, switches to "Hide transcript".
        await tester.tap(find.byKey(const Key('voice_transcript_toggle_av1')));
        await tester.pump();

        expect(find.text('Hide transcript'), findsOneWidget);
        expect(
          find.text('Pair fiber-rich carbs with lean protein.'),
          findsOneWidget,
        );

        // Toggle back -> hides transcript card.
        await tester.tap(find.byKey(const Key('voice_transcript_toggle_av1')));
        await tester.pump();

        expect(find.text('View transcript'), findsOneWidget);
        expect(
          find.text('Pair fiber-rich carbs with lean protein.'),
          findsNothing,
        );
      },
    );

    testWidgets('renders safely outside ChatProvider (ProviderNotFoundException guarded)',
        (tester) async {
      final voiceMsg = ChatMessage(
        id: 'iso_1',
        role: ChatRole.user,
        text: '',
        timestamp: DateTime.now(),
        kind: ChatMessageKind.voice,
        audioPath: '/tmp/clip.m4a',
        durationSeconds: 5,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ChatMessageBubble(message: voiceMsg),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ChatVoiceBubble), findsOneWidget);
      expect(find.text('0:05'), findsOneWidget);

      // Tapping play without ChatProvider is a safe no-op.
      await tester.tap(find.byKey(const Key('voice_play_button_iso_1')));
      await tester.pump();
      expect(find.byType(ChatVoiceBubble), findsOneWidget);
    });
  });

  group('ChatScreen voice recording & sending flow', () {
    testWidgets(
      'tapping mic starts recording bar, stop-and-send shows typing indicator and appends user + assistant voice bubbles',
      (tester) async {
        final completer = Completer<ChatMessage>();
        final voice = FakeVoiceService(nextRecordingDurationSeconds: 6);
        final provider = ChatProvider(
          _DelayedVoiceReplyChatService(completer),
          DateTime.now,
          voice,
        );
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<ChatProvider>.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ChatScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byKey(const Key('chat_mic_icon')), findsOneWidget);
        expect(find.byKey(const Key('chat_recording_bar')), findsNothing);

        // Tap mic -> recording bar appears.
        await tester.tap(find.byKey(const Key('chat_mic_icon')));
        await tester.pump(const Duration(milliseconds: 100));

        expect(provider.isRecording, isTrue);
        expect(find.byKey(const Key('chat_recording_bar')), findsOneWidget);
        expect(find.byKey(const Key('chat_record_cancel_button')), findsOneWidget);
        expect(find.byKey(const Key('chat_record_send_button')), findsOneWidget);

        // Tap stop-and-send -> recording stops, user voice bubble + typing indicator appear.
        await tester.tap(find.byKey(const Key('chat_record_send_button')));
        await tester.pump(const Duration(milliseconds: 100));

        expect(provider.isRecording, isFalse);
        expect(provider.isSending, isTrue);
        expect(find.byKey(const Key('chat_recording_bar')), findsNothing);
        expect(find.byType(ChatTypingIndicator), findsOneWidget);
        expect(find.byType(ChatVoiceBubble), findsOneWidget);
        expect(find.text('0:06'), findsOneWidget);

        // Complete assistant voice reply -> typing indicator disappears and 2 voice bubbles render.
        completer.complete(
          ChatMessage(
            id: 'av_reply',
            role: ChatRole.assistant,
            text: 'Voice reply transcript',
            timestamp: DateTime.now(),
            kind: ChatMessageKind.voice,
            audioPath: MockChatService.assistantVoiceSampleAsset,
            isAssetAudio: true,
            durationSeconds: 3,
            transcript: 'Voice reply transcript',
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 250));

        expect(provider.isSending, isFalse);
        expect(find.byType(ChatTypingIndicator), findsNothing);
        expect(find.byType(ChatVoiceBubble), findsNWidgets(2));
        expect(find.text('View transcript'), findsOneWidget);
      },
    );

    testWidgets('cancel discards active recording with no message added',
        (tester) async {
      final voice = FakeVoiceService();
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
        DateTime.now,
        voice,
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<ChatProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ChatScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final initialCount = provider.messages.length;

      await tester.tap(find.byKey(const Key('chat_mic_icon')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('chat_recording_bar')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chat_record_cancel_button')));
      await tester.pump(const Duration(milliseconds: 100));

      expect(provider.isRecording, isFalse);
      expect(find.byKey(const Key('chat_recording_bar')), findsNothing);
      expect(provider.messages, hasLength(initialCount));
      expect(find.byType(ChatVoiceBubble), findsNothing);
    });
  });
}
