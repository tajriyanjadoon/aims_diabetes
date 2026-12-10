import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Interactive 7-day Mon–Sun local week strip matching Figma
/// `04 · Health Tracking` (node `24:87`).
///
/// Renders four distinct visual states per day pill:
/// - **Selected**: solid `bgPrimary` + `textOnPrimary` + brand shadow.
/// - **Today (not selected)**: `bgPrimarySubtle` + `1.5px` `borderBrand` + `textBrand`.
/// - **Past (unselected)**: transparent, `textTertiary` letter + `textPrimary` number, tappable.
/// - **Future (after today)**: disabled (`onTap: null`) and muted (`0.45` opacity).
class TrackWeekStrip extends StatelessWidget {
  const TrackWeekStrip({
    super.key,
    this.referenceDate,
    this.selectedDate,
    this.onDaySelected,
  });

  /// Optional reference date for deterministic testing; defaults to `DateTime.now()`.
  final DateTime? referenceDate;

  /// Currently selected local calendar day; defaults to today ([referenceDate]).
  final DateTime? selectedDate;

  /// Called when today or a past day pill is tapped. Future days are disabled.
  final ValueChanged<DateTime>? onDaySelected;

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
    final selectedLocal = (selectedDate ?? today).toLocal();
    final selectedDay = DateTime(
      selectedLocal.year,
      selectedLocal.month,
      selectedLocal.day,
    );
    // DateTime.weekday: Monday = 1 .. Sunday = 7
    final monday = today.subtract(Duration(days: today.weekday - 1));

    return Row(
      key: const Key('track_week_strip'),
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs - 2),
          Expanded(
            child: Builder(
              builder: (_) {
                final day = monday.add(Duration(days: i));
                final isToday = day == today;
                final isSelected = day == selectedDay;
                final isFuture = day.isAfter(today);

                return _WeekDayPill(
                  index: i,
                  dayLetter: _weekdayInitials[i],
                  dayNumber: day.day,
                  isToday: isToday,
                  isSelected: isSelected,
                  isFuture: isFuture,
                  onTap: (!isFuture && onDaySelected != null)
                      ? () => onDaySelected!(day)
                      : null,
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _WeekDayPill extends StatelessWidget {
  const _WeekDayPill({
    required this.index,
    required this.dayLetter,
    required this.dayNumber,
    required this.isToday,
    required this.isSelected,
    required this.isFuture,
    required this.onTap,
  });

  final int index;
  final String dayLetter;
  final int dayNumber;
  final bool isToday;
  final bool isSelected;
  final bool isFuture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isTodayNotSelected = isToday && !isSelected;

    final Color backgroundColor;
    final BoxBorder? border;
    final List<BoxShadow>? boxShadow;
    final Color letterColor;
    final Color numberColor;

    if (isSelected) {
      backgroundColor = appColors.bgPrimary;
      border = null;
      boxShadow = [
        BoxShadow(
          color: appColors.bgPrimary.withValues(alpha: 0.32),
          blurRadius: AppSpacing.lg,
          offset: const Offset(0, AppSpacing.xs),
        ),
      ];
      letterColor = appColors.textOnPrimary;
      numberColor = appColors.textOnPrimary;
    } else if (isTodayNotSelected) {
      backgroundColor = appColors.bgPrimarySubtle;
      border = Border.all(color: appColors.borderBrand, width: 1.5);
      boxShadow = null;
      letterColor = appColors.textBrand;
      numberColor = appColors.textBrand;
    } else {
      backgroundColor = Colors.transparent;
      border = null;
      boxShadow = null;
      letterColor = appColors.textTertiary;
      numberColor = appColors.textPrimary;
    }

    final pillContainer = Container(
      key: isToday ? const Key('track_week_today_pill') : null,
      padding: EdgeInsets.symmetric(
        vertical: isTodayNotSelected
            ? (AppSpacing.sm - 2) - 1.5
            : AppSpacing.sm - 2,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: border,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: boxShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            dayLetter,
            style: AppTextStyles.captionDefault.copyWith(color: letterColor),
          ),
          const SizedBox(height: AppSpacing.xs - 2),
          Text(
            '$dayNumber',
            style: AppTextStyles.labelStrong.copyWith(color: numberColor),
          ),
        ],
      ),
    );

    final content = isFuture
        ? Opacity(opacity: 0.45, child: pillContainer)
        : pillContainer;

    return Semantics(
      button: !isFuture && onTap != null,
      enabled: !isFuture,
      selected: isSelected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('track_week_day_$index'),
          onTap: isFuture ? null : onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: content,
        ),
      ),
    );
  }
}
