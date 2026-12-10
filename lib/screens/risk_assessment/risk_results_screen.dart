import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/risk_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/risk_assessment/risk_breakdown_card.dart';
import '../../widgets/risk_assessment/risk_disclaimer_banner.dart';
import '../../widgets/risk_assessment/risk_recommendations_card.dart';
import '../../widgets/risk_assessment/risk_result_hero_card.dart';

/// Prediabetes Risk Results screen matching Figma `12 · Risk Results` (`54:212`).
///
/// Displays [RiskProvider.draftResult] (the just-computed preview), falling back
/// to [RiskProvider.latestResult], or a graceful empty/error view if neither is
/// available. `"Retake"` resets the questionnaire draft and pops back; `"Save result"`
/// persists the preview via [RiskProvider.saveResult] and returns to Home.
class RiskResultsScreen extends StatelessWidget {
  const RiskResultsScreen({super.key});

  double? _readUserBmi(BuildContext context) {
    try {
      return context.read<AuthProvider>().currentUser?.bmi;
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  void _onRetakePressed(BuildContext context, RiskProvider? riskProvider) {
    if (riskProvider != null && riskProvider.isSubmitting) return;
    riskProvider?.retake(userBmi: _readUserBmi(context));
    Navigator.of(context).maybePop();
  }

  Future<void> _onSavePressed(
    BuildContext context,
    RiskProvider? riskProvider,
  ) async {
    if (riskProvider == null || riskProvider.isSubmitting) return;

    final saved = await riskProvider.saveResult();
    if (!context.mounted) return;

    if (saved) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Risk assessment result saved'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      final message = riskProvider.errorMessage ??
          'Unable to save result. Please try again.';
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

    RiskProvider? riskProvider;
    try {
      riskProvider = context.watch<RiskProvider>();
    } on ProviderNotFoundException catch (_) {
      riskProvider = null;
    }

    final result = riskProvider?.draftResult ?? riskProvider?.latestResult;
    final isSubmitting = riskProvider?.isSubmitting ?? false;
    final hasResult = result != null;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: !hasResult,
        child: Column(
          children: [
            _ResultsAppBar(
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: !hasResult
                  ? _buildFallbackBody(context, riskProvider)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RiskResultHeroCard(result: result),
                          if (result.factors.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            RiskBreakdownCard(factors: result.factors),
                          ],
                          if (result.recommendations.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            RiskRecommendationsCard(
                              recommendations: result.recommendations,
                              riskLevel: result.riskLevel,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          const RiskDisclaimerBanner(
                            key: Key('risk_results_disclaimer_banner'),
                          ),
                        ],
                      ),
                    ),
            ),
            if (hasResult)
              _StickyActionBar(
                isSubmitting: isSubmitting,
                onRetake: () => _onRetakePressed(context, riskProvider),
                onSave: () => _onSavePressed(context, riskProvider),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackBody(BuildContext context, RiskProvider? riskProvider) {
    final colors = context.appColors;
    final errorMessage = riskProvider?.errorMessage;

    if (errorMessage != null && errorMessage.isNotEmpty) {
      return ErrorState(
        message: errorMessage,
        retryLabel: 'Go back',
        onRetry: () => Navigator.of(context).maybePop(),
      );
    }

    return EmptyState(
      icon: Icon(
        Icons.verified_user_outlined,
        color: colors.textBrand,
        size: 32,
      ),
      title: 'No risk result yet',
      message:
          'Complete the 7-question CDC Prediabetes Risk Test to view your screening result.',
      buttonLabel: 'Go back',
      onPressed: () => Navigator.of(context).maybePop(),
    );
  }
}

class _ResultsAppBar extends StatelessWidget {
  const _ResultsAppBar({required this.onBack});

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
              key: const Key('risk_results_back_button'),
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
              'Your Result',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(width: 42, height: 42),
        ],
      ),
    );
  }
}

class _StickyActionBar extends StatelessWidget {
  const _StickyActionBar({
    required this.isSubmitting,
    required this.onRetake,
    required this.onSave,
  });

  final bool isSubmitting;
  final VoidCallback onRetake;
  final VoidCallback onSave;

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
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    key: const Key('risk_results_retake_button'),
                    onPressed: isSubmitting ? null : onRetake,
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
                    child: const Text('Retake'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(
                  key: const Key('risk_results_save_button'),
                  text: 'Save result',
                  isLoading: isSubmitting,
                  onPressed: onSave,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
