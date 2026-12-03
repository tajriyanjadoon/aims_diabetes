import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Informational 7-day Mon–Sun local week strip matching Figma
/// `04 · Health Tracking` (node `24:87`).
///
/// Highlights today's local date with a brand-purple rounded pill (`bgPrimary`
/// + `textOnPrimary` + brand shadow).
class TrackWeekStrip extends StatelessWidget {
  const TrackWeekStrip({
    super.key,
    this.referenceDate,
  });

  /// Optional reference date for deterministic testing; defaults to `DateTime.now()`.
  final DateTime? referenceDate;

  static const List<String> _weekdayInitials = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  @override
  Widget build(BuildContext context) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final today = DateTime(now.year, now.month, now.day);
    // DateTime.weekday: Monday = 1 .. Sunday = 7
    final monday = today.subtract(Duration(days: today.weekday - 1));

    return Row(
      key: const Key('track_week_strip'),
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs - 2),
          Expanded(
            child: _WeekDayPill(
              dayLetter: _weekdayInitials[i],
              dayNumber: monday.add(Duration(days: i)).day,
              isToday: monday.add(Duration(days: i)) == today,
            ),
          ),
        ],
      ],
    );
  }
}

class _WeekDayPill extends StatelessWidget {
  const _WeekDayPill({
    required this.dayLetter,
    required this.dayNumber,
    required this.isToday,
  });

  final String dayLetter;
  final int dayNumber;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return Container(
      key: isToday ? const Key('track_week_today_pill') : null,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm - 2),
      decoration: BoxDecoration(
        color: isToday ? appColors.bgPrimary : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: isToday
            ? [
                BoxShadow(
                  color: appColors.bgPrimary.withValues(alpha: 0.32),
                  blurRadius: AppSpacing.lg,
                  offset: const Offset(0, AppSpacing.xs),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            dayLetter,
            style: AppTextStyles.captionDefault.copyWith(
              color: isToday ? appColors.textOnPrimary : appColors.textTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs - 2),
          Text(
            '$dayNumber',
            style: AppTextStyles.labelStrong.copyWith(
              color: isToday ? appColors.textOnPrimary : appColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
