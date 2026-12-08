import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../screens/vision_ai/vision_screen.dart';
import 'chat_voice_bubble.dart';

/// Docked chat composer bar matching Figma `02 · AI Chat` (`Input Bar`,
/// node `21:147`) and `02c · Chat — Vision & Voice` (`125:558`).
///
/// Contains a pill `bgSurfaceAlt` input field, a decorative camera icon, an
/// interactive mic icon that switches the bar into an inline voice-recording
/// bar (pulsing dot, live timer, cancel & send), and a 46×46 circular
/// `bgPrimary` send button.
class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.canSend,
    required this.isSending,
    required this.onSend,
    this.bottomClearance = 0,
    this.isRecording = false,
    this.recordingSeconds = 0,
    this.onStartRecording,
    this.onStopAndSendRecording,
    this.onCancelRecording,
  });

  final TextEditingController controller;
  final bool canSend;
  final bool isSending;
  final VoidCallback onSend;
  final double bottomClearance;
  final bool isRecording;
  final int recordingSeconds;
  final VoidCallback? onStartRecording;
  final VoidCallback? onStopAndSendRecording;
  final VoidCallback? onCancelRecording;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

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
      child: isRecording
          ? _buildRecordingBar(context)
          : _buildComposerBar(context),
    );
  }

  Widget _buildRecordingBar(BuildContext context) {
    final colors = context.appColors;
    final timerLabel = ChatVoiceBubble.formatDurationSeconds(recordingSeconds);

    return Row(
      key: const Key('chat_recording_bar'),
      children: [
        Material(
          color: colors.dangerSubtle,
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('chat_record_cancel_button'),
            customBorder: const CircleBorder(),
            onTap: onCancelRecording,
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(
                Icons.close_rounded,
                size: 20,
                color: colors.dangerText,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm - 2),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 1,
            ),
            decoration: BoxDecoration(
              color: colors.bgSurfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: colors.borderSubtle, width: 1.5),
            ),
            child: Row(
              children: [
                const _PulsingRecordDot(),
                const SizedBox(width: AppSpacing.xs + 2),
                Expanded(
                  child: Text(
                    'Recording…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                Text(
                  timerLabel,
                  key: const Key('chat_record_timer'),
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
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
            color: colors.bgPrimary,
            boxShadow: [
              BoxShadow(
                color: colors.bgPrimary.withValues(alpha: 0.35),
                blurRadius: 22,
                spreadRadius: -6,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              key: const Key('chat_record_send_button'),
              customBorder: const CircleBorder(),
              onTap: onStopAndSendRecording,
              child: Icon(
                Icons.send_rounded,
                size: 20,
                color: colors.textOnPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComposerBar(BuildContext context) {
    final colors = context.appColors;
    final enabled = canSend && !isSending;

    return Row(
      children: [
        Expanded(
          child: Container(
            key: const Key('chat_input_pill'),
            decoration: BoxDecoration(
              color: colors.bgSurfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: colors.borderSubtle, width: 1.5),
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
                      filled: false,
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
                Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: isSending
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => const VisionScreen(),
                              ),
                            );
                          },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.camera_alt_outlined,
                        key: const Key('chat_camera_icon'),
                        size: 20,
                        color: isSending
                            ? colors.textTertiary.withValues(alpha: 0.4)
                            : colors.textTertiary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: isSending ? null : onStartRecording,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.mic_none_rounded,
                        key: const Key('chat_mic_icon'),
                        size: 20,
                        color: isSending
                            ? colors.textTertiary.withValues(alpha: 0.4)
                            : colors.textTertiary,
                      ),
                    ),
                  ),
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
    );
  }
}

class _PulsingRecordDot extends StatefulWidget {
  const _PulsingRecordDot();

  @override
  State<_PulsingRecordDot> createState() => _PulsingRecordDotState();
}

class _PulsingRecordDotState extends State<_PulsingRecordDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Opacity(
          opacity: 0.35 + 0.65 * _controller.value,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: colors.dangerFill,
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}
