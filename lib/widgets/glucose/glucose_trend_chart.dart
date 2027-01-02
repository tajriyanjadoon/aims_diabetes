import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';
import '../common/status_pill.dart';

/// "Last 7 days" blood glucose trend chart card matching Figma
/// `06 · Glucose Tracking` (node `51:167`).
///
/// Renders a header with an `"Avg <value>"` pill and a pure [CustomPainter]
/// line chart over a shaded informational target band (`70–140 mg/dL`), with
/// gap-safe line breaks for days without readings, per-day dots, a highlighted
/// latest point, and weekday labels along the x-axis.
class GlucoseTrendChart extends StatelessWidget {
  const GlucoseTrendChart({
    super.key,
    required this.summary,
  });

  final GlucoseSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('glucose_trend_chart_card'),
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
                  'Last 7 days',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleCard.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              StatusPill(
                key: const Key('glucose_chart_avg_pill'),
                label: 'Avg ${summary.averageGlucose.round()}',
                type: StatusPillType.brand,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm - 2,
                  vertical: AppSpacing.xxs + 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 156,
            width: double.infinity,
            child: CustomPaint(
              key: const Key('glucose_trend_chart_canvas'),
              painter: _GlucoseTrendChartPainter(
                series: summary.dailySeries,
                targetMin: summary.targetMin,
                targetMax: summary.targetMax,
                lineColor: colors.bgPrimary,
                bandColor: colors.successFill,
                dotFillColor: colors.bgSurface,
                labelStyle: AppTextStyles.captionDefault.copyWith(
                  color: colors.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlucoseTrendChartPainter extends CustomPainter {
  const _GlucoseTrendChartPainter({
    required this.series,
    required this.targetMin,
    required this.targetMax,
    required this.lineColor,
    required this.bandColor,
    required this.dotFillColor,
    required this.labelStyle,
  });

  final List<GlucoseDailyPoint> series;
  final double targetMin;
  final double targetMax;
  final Color lineColor;
  final Color bandColor;
  final Color dotFillColor;
  final TextStyle labelStyle;

  static const List<String> _weekdayFallback = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const double labelBandHeight = 22.0;
    const double plotTop = 10.0;
    const double plotBottomGap = 6.0;
    const double horizontalPad = 14.0;

    final plotBottom = math.max(
      plotTop + 1,
      size.height - labelBandHeight - plotBottomGap,
    );
    final plotHeight = plotBottom - plotTop;
    final plotLeft = horizontalPad;
    final plotRight = math.max(plotLeft + 1, size.width - horizontalPad);
    final plotWidth = plotRight - plotLeft;

    // 1. Scale Y-axis to always include BOTH the target band and all data points.
    var dataMin = targetMin;
    var dataMax = targetMax;
    for (final point in series) {
      final v = point.averageGlucose;
      if (v != null) {
        if (v < dataMin) dataMin = v;
        if (v > dataMax) dataMax = v;
      }
    }
    final rawSpan = math.max(dataMax - dataMin, 20.0);
    final yPad = math.max(rawSpan * 0.15, 10.0);
    final yMin = dataMin - yPad;
    final yMax = dataMax + yPad;
    final ySpan = yMax - yMin;

    double yFor(double value) {
      final normalized = (value - yMin) / ySpan;
      return plotTop + plotHeight * (1.0 - normalized);
    }

    // 2. Draw shaded target band between targetMin and targetMax.
    final bandTop = yFor(targetMax).clamp(plotTop, plotBottom);
    final bandBottom = yFor(targetMin).clamp(plotTop, plotBottom);
    final bandRect = Rect.fromLTRB(plotLeft, bandTop, plotRight, bandBottom);
    final bandPaint = Paint()
      ..color = bandColor.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bandRect, const Radius.circular(AppRadius.xs)),
      bandPaint,
    );

    if (series.isEmpty) return;

    double xFor(int index) {
      if (series.length == 1) {
        return plotLeft + plotWidth / 2;
      }
      return plotLeft + (plotWidth * index / (series.length - 1));
    }

    // 3. Split non-null points into contiguous runs so gap days break the line.
    final runs = <List<Offset>>[];
    var currentRun = <Offset>[];
    int? lastNonNullIndex;
    final nonNullPoints = <(int, Offset)>[];

    for (var i = 0; i < series.length; i++) {
      final avg = series[i].averageGlucose;
      if (avg != null) {
        final offset = Offset(xFor(i), yFor(avg));
        currentRun.add(offset);
        nonNullPoints.add((i, offset));
        lastNonNullIndex = i;
      } else if (currentRun.isNotEmpty) {
        runs.add(currentRun);
        currentRun = <Offset>[];
      }
    }
    if (currentRun.isNotEmpty) {
      runs.add(currentRun);
    }

    // 4. Draw smooth cubic curve + subtle gradient fill for each contiguous run.
    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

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
        ..lineTo(run.last.dx, plotBottom)
        ..lineTo(run.first.dx, plotBottom)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.14),
            lineColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom));

      canvas.drawPath(fillPath, fillPaint);
      canvas.drawPath(strokePath, linePaint);
    }

    // 5. Draw dots at each non-null point, highlighting the most-recent point.
    final regularFill = Paint()
      ..color = dotFillColor
      ..style = PaintingStyle.fill;
    final regularBorder = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final latestHalo = Paint()
      ..color = lineColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final latestFill = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;

    for (final (index, offset) in nonNullPoints) {
      if (index == lastNonNullIndex) {
        canvas.drawCircle(offset, 8.5, latestHalo);
        canvas.drawCircle(offset, 5.0, latestFill);
      } else {
        canvas.drawCircle(offset, 3.5, regularFill);
        canvas.drawCircle(offset, 3.5, regularBorder);
      }
    }

    // 6. Draw weekday labels centered under each x position.
    final labelY = size.height - labelBandHeight + 4.0;
    for (var i = 0; i < series.length; i++) {
      final point = series[i];
      final label = point.dayLabel.trim().isNotEmpty
          ? point.dayLabel
          : _weekdayFallback[point.date.weekday - 1];

      final tp = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      final dx = (xFor(i) - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(dx, labelY));
    }
  }

  @override
  bool shouldRepaint(covariant _GlucoseTrendChartPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.targetMin != targetMin ||
        oldDelegate.targetMax != targetMax ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.bandColor != bandColor ||
        oldDelegate.dotFillColor != dotFillColor ||
        oldDelegate.labelStyle != labelStyle;
  }
}
