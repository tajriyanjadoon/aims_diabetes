import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';

/// Blood Glucose hero card for the Home Dashboard (Figma node `8:31`).
///
/// Sourced directly from the Glucose module (`GlucoseProvider`: [latestReading]
/// and 7-day [dailySeries]) so readings added anywhere in the app immediately
/// update the Home dashboard. Renders the latest glucose value, flat semantic
/// status indicator, context and formatted timestamp, an informational trend
/// label derived from [dailySeries], and a gap-safe [CustomPainter] sparkline.
class GlucoseCard extends StatelessWidget {
  const GlucoseCard({
    super.key,
    required this.latestReading,
    this.dailySeries = const [],
    this.unit = 'mg/dL',
    this.isLoading = false,
  });

  /// Latest reading from `GlucoseProvider.latestReading`, or `null` when empty.
  final GlucoseLog? latestReading;

  /// Ordered 7-day daily averages (oldest → newest) from `GlucoseSummary.dailySeries`.
  final List<GlucoseDailyPoint> dailySeries;

  /// Display unit (`mg/dL`).
  final String unit;

  /// True while initial glucose readings are still loading.
  final bool isLoading;

  String _formatReading(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  Color _statusColor(AppThemeColors colors, String status) {
    final normalized = status.trim().toLowerCase();
    if (normalized.contains('very high') || normalized.contains('low')) {
      return colors.dangerText;
    }
    if (normalized.contains('high') || normalized.contains('elevated')) {
      return colors.warningText;
    }
    if (normalized.contains('range') || normalized.contains('normal')) {
      return colors.successText;
    }
    return colors.infoText;
  }

  /// Computes a simple informational trend comparing the latest non-null day
  /// in [dailySeries] against the previous non-null day.
  String _computeTrendLabel() {
    final nonNullValues = dailySeries
        .map((p) => p.averageGlucose)
        .whereType<double>()
        .toList(growable: false);
    if (nonNullValues.length < 2) return '';

    final latest = nonNullValues.last;
    final previous = nonNullValues[nonNullValues.length - 2];
    final delta = latest - previous;

    if (delta.abs() <= 5.0) return 'Stable vs. yesterday';
    if (delta > 5.0) return 'Up vs. yesterday';
    return 'Down vs. yesterday';
  }

  IconData _trendIcon(String label) {
    final normalized = label.toLowerCase();
    if (normalized.contains('up') ||
        normalized.contains('high') ||
        normalized.contains('ris')) {
      return Icons.trending_up_rounded;
    }
    if (normalized.contains('down') ||
        normalized.contains('low') ||
        normalized.contains('fall')) {
      return Icons.trending_down_rounded;
    }
    return Icons.trending_flat_rounded;
  }

  Color _trendColor(AppThemeColors colors, String label) {
    final normalized = label.toLowerCase();
    if (normalized.contains('up') ||
        normalized.contains('high') ||
        normalized.contains('ris')) {
      return colors.warningText;
    }
    if (normalized.contains('down') ||
        normalized.contains('low') ||
        normalized.contains('fall')) {
      return colors.infoText;
    }
    return colors.successText;
  }

  String _formatTimestamp(DateTime? timestamp) {
    if (timestamp == null) return '';

    final local = timestamp.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);
    final diffDays = today.difference(date).inDays;

    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final dayLabel = switch (diffDays) {
      0 => 'Today',
      1 => 'Yesterday',
      _ => '${months[local.month - 1]} ${local.day}',
    };

    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$dayLabel, $hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final reading = latestReading;
    final sparklinePoints = dailySeries
        .map((p) => p.averageGlucose)
        .toList(growable: false);

    final statusColor = reading != null
        ? _statusColor(colors, reading.status)
        : colors.textTertiary;
    final timestampText = _formatTimestamp(reading?.recordedAt);
    final trendText = reading != null ? _computeTrendLabel() : '';

    final subtitleText = reading != null
        ? '${reading.measurementType} · $unit'
        : (isLoading ? 'Loading latest reading...' : 'No readings yet');

    final metaText = reading != null
        ? (timestampText.isNotEmpty ? timestampText : reading.measurementType)
        : (isLoading ? 'Syncing readings' : 'Tap to log your first reading');

    return Container(
      key: const Key('dashboard_glucose_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: AppSpacing.xl,
            offset: const Offset(0, AppSpacing.xs),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Top Row: Icon Chip + Title + Flat Status Indicator ────────────
          Row(
            children: [
              Container(
                width: AppSpacing.xxxl,
                height: AppSpacing.xxxl,
                decoration: BoxDecoration(
                  color: colors.bgPrimarySubtle,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  Icons.water_drop_outlined,
                  color: colors.textBrand,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Blood Glucose',
                      style: AppTextStyles.titleCard.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              if (reading != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: AppSpacing.xs,
                      height: AppSpacing.xs,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs + 2),
                    Text(
                      reading.status,
                      style: AppTextStyles.captionStrong.copyWith(
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ] else if (isLoading) ...[
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.bgPrimary,
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // ── Large Reading Value + Unit ────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                reading != null ? _formatReading(reading.glucoseValue) : '--',
                style: AppTextStyles.displayNumber.copyWith(
                  color: reading != null
                      ? colors.textPrimary
                      : colors.textTertiary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                unit,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.sm),

          // ── Meta Row: Timestamp + Informational Trend ─────────────────────
          Row(
            children: [
              Expanded(
                child: Text(
                  metaText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ),
              if (trendText.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _trendIcon(trendText),
                        size: 16,
                        color: _trendColor(colors, trendText),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Flexible(
                        child: Text(
                          trendText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.captionStrong.copyWith(
                            color: _trendColor(colors, trendText),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // ── Sparkline (Pure CustomPainter, gap-safe) ──────────────────────
          SizedBox(
            height: 44,
            width: double.infinity,
            child: CustomPaint(
              key: const Key('dashboard_glucose_sparkline'),
              painter: _GlucoseSparklinePainter(
                points: sparklinePoints,
                lineColor: colors.bgPrimary,
                dotFillColor: colors.bgSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws a smooth glucose trend sparkline with a soft area fill and end-point
/// dot from nullable daily averages, breaking cleanly on gap days (`null`)
/// rather than dropping to zero.
///
/// Degrades gracefully when given 0 non-null points (draws nothing) or 1
/// non-null point (draws a flat baseline and a single end-point dot).
class _GlucoseSparklinePainter extends CustomPainter {
  const _GlucoseSparklinePainter({
    required this.points,
    required this.lineColor,
    required this.dotFillColor,
  });

  final List<double?> points;
  final Color lineColor;
  final Color dotFillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    final nonNullValues = points.whereType<double>().toList(growable: false);
    if (nonNullValues.isEmpty) return;

    const dotRadius = 4.5;
    const verticalPad = 6.0;
    const horizontalPad = dotRadius + 2.0;
    final drawWidth = (size.width - horizontalPad * 2).clamp(0.0, size.width);
    final drawHeight = (size.height - verticalPad * 2).clamp(0.0, size.height);

    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Single non-null point fallback: subtle flat baseline + end dot.
    if (nonNullValues.length == 1) {
      final midY = size.height / 2;
      final start = Offset(horizontalPad, midY);
      final end = Offset(size.width - horizontalPad, midY);
      canvas.drawLine(start, end, linePaint);
      _drawEndDot(canvas, end, dotRadius);
      return;
    }

    double minVal = nonNullValues.first;
    double maxVal = nonNullValues.first;
    for (final p in nonNullValues) {
      if (p < minVal) minVal = p;
      if (p > maxVal) maxVal = p;
    }
    final range = maxVal - minVal;
    final stepX = points.length > 1 ? drawWidth / (points.length - 1) : 0.0;

    // Split non-null points into contiguous runs so gap days break the line.
    final runs = <List<Offset>>[];
    var currentRun = <Offset>[];
    Offset? lastOffset;

    for (var i = 0; i < points.length; i++) {
      final value = points[i];
      if (value != null) {
        final x = points.length == 1
            ? horizontalPad + drawWidth / 2
            : horizontalPad + stepX * i;
        final normalizedY = range == 0 ? 0.5 : (value - minVal) / range;
        final y = verticalPad + drawHeight * (1 - normalizedY);
        final offset = Offset(x, y);
        currentRun.add(offset);
        lastOffset = offset;
      } else if (currentRun.isNotEmpty) {
        runs.add(currentRun);
        currentRun = <Offset>[];
      }
    }
    if (currentRun.isNotEmpty) {
      runs.add(currentRun);
    }

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.16),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    for (final run in runs) {
      if (run.length < 2) continue;

      final strokePath = Path()..moveTo(run.first.dx, run.first.dy);
      for (var i = 0; i < run.length - 1; i++) {
        final current = run[i];
        final next = run[i + 1];
        final controlX = (current.dx + next.dx) / 2;
        strokePath.cubicTo(
          controlX,
          current.dy,
          controlX,
          next.dy,
          next.dx,
          next.dy,
        );
      }

      final fillPath = Path.from(strokePath)
        ..lineTo(run.last.dx, size.height)
        ..lineTo(run.first.dx, size.height)
        ..close();

      canvas.drawPath(fillPath, fillPaint);
      canvas.drawPath(strokePath, linePaint);
    }

    if (lastOffset != null) {
      _drawEndDot(canvas, lastOffset, dotRadius);
    }
  }

  void _drawEndDot(Canvas canvas, Offset center, double radius) {
    final fillPaint = Paint()
      ..color = dotFillColor
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    canvas.drawCircle(center, radius, fillPaint);
    canvas.drawCircle(center, radius, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _GlucoseSparklinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.dotFillColor != dotFillColor;
  }
}
