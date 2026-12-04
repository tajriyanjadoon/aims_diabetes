import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Quick-start prompt chips shown beneath the welcome message before the user
/// has sent any prompts.
class ChatSuggestedPrompts extends StatelessWidget {
  const ChatSuggestedPrompts({
    super.key,
    required this.onPromptTap,
    this.prompts = defaultPrompts,
  });

  static const List<String> defaultPrompts = <String>[
    'Is metformin safe during intermittent fasting?',
    'Why is my morning blood sugar high?',
    'Low-carb breakfast ideas',
    'Does walking after meals help?',
  ];

  final ValueChanged<String> onPromptTap;
  final List<String> prompts;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      key: const Key('chat_suggested_prompts'),
      padding: const EdgeInsets.only(left: 44),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (var i = 0; i < prompts.length; i++)
            Material(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: InkWell(
                key: Key('chat_suggested_prompt_$i'),
                onTap: () => onPromptTap(prompts[i]),
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                      color: colors.borderBrand.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    prompts[i],
                    style: AppTextStyles.captionStrong.copyWith(
                      color: colors.textBrand,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
