import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/water_model.dart';
import 'water_service.dart';

/// Live FastAPI implementation of [WaterService].
///
/// Communicates through the authenticated [ApiClient] against
/// `/api/v1/health-logs/water*`:
/// - `GET /health-logs/water?date=YYYY-MM-DD` (today's logs, newest first;
///   `tz_offset` auto-appended by [ApiClient.get])
/// - `GET /health-logs/water?days=N` (multi-day recent logs, newest first;
///   `tz_offset` auto-appended by [ApiClient.get])
/// - `POST /health-logs/water` (body `{ amount_ml, recorded_at? }`)
/// - `DELETE /health-logs/water/{id}` (`204 No Content`)
/// - `GET /health-logs/water/daily?date=YYYY-MM-DD` (`total_ml`, backend
///   `goal_ml`, optional `percent`/`remaining_ml`, and `entries[]`)
///
/// All water volumes map 1:1 in milliliters (`mL`) with zero unit conversion,
/// and UTC `recorded_at` timestamps are converted to local [DateTime]s by
/// [WaterLog.fromJson].
class ApiWaterService implements WaterService {
  ApiWaterService(
    this._apiClient, {
    DateTime Function()? clock,
    int recentDays = defaultRecentDays,
  })  : _clock = clock ?? DateTime.now,
        _recentDays = recentDays < 1 ? 1 : recentDays;

  /// Default lookback window (in days) for [getRecentLogs], matching the
  /// 7-day Track screen strip and [MockWaterService] history depth.
  static const int defaultRecentDays = 7;

  final ApiClient _apiClient;
  final DateTime Function() _clock;
  final int _recentDays;

  @override
  Future<List<WaterLog>> getTodayLogs() async {
    try {
      final today = _formatLocalDate(_clock().toLocal());
      final response = await _apiClient.get(
        '/health-logs/water',
        queryParameters: <String, dynamic>{'date': today},
      );

      return _parseLogList(response, 'today water logs');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<List<WaterLog>> getRecentLogs() async {
    try {
      final response = await _apiClient.get(
        '/health-logs/water',
        queryParameters: <String, dynamic>{'days': _recentDays},
      );

      return _parseLogList(response, 'recent water logs');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<WaterLog> addWater({
    required int amountMl,
    DateTime? recordedAt,
  }) async {
    try {
      final payload = <String, dynamic>{
        'amount_ml': amountMl,
        if (recordedAt != null)
          'recorded_at': recordedAt.toUtc().toIso8601String(),
      };

      final response = await _apiClient.post(
        '/health-logs/water',
        data: payload,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from create water log endpoint.',
        );
      }

      return WaterLog.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> deleteWater(int id) async {
    try {
      await _apiClient.delete('/health-logs/water/$id');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<WaterDailySummary> getDailySummary({DateTime? date}) async {
    try {
      final targetDate = _formatLocalDate((date ?? _clock()).toLocal());
      final response = await _apiClient.get(
        '/health-logs/water/daily',
        queryParameters: <String, dynamic>{'date': targetDate},
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from daily water summary endpoint.',
        );
      }

      final json = Map<String, dynamic>.from(response);
      final totalMl = _asInt(json['total_ml']) ?? 0;
      final goalMl = _asInt(json['goal_ml']) ?? WaterDailySummary.defaultGoalMl;

      final entriesRaw = json['entries'];
      final int logsCount;
      if (entriesRaw is List) {
        // Validate entry items via WaterLog.fromJson and use list length for count.
        for (final item in entriesRaw) {
          if (item is! Map) {
            throw ApiException(
              'Unexpected item format in daily water summary entries.',
            );
          }
        }
        logsCount = entriesRaw.length;
      } else {
        logsCount = _asInt(json['logs_count']) ?? 0;
      }

      return WaterDailySummary(
        totalMl: totalMl,
        goalMl: goalMl,
        logsCount: logsCount,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  static List<WaterLog> _parseLogList(dynamic response, String label) {
    if (response is! List) {
      throw ApiException(
        'Unexpected response format from $label endpoint.',
      );
    }

    return List<WaterLog>.unmodifiable(
      response.map((item) {
        if (item is! Map) {
          throw ApiException(
            'Unexpected item format in $label response.',
          );
        }
        return WaterLog.fromJson(Map<String, dynamic>.from(item));
      }),
    );
  }

  static String _formatLocalDate(DateTime localDate) {
    final year = localDate.year.toString().padLeft(4, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final day = localDate.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
