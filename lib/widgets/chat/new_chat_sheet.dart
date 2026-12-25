import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../screens/chat/chat_history_screen.dart';
import '../../screens/vision_ai/vision_screen.dart';

/// Opens the Figma `02b · New Chat` (`124:531`) modal bottom sheet.
///
/// Exposes 4 actions:
/// 1. **New chat** → starts a fresh text thread via [ChatProvider.startNewChat].
/// 2. **Scan & ask** → pushes [VisionScreen].
/// 3. **Voice chat** → starts a fresh thread and begins voice recording.
/// 4. **Chat history** → pushes [ChatHistoryScreen] (or closes when already on it).
Future<void> showNewChatSheet(
  BuildContext context, {
  bool fromHistoryScreen = false,
  String? userName,
  VoidCallback? onStartedNewChat,
}) {
  final colors = context.appColors;

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: colors.bgSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return NewChatSheet(
        parentContext: context,
        fromHistoryScreen: fromHistoryScreen,
        userName: userName,
        onStartedNewChat: onStartedNewChat,
      );
    },
  );
}

/// Modal bottom sheet body matching Figma `02b · New Chat` (node `124:531`).
class NewChatSheet extends StatelessWidget {
  const NewChatSheet({
    super.key,
    required this.parentContext,
    this.fromHistoryScreen = false,
    this.userName,
    this.onStartedNewChat,
  });

  final BuildContext parentContext;
  final bool fromHistoryScreen;
  final String? userName;
  final VoidCallback? onStartedNewChat;

  ChatProvider? _readChat(BuildContext context) {
    try {
      return context.read<ChatProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  String? _resolveUserName(BuildContext context) {
    if (userName != null) return userName;
    try {
      return context.read<AuthProvider>().currentUser?.name;
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  void _onNewTextChat(BuildContext sheetContext) {
    final chat = _readChat(parentContext);
    final name = _resolveUserName(parentContext);
    Navigator.of(sheetContext).pop();
    chat?.startNewChat(userName: name);
    onStartedNewChat?.call();
    if (fromHistoryScreen && parentContext.mounted) {
      Navigator.of(parentContext).maybePop();
    }
  }

  void _onScanAndAsk(BuildContext sheetContext) {
    Navigator.of(sheetContext).pop();
    if (!parentContext.mounted) return;
    Navigator.of(parentContext).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const VisionScreen(),
      ),
    );
  }

  void _onVoiceChat(BuildContext sheetContext) {
    final chat = _readChat(parentContext);
    final name = _resolveUserName(parentContext);
    Navigator.of(sheetContext).pop();
    chat?.startNewChat(userName: name);
    onStartedNewChat?.call();
    if (fromHistoryScreen && parentContext.mounted) {
      Navigator.of(parentContext).maybePop();
    }
    chat?.startRecording();
  }

  void _onChatHistory(BuildContext sheetContext) {
    Navigator.of(sheetContext).pop();
    if (fromHistoryScreen || !parentContext.mounted) return;
    Navigator.of(parentContext).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ChatHistoryScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const Key('new_chat_sheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: colors.borderDefault,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Start a new chat',
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              "Choose how you'd like to ask",
              style: AppTextStyles.captionDefault.copyWith(
                color: colors.textTertiary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _SheetOptionCard(
              key: const Key('new_chat_option_text'),
              iconBg: colors.bgPrimarySubtle,
              iconColor: colors.textBrand,
              icon: Icons.chat_bubble_outline_rounded,
              title: 'New chat',
              subtitle: 'Ask about diabetes by text',
              onTap: () => _onNewTextChat(context),
            ),
            const SizedBox(height: AppSpacing.xs),
            _SheetOptionCard(
              key: const Key('new_chat_option_scan'),
              iconBg: colors.warningSubtle,
              iconColor: colors.warningText,
              icon: Icons.camera_alt_outlined,
              title: 'Scan & ask',
              subtitle: 'Analyze a meal, label or glucose reading',
              onTap: () => _onScanAndAsk(context),
            ),
            const SizedBox(height: AppSpacing.xs),
            _SheetOptionCard(
              key: const Key('new_chat_option_voice'),
              iconBg: colors.infoSubtle,
              iconColor: colors.infoText,
              icon: Icons.mic_none_rounded,
              title: 'Voice chat',
              subtitle: 'Talk to the assistant hands-free',
              onTap: () => _onVoiceChat(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            const SizedBox(height: AppSpacing.xs),
            InkWell(
              key: const Key('new_chat_option_history'),
              onTap: () => _onChatHistory(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md - 2,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colors.bgSurfaceAlt,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.history_rounded,
                        size: 20,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md - 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Chat history',
                            style: AppTextStyles.labelStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'View past conversations',
                            style: AppTextStyles.captionDefault.copyWith(
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOptionCard extends StatelessWidget {
  const _SheetOptionCard({
    super.key,
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: colors.bgSurface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: colors.borderSubtle, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 22, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.titleCard.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
