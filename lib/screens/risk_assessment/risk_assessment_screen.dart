import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/risk_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/risk_assessment/risk_disclaimer_banner.dart';
import '../../widgets/risk_assessment/risk_option_tile.dart';
import 'risk_results_screen.dart';

/// 7-question CDC Prediabetes Risk Assessment questionnaire matching Figma
/// `03 · Risk Assessment` (`22:63`).
///
/// Loads questions and pre-fills Q7 BMI (when available from [AuthProvider]) via
/// [RiskProvider.loadInitial]. Submitting the last step scores a preview via
/// [RiskProvider.submit] and navigates to [RiskResultsScreen].
class RiskAssessmentScreen extends StatefulWidget {
  const RiskAssessmentScreen({super.key});

  @override
  State<RiskAssessmentScreen> createState() => _RiskAssessmentScreenState();
}

class _RiskAssessmentScreenState extends State<RiskAssessmentScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadQuestions();
    });
  }

  double? _readUserBmi() {
    try {
      return context.read<AuthProvider>().currentUser?.bmi;
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  void _loadQuestions({bool refresh = false}) {
    try {
      context.read<RiskProvider>().loadInitial(
            userBmi: _readUserBmi(),
            refresh: refresh,
          );
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to mount without RiskProvider.
    }
  }

  void _onBackPressed(RiskProvider? provider) {
    if (provider != null && provider.isSubmitting) return;
    if (provider != null && provider.currentStepIndex > 0) {
      provider.previousStep();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _onContinuePressed(RiskProvider provider) async {
    if (!provider.canContinue || provider.isSubmitting) return;

    if (!provider.isLastStep) {
      provider.nextStep();
      return;
    }

    final ok = await provider.submit();
    if (!mounted) return;

    if (ok) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const RiskResultsScreen(),
        ),
      );
    } else {
      final message = provider.errorMessage ??
          'Unable to score risk assessment. Please try again.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    RiskProvider? provider;
    try {
      provider = context.watch<RiskProvider>();
    } on ProviderNotFoundException catch (_) {
      provider = null;
    }

    final questions = provider?.questions ?? const [];
    final isInitialLoading = provider != null &&
        provider.isLoading &&
        !provider.hasLoaded &&
        questions.isEmpty;
    final hasError = provider != null &&
        provider.errorMessage != null &&
        questions.isEmpty;
    final currentQuestion = provider?.currentQuestion;
    final showQuestionnaire =
        !isInitialLoading && !hasError && currentQuestion != null;

    final stepNumber = (provider?.currentStepIndex ?? 0) + 1;
    final totalSteps = questions.length;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: !showQuestionnaire,
        child: Column(
          children: [
            _AssessmentAppBar(
              stepLabel: showQuestionnaire ? 'Step $stepNumber / $totalSteps' : null,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                isInitialLoading: isInitialLoading,
                hasError: hasError,
                stepNumber: stepNumber,
                totalSteps: totalSteps,
              ),
            ),
            if (showQuestionnaire && provider != null)
              _StickyFooter(
                isLastStep: provider.isLastStep,
                canContinue: provider.canContinue,
                isSubmitting: provider.isSubmitting,
                onBack: () => _onBackPressed(provider),
                onContinue: () => _onContinuePressed(provider!),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required RiskProvider? provider,
    required bool isInitialLoading,
    required bool hasError,
    required int stepNumber,
    required int totalSteps,
  }) {
    final colors = context.appColors;

    if (isInitialLoading) {
      return const SkeletonLoader(
        itemCount: 4,
        padding: EdgeInsets.all(AppSpacing.lg),
      );
    }

    if (hasError && provider != null) {
      return ErrorState(
        message: provider.errorMessage!,
        onRetry: () => _loadQuestions(refresh: true),
      );
    }

    final question = provider?.currentQuestion;
    if (provider == null || question == null) {
      return EmptyState(
        icon: Icon(
          Icons.verified_user_outlined,
          color: colors.textBrand,
          size: 32,
        ),
        title: 'Assessment unavailable',
        message: 'We could not load the CDC Prediabetes Risk Test right now.',
        buttonLabel: 'Go back',
        onPressed: () => Navigator.of(context).maybePop(),
      );
    }

    final selectedOptionId = provider.selectedOptionIdForCurrent;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Progress Track ───────────────────────────────────────────────
          Container(
            key: const Key('risk_progress_bar'),
            height: 8,
            decoration: BoxDecoration(
              color: colors.bgSurfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              key: const Key('risk_progress_fill'),
              widthFactor: provider.progress,
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: colors.bgPrimary,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ── Question Header ──────────────────────────────────────────────
          Text(
            'QUESTION $stepNumber OF $totalSteps',
            key: const Key('risk_question_overline'),
            style: AppTextStyles.overline.copyWith(color: colors.textBrand),
          ),
          const SizedBox(height: AppSpacing.xs - 1),
          Text(
            question.title,
            key: const Key('risk_question_title'),
            style: AppTextStyles.h1.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs - 1),
          Text(
            question.subtitle,
            key: const Key('risk_question_subtitle'),
            style: AppTextStyles.bodyDefault.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ── Selectable Option Tiles ──────────────────────────────────────
          for (var i = 0; i < question.options.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            RiskOptionTile(
              key: Key('risk_option_${question.options[i].id}'),
              option: question.options[i],
              isSelected: selectedOptionId == question.options[i].id,
              enabled: !provider.isSubmitting,
              onTap: () => provider.selectOption(
                question.id,
                question.options[i].id,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AssessmentAppBar extends StatelessWidget {
  const _AssessmentAppBar({
    required this.stepLabel,
    required this.onBack,
  });

  final String? stepLabel;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: InkWell(
              key: const Key('risk_assessment_back_button'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.textPrimary,
                  size: 24,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Risk Assessment',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          if (stepLabel != null)
            StatusPill(
              key: const Key('risk_step_pill'),
              label: stepLabel!,
              type: StatusPillType.brand,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs - 1,
              ),
            )
          else
            const SizedBox(width: 42, height: 42),
        ],
      ),
    );
  }
}

class _StickyFooter extends StatelessWidget {
  const _StickyFooter({
    required this.isLastStep,
    required this.canContinue,
    required this.isSubmitting,
    required this.onBack,
    required this.onContinue,
  });

  final bool isLastStep;
  final bool canContinue;
  final bool isSubmitting;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm + 2,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const RiskDisclaimerBanner(
                key: Key('risk_questionnaire_disclaimer'),
                text: RiskDisclaimerBanner.defaultQuestionnaireText,
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        key: const Key('risk_back_button'),
                        onPressed: isSubmitting ? null : onBack,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: colors.bgSurface,
                          foregroundColor: colors.textPrimary,
                          side: BorderSide(
                            color: colors.borderDefault,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          textStyle: AppTextStyles.labelButton,
                        ),
                        child: const Text('Back'),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: PrimaryButton(
                      key: const Key('risk_continue_button'),
                      text: isLastStep ? 'See result' : 'Continue',
                      isEnabled: canContinue,
                      isLoading: isSubmitting,
                      onPressed: onContinue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
