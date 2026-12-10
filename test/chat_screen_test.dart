import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/routes/auth_gate.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/chat_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/screens/authentication/login_screen.dart';
import 'package:aims_diabetes/screens/chat/chat_screen.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/vision_ai/vision_screen.dart';
import 'package:aims_diabetes/services/chat_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';

class _CompleterChatService implements ChatService {
  _CompleterChatService(this.completer);

  final Completer<ChatMessage> completer;

  @override
  List<ChatMessage> initialMessages({String? userName}) => <ChatMessage>[
        ChatMessage(
          id: 'welcome_1',
          role: ChatRole.assistant,
          text: 'Hi Sara — I\'m your AIMS assistant.',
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

Widget _wrapChat({
  required ChatProvider chat,
  AuthProvider? auth,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ChatProvider>.value(value: chat),
      if (auth != null) ChangeNotifierProvider<AuthProvider>.value(value: auth),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const ChatScreen(),
    ),
  );
}

void main() {
  group('ChatScreen widget tests', () {
    testWidgets('welcome state renders header, greeting, suggested chips, and decorative icons', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat, auth: auth));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('AI Assistant'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.textContaining('Hi Sara'), findsOneWidget);
      expect(find.byKey(const Key('chat_suggested_prompts')), findsOneWidget);
      expect(find.byKey(const Key('chat_suggested_prompt_0')), findsOneWidget);
      expect(find.byKey(const Key('chat_camera_icon')), findsOneWidget);
      expect(find.byKey(const Key('chat_mic_icon')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('composer text field is multiline and grows from 1 to 5 lines then scrolls', (tester) async {
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat));
      await tester.pump();

      final fieldFinder = find.byKey(const Key('chat_input_field'));
      final textField = tester.widget<TextField>(fieldFinder);
      expect(textField.minLines, 1);
      expect(textField.maxLines, 5);
      expect(textField.keyboardType, TextInputType.multiline);
      expect(textField.textCapitalization, TextCapitalization.sentences);

      final oneLineHeight = tester.getSize(fieldFinder).height;

      await tester.enterText(fieldFinder, 'a\nb\nc');
      await tester.pump();
      final threeLineHeight = tester.getSize(fieldFinder).height;
      expect(threeLineHeight, greaterThan(oneLineHeight));

      await tester.enterText(fieldFinder, 'a\nb\nc\nd\ne');
      await tester.pump();
      final fiveLineHeight = tester.getSize(fieldFinder).height;
      expect(fiveLineHeight, greaterThan(threeLineHeight));

      // Beyond 5 lines the field stops growing and scrolls internally.
      await tester.enterText(fieldFinder, 'a\nb\nc\nd\ne\nf\ng\nh');
      await tester.pump();
      expect(tester.getSize(fieldFinder).height, fiveLineHeight);
    });

    testWidgets('tapping camera icon in ChatInputBar pushes VisionScreen', (tester) async {
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat));
      await tester.pump();

      await tester.tap(find.byKey(const Key('chat_camera_icon')));
      await tester.pumpAndSettle();

      expect(find.byType(VisionScreen), findsOneWidget);
    });

    testWidgets('tapping metformin suggested chip renders VERIFIED SOURCES and ChEMBL cards', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat, auth: auth));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(const Key('chat_suggested_prompt_0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Suggested chips hide once the user has sent a message.
      expect(find.byKey(const Key('chat_suggested_prompts')), findsNothing);
      expect(find.byKey(const Key('chat_verified_badge')), findsOneWidget);
      expect(find.byKey(const Key('chat_verified_sources_card')), findsOneWidget);
      expect(find.text('VERIFIED SOURCES'), findsOneWidget);
      expect(find.byKey(const Key('chat_external_refs_card')), findsOneWidget);
      expect(find.text('FROM ChEMBL & CLINICALTRIALS.GOV'), findsOneWidget);
      expect(find.text('Metformin'), findsOneWidget);
      expect(find.text('Biguanide'), findsOneWidget);
    });

    testWidgets('typing a message and tapping send appends user and assistant bubbles', (tester) async {
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat));
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'How much water should I drink?',
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('How much water should I drink?'), findsOneWidget);
      expect(chat.messages, hasLength(3));
      expect(find.byKey(const Key('chat_verified_sources_card')), findsOneWidget);
      expect(find.byKey(const Key('chat_external_refs_card')), findsNothing);
    });

    testWidgets('typing indicator shows while isSending and disappears when reply arrives', (tester) async {
      final completer = Completer<ChatMessage>();
      final chat = ChatProvider(_CompleterChatService(completer));

      await tester.pumpWidget(_wrapChat(chat: chat));
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'Check glucose',
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(chat.isSending, isTrue);
      expect(find.byKey(const Key('chat_typing_indicator')), findsOneWidget);

      completer.complete(
        ChatMessage(
          id: 'reply_1',
          role: ChatRole.assistant,
          text: 'Here is your glucose tip.',
          timestamp: DateTime.now(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(chat.isSending, isFalse);
      expect(find.byKey(const Key('chat_typing_indicator')), findsNothing);
      expect(find.text('Here is your glucose tip.'), findsOneWidget);
    });

    testWidgets('header + button opens NewChatSheet and "New chat" resets thread', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat, auth: auth));
      await tester.pump();

      await tester.tap(find.byKey(const Key('chat_suggested_prompt_0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(chat.messages, hasLength(3));

      await tester.tap(find.byKey(const Key('chat_new_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new_chat_sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('new_chat_option_text')));
      await tester.pumpAndSettle();

      expect(chat.messages, hasLength(1));
      expect(find.byKey(const Key('chat_suggested_prompts')), findsOneWidget);
    });

    testWidgets('send button is disabled when input is empty', (tester) async {
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(_wrapChat(chat: chat));
      await tester.pump();

      final sendInkWell = tester.widget<InkWell>(
        find.byKey(const Key('chat_send_button')),
      );
      expect(sendInkWell.onTap, isNull);
    });

    testWidgets('error path surfaces banner without dropping the user message', (tester) async {
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero, simulateError: true),
      );

      await tester.pumpWidget(_wrapChat(chat: chat));
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'Test error handling',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Test error handling'), findsOneWidget);
      expect(find.byKey(const Key('chat_error_banner')), findsOneWidget);
      expect(chat.messages, hasLength(2));
    });

    testWidgets('guards against missing providers without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const ChatScreen(),
        ),
      );
      await tester.pump();

      expect(find.text('AI Assistant'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('MainShell Chat tab renders ChatScreen and logout clears ChatProvider', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final chat = ChatProvider(
        MockChatService(simulatedDelay: Duration.zero),
      );
      final dashboard = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ChatProvider>.value(value: chat),
            ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AuthGate(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MainShell), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_chat')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.text('AI Assistant'), findsOneWidget);
      expect(find.text('Chat — coming soon'), findsNothing);
      expect(chat.messages, hasLength(1));

      // Send a prompt inside the Chat tab.
      await tester.tap(find.byKey(const Key('chat_suggested_prompt_0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(chat.messages, hasLength(3));

      // Switch to Profile tab and log out -> clears ChatProvider and returns to LoginScreen.
      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('profile_logout_button')));
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();

      expect(auth.isAuthenticated, isFalse);
      expect(chat.messages, isEmpty);
      expect(chat.hasLoaded, isFalse);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets(
      'ChatInputBar controls sit strictly above MainShell BottomAppBar and center-docked FAB',
      (tester) async {
        final auth = AuthProvider(MockAuthService());
        await auth.login(email: dummyUser.email, password: dummyUserPassword);
        final chat = ChatProvider(
          MockChatService(simulatedDelay: Duration.zero),
        );
        final dashboard = DashboardProvider(
          MockDashboardService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ChatProvider>.value(value: chat),
              ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const MainShell(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('nav_tab_chat')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final bottomBarTop = tester.getTopLeft(find.byType(BottomAppBar)).dy;
        final fabTop =
            tester.getTopLeft(find.byKey(const Key('main_shell_fab'))).dy;
        final sendButtonBottom =
            tester.getBottomRight(find.byKey(const Key('chat_send_button'))).dy;
        final micBottom =
            tester.getBottomRight(find.byKey(const Key('chat_mic_icon'))).dy;
        final cameraBottom =
            tester.getBottomRight(find.byKey(const Key('chat_camera_icon'))).dy;

        expect(sendButtonBottom, lessThan(bottomBarTop));
        expect(sendButtonBottom, lessThan(fabTop));
        expect(micBottom, lessThan(fabTop));
        expect(cameraBottom, lessThan(fabTop));
      },
    );

    testWidgets(
      'MainShell hides BottomAppBar and FAB when keyboard viewInsets are open',
      (tester) async {
        final auth = AuthProvider(MockAuthService());
        await auth.login(email: dummyUser.email, password: dummyUserPassword);
        final chat = ChatProvider(
          MockChatService(simulatedDelay: Duration.zero),
        );
        final dashboard = DashboardProvider(
          MockDashboardService(simulatedDelay: Duration.zero),
        );

        Widget buildShellWithInsets(double bottomInset) {
          return MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ChatProvider>.value(value: chat),
              ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(800, 600),
                  viewInsets: EdgeInsets.only(bottom: bottomInset),
                ),
                child: const MainShell(),
              ),
            ),
          );
        }

        // Keyboard closed -> BottomAppBar and FAB are visible.
        await tester.pumpWidget(buildShellWithInsets(0));
        await tester.pumpAndSettle();
        expect(find.byType(BottomAppBar), findsOneWidget);
        expect(find.byKey(const Key('main_shell_fab')), findsOneWidget);

        // Keyboard open -> BottomAppBar and FAB are hidden.
        await tester.pumpWidget(buildShellWithInsets(300));
        await tester.pumpAndSettle();
        expect(find.byType(BottomAppBar), findsNothing);
        expect(find.byKey(const Key('main_shell_fab')), findsNothing);
      },
    );
  });
}
