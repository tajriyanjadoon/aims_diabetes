import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/analytics_model.dart';

/// "Glucose trend" smooth line/area chart card matching Figma
/// `13 · Analytics & Reports` (`53:298`–`53:310`).
///
/// Built with a pure [CustomPainter] (zero chart packages):
/// - Smooth cubic curve in `bgPrimary`
/// - Subtle vertical `bgPrimary` area fill beneath the line
/// - Highlighted terminal dot at the latest point
/// - X-axis bucket labels (`W1–W4`, `Mon–Sun`, `M1–M3`)
class AnalyticsGlucoseTrendCard extends StatelessWidget {
  const AnalyticsGlucoseTrendCard({
    super.key,
    required this.summary,
  });

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final series = summary.trendSeries;

    return Container(
      key: const Key('analytics_glucose_trend_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.05),
            blurRadius: AppSpacing.md,
            offset: const Offset(0, AppSpacing.xxs),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Glucose trend',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleCard.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                summary.period.spanLabel,
                key: const Key('analytics_trend_span_label'),
                style: AppTextStyles.captionStrong.copyWith(
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 120,
            width: double.infinity,
            child: CustomPaint(
              key: const Key('analytics_glucose_trend_canvas'),
              painter: _AnalyticsTrendPainter(
                series: series,
                lineColor: colors.bgPrimary,
                dotRingColor: colors.bgSurface,
              ),
            ),
          ),
          if (series.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              key: const Key('analytics_trend_x_labels'),
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final point in series)
                  Text(
                    point.label,
                    style: AppTextStyles.captionDefault.copyWith(
                      color: colors.textTertiary,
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

class _AnalyticsTrendPainter extends CustomPainter {
  const _AnalyticsTrendPainter({
    required this.series,
    required this.lineColor,
    required this.dotRingColor,
  });

  final List<AnalyticsTrendPoint> series;
  final Color lineColor;
  final Color dotRingColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty || size.width <= 0 || size.height <= 0) return;

    const double topPad = 12.0;
    const double bottomPad = 12.0;
    const double horizontalPad = 8.0;

    final plotLeft = horizontalPad;
    final plotRight = math.max(plotLeft + 1, size.width - horizontalPad);
    final plotWidth = plotRight - plotLeft;
    final plotTop = topPad;
    final plotBottom = math.max(plotTop + 1, size.height - bottomPad);
    final plotHeight = plotBottom - plotTop;

    var minVal = series.first.averageGlucose;
    var maxVal = series.first.averageGlucose;
    for (final p in series) {
      if (p.averageGlucose < minVal) minVal = p.averageGlucose;
      if (p.averageGlucose > maxVal) maxVal = p.averageGlucose;
    }

    final span = math.max(maxVal - minVal, 16.0);
    final yPad = math.max(span * 0.25, 6.0);
    final yMin = minVal - yPad;
    final yMax = maxVal + yPad;
    final ySpan = yMax - yMin;

    final points = <Offset>[];
    for (var i = 0; i < series.length; i++) {
      final dx = series.length == 1
          ? plotLeft + plotWidth / 2
          : plotLeft + (plotWidth * i / (series.length - 1));
      final normalized = (series[i].averageGlucose - yMin) / ySpan;
      final dy = plotTop + plotHeight * (1.0 - normalized);
      points.add(Offset(dx, dy));
    }

    // Build smooth cubic path through the points.
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) {
      linePath.lineTo(points.first.dx + 0.1, points.first.dy);
    } else {
      for (var i = 0; i < points.length - 1; i++) {
        final p0 = points[i];
        final p1 = points[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
    }

    // Area fill underneath the smooth curve.
    if (points.length >= 2) {
      final areaPath = Path.from(linePath)
        ..lineTo(points.last.dx, plotBottom)
        ..lineTo(points.first.dx, plotBottom)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.14),
            lineColor.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom))
        ..style = PaintingStyle.fill;
      canvas.drawPath(areaPath, areaPaint);
    }

    // Stroke smooth trend line.
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    // Highlighted terminal point dot.
    final last = points.last;
    canvas.drawCircle(
      last,
      6.5,
      Paint()
        ..color = dotRingColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      last,
      4.5,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _AnalyticsTrendPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.dotRingColor != dotRingColor;
  }
}
