import 'dart:async';

import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/chat_conversation_model.dart';
import 'package:aims_diabetes/providers/chat_history_provider.dart';
import 'package:aims_diabetes/providers/chat_provider.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/providers/vision_provider.dart';
import 'package:aims_diabetes/screens/chat/chat_history_screen.dart';
import 'package:aims_diabetes/screens/chat/chat_screen.dart';
import 'package:aims_diabetes/screens/vision_ai/vision_screen.dart';
import 'package:aims_diabetes/services/chat_history_service.dart';
import 'package:aims_diabetes/services/mock_chat_history_service.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:aims_diabetes/services/mock_vision_service.dart';
import 'package:aims_diabetes/services/voice_service.dart';
import 'package:aims_diabetes/widgets/chat/conversation_tile.dart';
import 'package:aims_diabetes/widgets/common/state_views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _PendingHistoryService implements ChatHistoryService {
  final Completer<List<ChatConversation>> completer =
      Completer<List<ChatConversation>>();

  @override
  Future<List<ChatConversation>> getConversations() => completer.future;

  @override
  Future<ChatConversation> saveConversation(ChatConversation conversation) async =>
      conversation;

  @override
  Future<void> deleteConversation(String id) async {}
}

void main() {
  group('ChatHistoryScreen widget tests', () {
    testWidgets('renders grouped conversations and filters via search bar',
        (tester) async {
      final now = DateTime.now();
      final history = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero, clock: () => now),
        () => now,
        FakeVoiceService(),
      );
      addTearDown(chat.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ChatHistoryProvider>.value(value: history),
            ChangeNotifierProvider<ChatProvider>.value(value: chat),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ChatHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chat history'), findsOneWidget);
      expect(find.text('Start a new chat'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('YESTERDAY'), findsOneWidget);
      expect(find.text('Metformin & fasting'), findsOneWidget);
      expect(find.text('Meal scan — chicken salad'), findsOneWidget);
      expect(find.byType(ConversationTile), findsWidgets);

      // Search by title
      await tester.enterText(
        find.byKey(const Key('chat_history_search_field')),
        'chicken',
      );
      await tester.pumpAndSettle();

      expect(find.text('Meal scan — chicken salad'), findsOneWidget);
      expect(find.text('Metformin & fasting'), findsNothing);
      expect(find.text('YESTERDAY'), findsNothing);

      // Search with no matches -> empty state
      await tester.enterText(
        find.byKey(const Key('chat_history_search_field')),
        'zzzz-no-match',
      );
      await tester.pumpAndSettle();

      expect(find.text('No matching conversations'), findsOneWidget);
    });

    testWidgets('renders loading, empty, and error states cleanly',
        (tester) async {
      // 1) Loading state
      final pending = _PendingHistoryService();
      final loadingHistory = ChatHistoryProvider(pending);

      await tester.pumpWidget(
        ChangeNotifierProvider<ChatHistoryProvider>.value(
          value: loadingHistory,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ChatHistoryScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(SkeletonLoader), findsOneWidget);

      pending.completer.complete(const <ChatConversation>[]);
      await tester.pumpAndSettle();

      // 2) Empty state
      expect(find.text('No past conversations yet'), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);

      // 3) Error state
      final errorHistory = ChatHistoryProvider(
        MockChatHistoryService(
          simulatedDelay: Duration.zero,
          simulateError: true,
          simulatedErrorMessage: 'History load failed',
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ChatHistoryProvider>.value(
          value: errorHistory,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ChatHistoryScreen(key: Key('error_history_screen')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('History load failed'), findsOneWidget);
      expect(find.byType(ErrorState), findsOneWidget);
    });

    testWidgets('guards against missing providers without throwing',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const ChatHistoryScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chat history'), findsOneWidget);
      expect(find.text('No past conversations yet'), findsOneWidget);
    });
  });

  group('ChatScreen + NewChatSheet + History integration', () {
    Widget wrapIntegratedApp({
      required ChatProvider chat,
      required ChatHistoryProvider history,
    }) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ChatProvider>.value(value: chat),
          ChangeNotifierProvider<ChatHistoryProvider>.value(value: history),
          ChangeNotifierProvider<VisionProvider>(
            create: (_) => VisionProvider(
              MockVisionService(simulatedDelay: Duration.zero),
            ),
          ),
          ChangeNotifierProvider<MealProvider>(
            create: (_) => MealProvider(
              MockMealService(simulatedDelay: Duration.zero),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatScreen(),
        ),
      );
    }

    testWidgets(
      'header + opens NewChatSheet, Chat history pushes ChatHistoryScreen, and tapping a conversation loads it and pops back',
      (tester) async {
        final now = DateTime.now();
        final history = ChatHistoryProvider(
          MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
        );
        final chat = ChatProvider(
          MockChatService(simulatedDelay: Duration.zero, clock: () => now),
          () => now,
          FakeVoiceService(),
        );
        addTearDown(chat.dispose);

        await tester.pumpWidget(
          wrapIntegratedApp(chat: chat, history: history),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Tap + -> opens NewChatSheet
        await tester.tap(find.byKey(const Key('chat_new_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('new_chat_sheet')), findsOneWidget);

        // Tap Chat history -> pushes ChatHistoryScreen
        await tester.tap(find.byKey(const Key('new_chat_option_history')));
        await tester.pumpAndSettle();
        expect(find.byType(ChatHistoryScreen), findsOneWidget);
        expect(find.text('Metformin & fasting'), findsOneWidget);

        // Tap "Metformin & fasting" -> calls loadConversation and pops back to ChatScreen
        await tester.tap(find.text('Metformin & fasting'));
        await tester.pumpAndSettle();

        expect(find.byType(ChatHistoryScreen), findsNothing);
        expect(find.byType(ChatScreen), findsOneWidget);
        expect(chat.activeConversationId, 'conv_metformin_fasting');
        expect(chat.messages, hasLength(2));
        expect(
          chat.messages.first.text,
          'Can I take metformin while intermittent fasting?',
        );
        expect(find.text('VERIFIED SOURCES'), findsOneWidget);
      },
    );

    testWidgets('NewChatSheet Scan & ask pushes VisionScreen and Voice chat starts recording',
        (tester) async {
      final now = DateTime.now();
      final voice = FakeVoiceService();
      final history = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero, clock: () => now),
        () => now,
        voice,
      );
      addTearDown(chat.dispose);

      await tester.pumpWidget(
        wrapIntegratedApp(chat: chat, history: history),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // 1) Scan & ask -> VisionScreen
      await tester.tap(find.byKey(const Key('chat_new_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new_chat_option_scan')));
      await tester.pumpAndSettle();
      expect(find.byType(VisionScreen), findsOneWidget);

      // Pop back to ChatScreen
      Navigator.of(tester.element(find.byType(VisionScreen))).pop();
      await tester.pumpAndSettle();

      // 2) Voice chat -> starts fresh thread + starts recording bar
      await tester.tap(find.byKey(const Key('chat_new_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new_chat_option_voice')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 250));

      expect(chat.isRecording, isTrue);
      expect(find.byKey(const Key('chat_recording_bar')), findsOneWidget);

      // Clean up periodic recording timer before test teardown.
      await chat.cancelRecording();
      await tester.pump();
    });

    testWidgets('sending a message in ChatScreen upserts into ChatHistoryProvider',
        (tester) async {
      final now = DateTime.now();
      final history = ChatHistoryProvider(
        MockChatHistoryService(simulatedDelay: Duration.zero, clock: () => now),
      );
      await history.loadInitial();
      final initialCount = history.conversations.length;

      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero, clock: () => now),
        () => now,
        FakeVoiceService(),
      );
      addTearDown(chat.dispose);

      await tester.pumpWidget(
        wrapIntegratedApp(chat: chat, history: history),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'How does walking help blood sugar?',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 250));

      expect(history.conversations, hasLength(initialCount + 1));
      expect(
        history.conversations.first.title,
        'How does walking help blood sugar?',
      );
      expect(history.conversations.first.messages.length, greaterThanOrEqualTo(3));
    });
  });
}
