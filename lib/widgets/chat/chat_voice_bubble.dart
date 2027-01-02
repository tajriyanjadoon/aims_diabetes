import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/chat_message_model.dart';
import '../../providers/chat_provider.dart';
import 'voice_waveform.dart';

/// Renders a voice chat message bubble matching Figma `02c · Chat — Vision & Voice`
/// (user bubble `125:504`, assistant bubble `125:528`).
///
/// - User voice bubble: right-aligned `bgPrimary` container with 34×34 white
///   play/pause button, 18-bar [VoiceWaveform], and duration label.
/// - Assistant voice bubble: left-aligned with 34×34 sparkles avatar,
///   `bgSurface` card with shadow, 34×34 `bgPrimary` play/pause button,
///   [VoiceWaveform], duration label, and an expandable `"View transcript"` link.
class ChatVoiceBubble extends StatefulWidget {
  const ChatVoiceBubble({
    super.key,
    required this.message,
    required this.timeLabel,
  });

  final ChatMessage message;
  final String timeLabel;

  /// Formats a duration in seconds as `m:ss` (e.g. `0:12`, `1:05`).
  static String formatDurationSeconds(int seconds) {
    final clamped = seconds < 0 ? 0 : seconds;
    final mins = clamped ~/ 60;
    final secs = (clamped % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  State<ChatVoiceBubble> createState() => _ChatVoiceBubbleState();
}

class _ChatVoiceBubbleState extends State<ChatVoiceBubble> {
  bool _showTranscript = false;

  ChatProvider? _watchChat(BuildContext context) {
    try {
      return context.watch<ChatProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  ChatProvider? _readChat(BuildContext context) {
    try {
      return context.read<ChatProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = _watchChat(context);
    final message = widget.message;

    final isActive = chat?.playingMessageId == message.id;
    final isPlaying = isActive && (chat?.isAudioPlaying ?? false);

    final totalSeconds = message.durationSeconds ?? 0;
    double progress = 0.0;
    int displaySeconds = totalSeconds;

    if (isActive && chat != null) {
      final durationMs = chat.playbackDuration.inMilliseconds > 0
          ? chat.playbackDuration.inMilliseconds
          : totalSeconds * 1000;
      if (durationMs > 0) {
        progress =
            (chat.playbackPosition.inMilliseconds / durationMs).clamp(0.0, 1.0);
      }
      if (chat.playbackPosition > Duration.zero) {
        displaySeconds = chat.playbackPosition.inSeconds;
      }
    }

    final durationLabel = ChatVoiceBubble.formatDurationSeconds(displaySeconds);
    void onTogglePlay() => _readChat(context)?.togglePlayback(message);

    if (message.isUser) {
      return _buildUserVoiceBubble(
        context,
        isPlaying: isPlaying,
        progress: progress,
        durationLabel: durationLabel,
        onTogglePlay: onTogglePlay,
      );
    }

    return _buildAssistantVoiceBubble(
      context,
      isPlaying: isPlaying,
      progress: progress,
      durationLabel: durationLabel,
      onTogglePlay: onTogglePlay,
    );
  }

  Widget _buildUserVoiceBubble(
    BuildContext context, {
    required bool isPlaying,
    required double progress,
    required String durationLabel,
    required VoidCallback onTogglePlay,
  }) {
    final colors = context.appColors;

    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: Key('voice_bubble_${widget.message.id}'),
            padding: const EdgeInsets.fromLTRB(12, 11, 16, 11),
            decoration: BoxDecoration(
              color: colors.bgPrimary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PlayPauseCircleButton(
                  key: Key('voice_play_button_${widget.message.id}'),
                  isPlaying: isPlaying,
                  backgroundColor: colors.textOnPrimary,
                  iconColor: colors.textPrimary,
                  onTap: onTogglePlay,
                ),
                const SizedBox(width: 11),
                VoiceWaveform(
                  playedColor: colors.textOnPrimary,
                  unplayedColor: colors.textOnPrimary.withValues(alpha: 0.85),
                  progress: progress,
                ),
                const SizedBox(width: 11),
                Text(
                  durationLabel,
                  style: AppTextStyles.captionStrong.copyWith(
                    color: colors.textOnPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            widget.timeLabel,
            style: AppTextStyles.captionDefault.copyWith(
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssistantVoiceBubble(
    BuildContext context, {
    required bool isPlaying,
    required double progress,
    required String durationLabel,
    required VoidCallback onTogglePlay,
  }) {
    final colors = context.appColors;
    final transcript = widget.message.transcript?.trim();
    final hasTranscript = transcript != null && transcript.isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: colors.bgPrimarySubtle,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 19,
            color: colors.textBrand,
          ),
        ),
        const SizedBox(width: AppSpacing.sm - 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                key: Key('voice_bubble_${widget.message.id}'),
                padding: const EdgeInsets.fromLTRB(12, 11, 16, 11),
                decoration: BoxDecoration(
                  color: colors.bgSurface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PlayPauseCircleButton(
                      key: Key('voice_play_button_${widget.message.id}'),
                      isPlaying: isPlaying,
                      backgroundColor: colors.bgPrimary,
                      iconColor: colors.textOnPrimary,
                      onTap: onTogglePlay,
                    ),
                    const SizedBox(width: 11),
                    VoiceWaveform(
                      playedColor: colors.bgPrimary,
                      unplayedColor: colors.borderBrand,
                      progress: progress,
                    ),
                    const SizedBox(width: 11),
                    Text(
                      durationLabel,
                      style: AppTextStyles.captionStrong.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasTranscript) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: GestureDetector(
                    key: Key('voice_transcript_toggle_${widget.message.id}'),
                    onTap: () =>
                        setState(() => _showTranscript = !_showTranscript),
                    child: Text(
                      _showTranscript ? 'Hide transcript' : 'View transcript',
                      style: AppTextStyles.captionStrong.copyWith(
                        color: colors.textBrand,
                      ),
                    ),
                  ),
                ),
                if (_showTranscript) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    key: Key('voice_transcript_card_${widget.message.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md - 1,
                      vertical: AppSpacing.sm - 1,
                    ),
                    decoration: BoxDecoration(
                      color: colors.bgSurface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(
                      transcript,
                      style: AppTextStyles.bodyDefault.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.xxs),
              Text(
                widget.timeLabel,
                style: AppTextStyles.captionDefault.copyWith(
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayPauseCircleButton extends StatelessWidget {
  const _PlayPauseCircleButton({
    super.key,
    required this.isPlaying,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  final bool isPlaying;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 20,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
