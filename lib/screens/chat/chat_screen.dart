import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/chat/chat_input_bar.dart';
import '../../widgets/chat/chat_message_bubble.dart';
import '../../widgets/chat/chat_suggested_prompts.dart';
import '../../widgets/chat/chat_typing_indicator.dart';

/// AI Chat root tab screen matching Figma `02 · AI Chat` (node `21:54`).
///
/// Offline mock conversational assistant backed by [ChatProvider]. Renders
/// without a back button (consistent with Home/Track/Profile root tabs) and
/// provides bottom clearance above `MainShell`'s bottom bar & center FAB.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  int _lastMessageCount = 0;
  bool _lastIsSending = false;

  @override
  void initState() {
    super.initState();
    _inputController.addListener(_onInputChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chat = _readChat();
      if (chat == null) return;
      chat.loadInitial(userName: _readUserName());
      _scrollToBottom(animate: false);
    });
  }

  @override
  void dispose() {
    _inputController.removeListener(_onInputChanged);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  ChatProvider? _readChat() {
    try {
      return context.read<ChatProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  ChatProvider? _watchChat(BuildContext context) {
    try {
      return context.watch<ChatProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  String? _readUserName() {
    try {
      return context.read<AuthProvider>().currentUser?.name;
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  Future<void> _sendText(String text) async {
    final chat = _readChat();
    if (chat == null) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty || chat.isSending) return;

    _inputController.clear();
    FocusScope.of(context).unfocus();
    await chat.sendMessage(trimmed);
  }

  void _onNewChat() {
    final chat = _readChat();
    if (chat == null) return;
    _inputController.clear();
    chat.startNewChat(userName: _readUserName());
    _scrollToBottom(animate: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final chat = _watchChat(context);
    final messages = chat?.messages ?? const [];
    final isSending = chat?.isSending ?? false;
    final isRecording = chat?.isRecording ?? false;
    final recordingSeconds = chat?.recordingSeconds ?? 0;
    final errorMessage = chat?.errorMessage;

    if (messages.length != _lastMessageCount || isSending != _lastIsSending) {
      _lastMessageCount = messages.length;
      _lastIsSending = isSending;
      _scrollToBottom();
    }

    final showSuggestions =
        messages.length == 1 && messages.first.isAssistant && !isSending;

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;
    final bottomClearance =
        keyboardOpen ? 0.0 : (AppSpacing.xl + AppSpacing.md + bottomSafe);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _ChatHeader(onNewChat: _onNewChat),
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                children: [
                  Center(
                    child: Text(
                      'Today',
                      style: AppTextStyles.captionStrong.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final message in messages) ...[
                    ChatMessageBubble(message: message),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (showSuggestions) ...[
                    ChatSuggestedPrompts(onPromptTap: _sendText),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (isSending) ...[
                    const ChatTypingIndicator(),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (errorMessage != null) ...[
                    Container(
                      key: const Key('chat_error_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: colors.dangerSubtle,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: colors.dangerText,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              errorMessage,
                              style: AppTextStyles.captionStrong.copyWith(
                                color: colors.dangerText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            ),
            ChatInputBar(
              controller: _inputController,
              canSend: _inputController.text.trim().isNotEmpty,
              isSending: isSending,
              onSend: () => _sendText(_inputController.text),
              bottomClearance: bottomClearance,
              isRecording: isRecording,
              recordingSeconds: recordingSeconds,
              onStartRecording: () {
                FocusScope.of(context).unfocus();
                _readChat()?.startRecording();
              },
              onStopAndSendRecording: () =>
                  _readChat()?.stopAndSendRecording(),
              onCancelRecording: () => _readChat()?.cancelRecording(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.onNewChat});

  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.bgPrimarySubtle,
              borderRadius: BorderRadius.circular(AppRadius.sm - 1),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 20,
              color: colors.textBrand,
            ),
          ),
          const SizedBox(width: AppSpacing.sm - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'AI Assistant',
                  style: AppTextStyles.titleCard.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.successFill,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Online',
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.sm + 1),
            child: InkWell(
              key: const Key('chat_new_button'),
              onTap: onNewChat,
              borderRadius: BorderRadius.circular(AppRadius.sm + 1),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm + 1),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
