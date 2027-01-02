import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/chat_provider.dart';
import 'package:aims_diabetes/services/chat_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';

class _DelayedChatService implements ChatService {
  _DelayedChatService(this.completer);

  final Completer<ChatMessage> completer;
  int sendCalls = 0;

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
  Future<ChatMessage> sendMessage(String text) {
    sendCalls++;
    return completer.future;
  }

  @override
  Future<ChatMessage> sendVoiceMessage({
    required String audioPath,
    required int durationSeconds,
  }) {
    sendCalls++;
    return completer.future;
  }
}

void main() {
  group('ChatProvider', () {
    test('loadInitial seeds welcome message once and sets hasLoaded', () {
      final now = DateTime.now();
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero, clock: () => now),
        () => now,
      );

      expect(provider.hasLoaded, isFalse);
      expect(provider.messages, isEmpty);

      provider.loadInitial(userName: 'Sara Ahmed');
      expect(provider.hasLoaded, isTrue);
      expect(provider.messages, hasLength(1));
      expect(provider.messages.first.text, contains('Hi Sara'));

      // Calling again is a no-op once loaded.
      final firstId = provider.messages.first.id;
      provider.loadInitial(userName: 'Other Name');
      expect(provider.messages, hasLength(1));
      expect(provider.messages.first.id, firstId);
    });

    test('sendMessage appends user and assistant replies and toggles isSending', () async {
      final completer = Completer<ChatMessage>();
      final stub = _DelayedChatService(completer);
      final now = DateTime.now();
      final provider = ChatProvider(stub, () => now);
      provider.loadInitial();

      final sendFuture = provider.sendMessage('What about metformin?');

      // Immediately after calling sendMessage: user message added, isSending true.
      expect(provider.isSending, isTrue);
      expect(provider.messages, hasLength(2));
      expect(provider.messages.last.isUser, isTrue);
      expect(provider.messages.last.text, 'What about metformin?');
      expect(provider.messages.last.timestamp, now);

      // Concurrent duplicate send is blocked while isSending is true.
      final duplicateOk = await provider.sendMessage('Second message');
      expect(duplicateOk, isFalse);
      expect(stub.sendCalls, 1);

      completer.complete(
        ChatMessage(
          id: 'a1',
          role: ChatRole.assistant,
          text: 'Assistant reply',
          timestamp: now,
        ),
      );
      final ok = await sendFuture;

      expect(ok, isTrue);
      expect(provider.isSending, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.messages, hasLength(3));
      expect(provider.messages.last.isAssistant, isTrue);
      expect(provider.messages.last.text, 'Assistant reply');
    });

    test('empty or whitespace-only sendMessage is ignored', () async {
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );
      provider.loadInitial();

      expect(await provider.sendMessage(''), isFalse);
      expect(await provider.sendMessage('   \n  '), isFalse);
      expect(provider.messages, hasLength(1));
    });

    test('startNewChat resets thread to fresh welcome and clear() empties state', () async {
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );
      provider.loadInitial(userName: 'Sara Ahmed');
      await provider.sendMessage('Tell me about glucose');
      expect(provider.messages, hasLength(3));

      provider.startNewChat(userName: 'Sara Ahmed');
      expect(provider.messages, hasLength(1));
      expect(provider.messages.first.isAssistant, isTrue);
      expect(provider.hasLoaded, isTrue);

      provider.clear();
      expect(provider.messages, isEmpty);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isSending, isFalse);
      expect(provider.errorMessage, isNull);
    });

    test('simulateError sets errorMessage without dropping the user message', () async {
      final provider = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero, simulateError: true),
      );
      provider.loadInitial();

      final ok = await provider.sendMessage('Can I walk after lunch?');

      expect(ok, isFalse);
      expect(provider.isSending, isFalse);
      expect(provider.errorMessage, isNotNull);
      expect(provider.messages, hasLength(2));
      expect(provider.messages.last.isUser, isTrue);
      expect(provider.messages.last.text, 'Can I walk after lunch?');
    });

    testWidgets('performLogout clears ChatProvider alongside AuthProvider', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      )..loadInitial(userName: dummyUser.name);
      await chat.sendMessage('metformin');
      expect(chat.messages, hasLength(3));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ChatProvider>.value(value: chat),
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
      expect(chat.messages, isEmpty);
      expect(chat.hasLoaded, isFalse);
    });
  });
}
