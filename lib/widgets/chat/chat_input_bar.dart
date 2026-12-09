import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../screens/vision_ai/vision_screen.dart';
import 'chat_voice_bubble.dart';

/// Docked ChatGPT-style chat composer.
///
/// Vertical layout inside one bordered rounded container: a multiline text
/// field (1–5 lines, then scrolls internally) on top and an action row below
/// with the camera (opens `VisionScreen`), mic (starts voice recording), and
/// the purple circular send button. While [isRecording], the composer swaps to
/// an inline recording bar (pulsing dot, live timer, cancel & stop-and-send).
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

  /// Maximum visible lines before the text field scrolls internally.
  static const int maxInputLines = 5;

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
      child: AnimatedSize(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        alignment: Alignment.bottomCenter,
        child: isRecording
            ? _buildRecordingBar(context)
            : _buildComposer(context),
      ),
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

  Widget _buildActionIcon({
    required BuildContext context,
    required Key iconKey,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    final colors = context.appColors;
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: Icon(
            icon,
            key: iconKey,
            size: 22,
            color: onTap == null
                ? colors.textTertiary.withValues(alpha: 0.4)
                : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final colors = context.appColors;
    final enabled = canSend && !isSending;

    return Container(
      key: const Key('chat_input_pill'),
      decoration: BoxDecoration(
        color: colors.bgSurfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.borderSubtle, width: 1.5),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.xs + 2,
        AppSpacing.xs + 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('chat_input_field'),
            controller: controller,
            enabled: !isSending,
            minLines: 1,
            maxLines: maxInputLines,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.newline,
            style: AppTextStyles.bodyDefault.copyWith(
              color: colors.textPrimary,
            ),
            decoration: InputDecoration(
              filled: false,
              hintText: 'Message AIMSD…',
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
          Row(
            children: [
              _buildActionIcon(
                context: context,
                iconKey: const Key('chat_camera_icon'),
                icon: Icons.camera_alt_outlined,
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
              ),
              const SizedBox(width: AppSpacing.xxs),
              _buildActionIcon(
                context: context,
                iconKey: const Key('chat_mic_icon'),
                icon: Icons.mic_none_rounded,
                onTap: isSending ? null : onStartRecording,
              ),
              const Spacer(),
              Container(
                width: 40,
                height: 40,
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
        ],
      ),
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
