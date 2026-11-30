import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';

/// Blood Glucose hero card for the Home Dashboard (Figma node `8:31`).
///
/// Displays the latest glucose reading, flat semantic status indicator, reading
/// context and formatted timestamp, trend indicator, and a pure [CustomPainter]
/// sparkline without external charting packages.
class GlucoseCard extends StatelessWidget {
  const GlucoseCard({
    super.key,
    required this.glucose,
  });

  final DashboardGlucoseSummary glucose;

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
    final statusColor = _statusColor(colors, glucose.status);
    final timestampText = _formatTimestamp(glucose.recordedAt);
    final trendText = glucose.trendLabel?.trim() ?? '';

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
          // ── Top Row: Icon Chip + Title + Status Pill ──────────────────────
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
                      '${glucose.measurementType} · ${glucose.unit}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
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
                    glucose.status,
                    style: AppTextStyles.captionStrong.copyWith(
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // ── Large Reading Value + Unit ────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _formatReading(glucose.glucoseValue),
                style: AppTextStyles.displayNumber.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                glucose.unit,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.sm),

          // ── Meta Row: Context / Timestamp + Trend ─────────────────────────
          Row(
            children: [
              Expanded(
                child: Text(
                  timestampText.isNotEmpty
                      ? timestampText
                      : glucose.measurementType,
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

          // ── Sparkline (Pure CustomPainter) ────────────────────────────────
          SizedBox(
            height: 44,
            width: double.infinity,
            child: CustomPaint(
              key: const Key('dashboard_glucose_sparkline'),
              painter: _GlucoseSparklinePainter(
                points: glucose.sparklinePoints,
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

/// Draws a smooth glucose trend sparkline with a soft area fill and end-point dot.
///
/// Degrades gracefully when given 0 points (draws nothing) or 1 point
/// (draws a flat baseline and a single end-point dot).
class _GlucoseSparklinePainter extends CustomPainter {
  const _GlucoseSparklinePainter({
    required this.points,
    required this.lineColor,
    required this.dotFillColor,
  });

  final List<double> points;
  final Color lineColor;
  final Color dotFillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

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

    // Single-point fallback: draw a subtle flat baseline + end dot.
    if (points.length == 1) {
      final midY = size.height / 2;
      final start = Offset(horizontalPad, midY);
      final end = Offset(size.width - horizontalPad, midY);
      canvas.drawLine(start, end, linePaint);
      _drawEndDot(canvas, end, dotRadius);
      return;
    }

    double minVal = points.first;
    double maxVal = points.first;
    for (final p in points) {
      if (p < minVal) minVal = p;
      if (p > maxVal) maxVal = p;
    }
    final range = maxVal - minVal;

    final offsets = <Offset>[];
    final stepX = drawWidth / (points.length - 1);

    for (var i = 0; i < points.length; i++) {
      final x = horizontalPad + stepX * i;
      final normalizedY = range == 0 ? 0.5 : (points[i] - minVal) / range;
      final y = verticalPad + drawHeight * (1 - normalizedY);
      offsets.add(Offset(x, y));
    }

    // Build smooth cubic curve through the points.
    final strokePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 0; i < offsets.length - 1; i++) {
      final current = offsets[i];
      final next = offsets[i + 1];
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

    // Soft gradient fill beneath the curve.
    final fillPath = Path.from(strokePath)
      ..lineTo(offsets.last.dx, size.height)
      ..lineTo(offsets.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.16),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(strokePath, linePaint);
    _drawEndDot(canvas, offsets.last, dotRadius);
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
