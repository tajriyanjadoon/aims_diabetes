import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/chat_message_model.dart';
import '../common/status_pill.dart';
import 'chat_voice_bubble.dart';

/// Renders a single chat message bubble matching Figma `02 · AI Chat`
/// (node `21:82`).
///
/// - User messages align right in `bgPrimary` with `textOnPrimary`.
/// - Assistant messages align left with the 34×34 sparkles avatar, white
///   surface bubble, and optional `VERIFIED SOURCES` + `ChEMBL` cards.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
  });

  final ChatMessage message;

  static String _formatTime(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final timeLabel = _formatTime(message.timestamp);
    if (message.isVoice) {
      return ChatVoiceBubble(
        message: message,
        timeLabel: timeLabel,
      );
    }
    if (message.isUser) {
      return _UserBubble(
        text: message.text,
        timeLabel: timeLabel,
      );
    }
    return _AssistantBubble(
      message: message,
      timeLabel: timeLabel,
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({
    required this.text,
    required this.timeLabel,
  });

  final String text;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.75;

    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm - 1,
              ),
              decoration: BoxDecoration(
                color: colors.bgPrimary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(6),
                ),
              ),
              child: Text(
                text,
                style: AppTextStyles.bodyDefault.copyWith(
                  color: colors.textOnPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            timeLabel,
            style: AppTextStyles.captionDefault.copyWith(
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({
    required this.message,
    required this.timeLabel,
  });

  final ChatMessage message;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sources = message.sources;
    final externalRefs = message.externalRefs;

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
              if (sources != null && sources.isNotEmpty) ...[
                StatusPill(
                  key: const Key('chat_verified_badge'),
                  label:
                      'Answered from ${sources.length} verified ${sources.length == 1 ? 'source' : 'sources'}',
                  type: StatusPillType.success,
                  icon: Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: colors.successText,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs + 1,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md - 1,
                  vertical: AppSpacing.sm - 1,
                ),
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
                child: Text(
                  message.text,
                  style: AppTextStyles.bodyDefault.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (sources != null && sources.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                _VerifiedSourcesCard(sources: sources),
              ],
              if (externalRefs != null) ...[
                const SizedBox(height: AppSpacing.xs),
                _ExternalRefsCard(refs: externalRefs),
              ],
              const SizedBox(height: AppSpacing.xxs),
              Text(
                timeLabel,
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

class _VerifiedSourcesCard extends StatelessWidget {
  const _VerifiedSourcesCard({required this.sources});

  final List<ChatSource> sources;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('chat_verified_sources_card'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: colors.borderSubtle,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'VERIFIED SOURCES',
            style: AppTextStyles.overline.copyWith(color: colors.textTertiary),
          ),
          const SizedBox(height: AppSpacing.sm - 2),
          for (var i = 0; i < sources.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: AppSpacing.sm - 2),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              const SizedBox(height: AppSpacing.sm - 2),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors.bgPrimarySubtle,
                    borderRadius: BorderRadius.circular(AppRadius.sm - 3),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.menu_book_outlined,
                    size: 17,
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
                        sources[i].title,
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sources[i].subtitle,
                        style: AppTextStyles.captionDefault.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                StatusPill(
                  label: '${sources[i].matchPercent}%',
                  type: StatusPillType.success,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ExternalRefsCard extends StatelessWidget {
  const _ExternalRefsCard({required this.refs});

  final ChatExternalRefs refs;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('chat_external_refs_card'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.bgLavender,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'FROM ChEMBL & CLINICALTRIALS.GOV',
            style: AppTextStyles.overline.copyWith(color: colors.textBrand),
          ),
          const SizedBox(height: AppSpacing.sm - 2),
          // Drug pill chip
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm - 2,
              AppSpacing.xs,
              AppSpacing.md - 2,
              AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: colors.bgPrimarySubtle,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.medication_outlined,
                    size: 15,
                    color: colors.textBrand,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  refs.drugName,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs - 2),
                Text(
                  refs.drugClass,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm - 2),
          // Clinical trial card
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm - 1,
            ),
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors.infoSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.sm - 3),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.monitor_heart_outlined,
                    size: 17,
                    color: colors.infoText,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm - 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        refs.trialTitle,
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusPill(
                            label: refs.trialStatus,
                            type: StatusPillType.success,
                            icon: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: colors.successFill,
                                shape: BoxShape.circle,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 3,
                            ),
                          ),
                          Text(
                            refs.trialId,
                            style: AppTextStyles.captionDefault.copyWith(
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
