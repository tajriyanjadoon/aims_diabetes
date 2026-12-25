import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Brand-gradient profile header card matching Figma `05 · Profile`
/// (`Profile Header`, node `26:114`).
///
/// Displays a 60×60 circular initials avatar, the user's name & email, and a
/// frosted pill `"Edit"` button.
class ProfileHeaderCard extends StatelessWidget {
  const ProfileHeaderCard({
    super.key,
    required this.name,
    required this.email,
    required this.onEditTap,
  });

  final String name;
  final String email;
  final VoidCallback onEditTap;

  static String initialsFor(String rawName) {
    final parts = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final displayName = name.trim().isEmpty ? 'Profile' : name.trim();
    final initials = initialsFor(name);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.purple600,
            AppColors.purple400,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: colors.bgPrimary.withValues(alpha: 0.35),
            blurRadius: 22,
            spreadRadius: -6,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.textOnPrimary.withValues(alpha: 0.2),
              border: Border.all(
                color: colors.textOnPrimary.withValues(alpha: 0.85),
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: AppTextStyles.h3.copyWith(color: colors.textOnPrimary),
            ),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h3.copyWith(color: colors.textOnPrimary),
                ),
                if (email.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    email.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionDefault.copyWith(
                      color: colors.textOnPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Material(
            color: colors.textOnPrimary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: InkWell(
              key: const Key('profile_header_edit_button'),
              onTap: onEditTap,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md - 2,
                  vertical: AppSpacing.xs + 1,
                ),
                child: Text(
                  'Edit',
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textOnPrimary,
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
