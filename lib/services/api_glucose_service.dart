import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/glucose_model.dart';
import 'glucose_service.dart';

/// Live FastAPI implementation of [GlucoseService].
///
/// Communicates through the authenticated [ApiClient] against
/// `/api/v1/health-logs/glucose*`:
/// - `GET /health-logs/glucose` (with optional `days` or `date`; `tz_offset`
///   auto-appended by [ApiClient.get])
/// - `POST /health-logs/glucose`
/// - `DELETE /health-logs/glucose/{id}`
/// - `GET /health-logs/glucose/summary?days=N`
///
/// All glucose values remain in `mg/dL` without unit conversion, and UTC
/// `recorded_at` timestamps are parsed into local [DateTime]s by
/// [GlucoseLog.fromJson].
class ApiGlucoseService implements GlucoseService {
  ApiGlucoseService(
    this._apiClient, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ApiClient _apiClient;
  final DateTime Function() _clock;

  static const List<String> _weekdayLabels = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  Future<List<GlucoseLog>> getReadings({
    int? days,
    String? date,
  }) async {
    try {
      final trimmedDate = date?.trim();
      final query = <String, dynamic>{
        'days': ?days,
        if (trimmedDate != null && trimmedDate.isNotEmpty) 'date': trimmedDate,
      };

      final response = await _apiClient.get(
        '/health-logs/glucose',
        queryParameters: query.isEmpty ? null : query,
      );

      if (response is! List) {
        throw ApiException(
          'Unexpected response format from glucose readings endpoint.',
        );
      }

      return List<GlucoseLog>.unmodifiable(
        response.map((item) {
          if (item is! Map) {
            throw ApiException(
              'Unexpected item format in glucose readings response.',
            );
          }
          return _mapGlucoseLog(item);
        }),
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<GlucoseLog> addReading({
    required String measurementType,
    required double glucoseValue,
    String? notes,
    DateTime? recordedAt,
  }) async {
    try {
      final when = _displayLabelToWhen(measurementType);
      final trimmedNotes = notes?.trim();
      final payload = <String, dynamic>{
        'glucose_value': glucoseValue,
        'when': ?when,
        if (trimmedNotes != null && trimmedNotes.isNotEmpty)
          'notes': trimmedNotes,
        if (recordedAt != null)
          'recorded_at': recordedAt.toUtc().toIso8601String(),
      };

      final response = await _apiClient.post(
        '/health-logs/glucose',
        data: payload,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from create glucose endpoint.',
        );
      }

      return _mapGlucoseLog(response);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> deleteReading(int id) async {
    try {
      await _apiClient.delete('/health-logs/glucose/$id');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<GlucoseSummary> getSummary({int days = 7}) async {
    final effectiveDays = days < 1 ? 1 : days;

    try {
      final summaryRaw = await _apiClient.get(
        '/health-logs/glucose/summary',
        queryParameters: <String, dynamic>{'days': effectiveDays},
      );

      if (summaryRaw is! Map) {
        throw ApiException(
          'Unexpected response format from glucose summary endpoint.',
        );
      }

      final readings = await getReadings(days: effectiveDays);

      final totalReadings = _asInt(summaryRaw['total_readings']) ?? 0;
      final averageGlucose = _asDouble(summaryRaw['average_glucose']) ?? 0.0;
      final timeInRangePercent =
          _asDouble(summaryRaw['time_in_range_percent']) ?? 0.0;
      final lowCount = _asInt(summaryRaw['hypoglycemia_readings']) ?? 0;
      final highCount = _asInt(summaryRaw['hyperglycemia_readings']) ?? 0;
      final rawInRange = totalReadings - highCount - lowCount;
      final inRangeCount = rawInRange < 0 ? 0 : rawInRange;
      final readingsPerDay = totalReadings / effectiveDays;

      final dailySeries = (totalReadings == 0 && readings.isEmpty)
          ? const <GlucoseDailyPoint>[]
          : _buildDailySeries(readings, effectiveDays);

      return GlucoseSummary(
        totalReadings: totalReadings,
        averageGlucose: averageGlucose,
        timeInRangePercent: timeInRangePercent,
        readingsPerDay: readingsPerDay,
        lowCount: lowCount,
        inRangeCount: inRangeCount,
        highCount: highCount,
        dailySeries: dailySeries,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  List<GlucoseDailyPoint> _buildDailySeries(
    List<GlucoseLog> readings,
    int effectiveDays,
  ) {
    final now = _clock().toLocal();
    final endDay = DateTime(now.year, now.month, now.day);
    final startDay = DateTime(
      endDay.year,
      endDay.month,
      endDay.day - (effectiveDays - 1),
    );

    final byDate = <DateTime, List<double>>{};
    for (final reading in readings) {
      final local = reading.recordedAt.toLocal();
      final dayKey = DateTime(local.year, local.month, local.day);
      if (dayKey.isBefore(startDay) || dayKey.isAfter(endDay)) continue;
      byDate.putIfAbsent(dayKey, () => <double>[]).add(reading.glucoseValue);
    }

    return List<GlucoseDailyPoint>.generate(
      effectiveDays,
      (index) {
        final date = DateTime(
          startDay.year,
          startDay.month,
          startDay.day + index,
        );
        final dayLabel = _weekdayLabels[date.weekday - 1];
        final values = byDate[date];

        if (values == null || values.isEmpty) {
          return GlucoseDailyPoint(
            date: date,
            dayLabel: dayLabel,
            averageGlucose: null,
            readingCount: 0,
          );
        }

        final sum = values.reduce((a, b) => a + b);
        return GlucoseDailyPoint(
          date: date,
          dayLabel: dayLabel,
          averageGlucose: sum / values.length,
          readingCount: values.length,
        );
      },
      growable: false,
    );
  }

  static GlucoseLog _mapGlucoseLog(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);

    final mappedWhen = _whenToDisplayLabel(json['when']?.toString());
    if (mappedWhen != null) {
      json['measurement_type'] = mappedWhen;
    }

    final normalizedStatus = _normalizeLogStatus(json['status']);
    if (normalizedStatus != null) {
      json['status'] = normalizedStatus;
    } else {
      json.remove('status');
    }

    return GlucoseLog.fromJson(json);
  }

  static String? _whenToDisplayLabel(String? rawWhen) {
    if (rawWhen == null) return null;
    return switch (rawWhen.trim().toLowerCase()) {
      'fasting' => 'Fasting',
      'before_meal' => 'Before meal',
      'after_meal' => 'After meal',
      'bedtime' => 'Bedtime',
      'random' => 'Random',
      _ => null,
    };
  }

  static String? _displayLabelToWhen(String measurementType) {
    final normalized = measurementType
        .trim()
        .toLowerCase()
        .replaceAll('-', '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return switch (normalized) {
      'fasting' => 'fasting',
      'before_meal' || 'pre_meal' => 'before_meal',
      'after_meal' || 'post_meal' => 'after_meal',
      'bedtime' => 'bedtime',
      'random' => 'random',
      _ => null,
    };
  }

  static String? _normalizeLogStatus(dynamic rawStatus) {
    if (rawStatus is! String) return null;
    final trimmed = rawStatus.trim();
    if (trimmed.isEmpty) return null;
    return switch (trimmed.toLowerCase()) {
      'low' => GlucoseTargetRange.statusLow,
      'normal' || 'in_range' || 'in range' => GlucoseTargetRange.statusInRange,
      'high' => GlucoseTargetRange.statusHigh,
      _ => trimmed,
    };
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
