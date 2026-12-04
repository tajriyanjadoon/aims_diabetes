import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Docked chat composer bar matching Figma `02 · AI Chat` (`Input Bar`,
/// node `21:147`).
///
/// Contains a pill `bgSurfaceAlt` input field, decorative-only camera & mic
/// icons, and a 46×46 circular `bgPrimary` send button disabled when the input
/// is empty or [isSending] is true.
class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.canSend,
    required this.isSending,
    required this.onSend,
    this.bottomClearance = 0,
  });

  final TextEditingController controller;
  final bool canSend;
  final bool isSending;
  final VoidCallback onSend;
  final double bottomClearance;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final enabled = canSend && !isSending;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm + bottomClearance,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: colors.bgSurfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              padding: const EdgeInsets.only(
                left: AppSpacing.md,
                right: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat_input_field'),
                      controller: controller,
                      enabled: !isSending,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) {
                        if (enabled) onSend();
                      },
                      style: AppTextStyles.bodyDefault.copyWith(
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Ask about diabetes…',
                        hintStyle: AppTextStyles.bodyDefault.copyWith(
                          color: colors.textTertiary,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  // Decorative-only icons matching Figma Input Bar (no packages / no snackbar).
                  Icon(
                    Icons.camera_alt_outlined,
                    key: const Key('chat_camera_icon'),
                    size: 20,
                    color: colors.textTertiary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.mic_none_rounded,
                    key: const Key('chat_mic_icon'),
                    size: 20,
                    color: colors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm - 2),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: enabled
                  ? colors.bgPrimary
                  : colors.bgPrimary.withValues(alpha: 0.4),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: colors.bgPrimary.withValues(alpha: 0.35),
                        blurRadius: 22,
                        spreadRadius: -6,
                        offset: const Offset(0, 10),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                key: const Key('chat_send_button'),
                customBorder: const CircleBorder(),
                onTap: enabled ? onSend : null,
                child: Icon(
                  Icons.send_rounded,
                  size: 20,
                  color: colors.textOnPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
