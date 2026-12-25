import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/models/chat_conversation_model.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/chat_history_provider.dart';
import 'package:aims_diabetes/providers/chat_provider.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_chat_history_service.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';
import 'package:aims_diabetes/services/voice_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  group('ChatHistoryProvider', () {
    test('loadInitial loads 6 conversations newest-first and sets hasLoaded',
        () async {
      final now = DateTime(2027, 5, 14, 15, 0);
      final provider = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );

      expect(provider.hasLoaded, isFalse);
      expect(provider.conversations, isEmpty);

      await provider.loadInitial();

      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.conversations, hasLength(6));
      expect(provider.conversations.first.title, 'Metformin & fasting');
      expect(provider.filteredConversations, hasLength(6));
    });

    test('setSearchQuery filters case-insensitively across title and preview',
        () async {
      final now = DateTime(2027, 5, 14, 15, 0);
      final provider = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );
      await provider.loadInitial();

      // Match by title
      provider.setSearchQuery('CHICKEN');
      expect(provider.filteredConversations, hasLength(1));
      expect(
        provider.filteredConversations.first.title,
        'Meal scan — chicken salad',
      );

      // Match by preview text ("dawn phenomenon" appears only in preview)
      provider.setSearchQuery('dawn phenomenon');
      expect(provider.filteredConversations, hasLength(1));
      expect(
        provider.filteredConversations.first.title,
        'Morning highs explained',
      );

      // Empty query restores full list
      provider.setSearchQuery('');
      expect(provider.filteredConversations, hasLength(6));
    });

    test('upsertConversation adds new and updates existing in place sorted newest-first',
        () async {
      final now = DateTime(2027, 5, 14, 15, 0);
      final provider = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );
      await provider.loadInitial();

      final added = ChatConversation(
        id: 'conv_custom',
        title: 'Water intake question',
        preview: 'Stay well hydrated throughout the day.',
        category: ChatConversationCategory.general,
        updatedAt: now.add(const Duration(minutes: 1)),
        messages: <ChatMessage>[
          ChatMessage(
            id: 'cm1',
            role: ChatRole.user,
            text: 'How much water?',
            timestamp: now,
          ),
        ],
      );

      expect(await provider.upsertConversation(added), isTrue);
      expect(provider.conversations, hasLength(7));
      expect(provider.conversations.first.id, 'conv_custom');

      // Update an older conversation with a newer timestamp -> moves to top without duplicating.
      final older = provider.conversations
          .firstWhere((c) => c.id == 'conv_medication_timing');
      final bumped = older.copyWith(
        preview: 'Updated medication timing note',
        updatedAt: now.add(const Duration(minutes: 10)),
      );
      expect(await provider.upsertConversation(bumped), isTrue);
      expect(provider.conversations, hasLength(7));
      expect(provider.conversations.first.id, 'conv_medication_timing');
      expect(
        provider.conversations.first.preview,
        'Updated medication timing note',
      );
    });

    test('deleteConversation removes entry and clear() resets all state',
        () async {
      final now = DateTime(2027, 5, 14, 15, 0);
      final provider = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );
      await provider.loadInitial();

      expect(await provider.deleteConversation('conv_walking_after_meals'),
          isTrue);
      expect(provider.conversations, hasLength(5));
      expect(
        provider.conversations.any((c) => c.id == 'conv_walking_after_meals'),
        isFalse,
      );

      provider.setSearchQuery('metformin');
      provider.clear();
      expect(provider.conversations, isEmpty);
      expect(provider.searchQuery, isEmpty);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, isNull);
    });

    test('simulateError surfaces errorMessage cleanly', () async {
      final provider = ChatHistoryProvider(
        MockChatHistoryService(
          simulatedDelay: Duration.zero,
          simulateError: true,
          simulatedErrorMessage: 'Could not fetch history',
        ),
      );

      await provider.loadInitial();

      expect(provider.hasLoaded, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, 'Could not fetch history');
      expect(provider.conversations, isEmpty);
    });

    testWidgets('performLogout clears ChatHistoryProvider alongside AuthProvider',
        (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final history = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero),
      );
      await history.loadInitial();
      expect(history.conversations, hasLength(6));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ChatHistoryProvider>.value(value: history),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => performLogout(context),
                child: const Text('Logout'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(auth.isAuthenticated, isFalse);
      expect(history.conversations, isEmpty);
      expect(history.hasLoaded, isFalse);
    });
  });

  group('ChatProvider additive loadConversation & activeConversationId', () {
    test(
      'loadConversation replaces messages, sets activeConversationId, stops active playback/recording, and startNewChat/clear reset it',
      () async {
        final now = DateTime(2027, 5, 14, 15, 0);
        final voice = FakeVoiceService();
        final chat = ChatProvider(
          MockChatService(simulatedDelay: Duration.zero, clock: () => now),
          () => now,
          voice,
        );
        addTearDown(chat.dispose);

        expect(chat.activeConversationId, isNull);

        // Start a voice recording first to verify loadConversation cleans it up.
        expect(await chat.startRecording(), isTrue);
        expect(chat.isRecording, isTrue);

        final saved = ChatConversation(
          id: 'conv_metformin_fasting',
          title: 'Metformin & fasting',
          preview: 'Generally yes…',
          category: ChatConversationCategory.general,
          updatedAt: now,
          messages: <ChatMessage>[
            ChatMessage(
              id: 'm1',
              role: ChatRole.user,
              text: 'Can I take metformin while fasting?',
              timestamp: now.subtract(const Duration(minutes: 1)),
            ),
            ChatMessage(
              id: 'm2',
              role: ChatRole.assistant,
              text: 'Generally yes — check with your doctor.',
              timestamp: now,
            ),
          ],
        );

        chat.loadConversation(saved);
        await Future<void>.delayed(Duration.zero);

        expect(chat.isRecording, isFalse);
        expect(voice.isRecording, isFalse);
        expect(chat.activeConversationId, 'conv_metformin_fasting');
        expect(chat.hasLoaded, isTrue);
        expect(chat.messages, hasLength(2));
        expect(chat.messages.first.text, 'Can I take metformin while fasting?');

        // Start playback on a voice message, then load another conversation -> playback stops.
        final voiceConv = saved.copyWith(
          id: 'conv_voice',
          messages: <ChatMessage>[
            ChatMessage(
              id: 'v1',
              role: ChatRole.assistant,
              text: 'Transcript',
              timestamp: now,
              kind: ChatMessageKind.voice,
              audioPath: MockChatService.assistantVoiceSampleAsset,
              isAssetAudio: true,
              durationSeconds: 3,
              transcript: 'Transcript',
            ),
          ],
        );
        chat.loadConversation(voiceConv);
        await chat.togglePlayback(voiceConv.messages.first);
        expect(chat.playingMessageId, 'v1');

        chat.loadConversation(saved);
        expect(chat.playingMessageId, isNull);
        expect(chat.isAudioPlaying, isFalse);
        expect(chat.activeConversationId, 'conv_metformin_fasting');

        // startNewChat resets activeConversationId to null.
        chat.startNewChat(userName: 'Sara');
        expect(chat.activeConversationId, isNull);
        expect(chat.messages, hasLength(1));

        // clear resets activeConversationId to null.
        chat.loadConversation(saved);
        expect(chat.activeConversationId, 'conv_metformin_fasting');
        chat.clear();
        expect(chat.activeConversationId, isNull);
        expect(chat.messages, isEmpty);
      },
    );
  });
}
