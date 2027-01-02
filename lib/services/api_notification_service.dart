import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/notification_model.dart';
import 'notification_service.dart';

/// Parsed payload returned by `GET /api/v1/notifications`.
class NotificationListPage {
  const NotificationListPage({
    required this.items,
    required this.unreadCount,
  });

  final List<NotificationItem> items;
  final int unreadCount;
}

/// Live FastAPI implementation of [NotificationService].
///
/// Communicates through the authenticated [ApiClient] against
/// `/api/v1/notifications*`:
/// - `GET /notifications?unread_only=<bool>&limit=<1-200>` returning an object
///   `{ items: [Notification], unread_count: int }`
/// - `POST /notifications/{id}/read` returning the updated `Notification`
/// - `POST /notifications/mark-all-read` returning `{ updated: int }`
/// - `DELETE /notifications/{id}` returning `204 No Content`
class ApiNotificationService implements NotificationService {
  ApiNotificationService(
    this._apiClient, {
    int defaultLimit = defaultPageLimit,
  }) : _defaultLimit = _clampLimit(defaultLimit);

  /// Default page size passed to `GET /notifications?limit=`.
  static const int defaultPageLimit = 100;
  static const int minPageLimit = 1;
  static const int maxPageLimit = 200;

  final ApiClient _apiClient;
  final int _defaultLimit;

  int? _lastUnreadCount;

  /// Server-reported `unread_count` from the most recent `GET /notifications`
  /// response, if any.
  int? get lastUnreadCount => _lastUnreadCount;

  /// Fetches notifications along with the server's `unread_count` from
  /// `GET /notifications?unread_only=<bool>&limit=<1-200>`.
  Future<NotificationListPage> fetchNotificationsPage({
    bool unreadOnly = false,
    int? limit,
  }) async {
    try {
      final effectiveLimit = _clampLimit(limit ?? _defaultLimit);
      final response = await _apiClient.get(
        '/notifications',
        queryParameters: <String, dynamic>{
          'unread_only': unreadOnly,
          'limit': effectiveLimit,
        },
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from notifications endpoint.',
        );
      }

      final json = Map<String, dynamic>.from(response);
      final rawItems = json['items'];
      if (rawItems is! List) {
        throw ApiException(
          'Unexpected items format in notifications response.',
        );
      }

      final items = rawItems.map((entry) {
        if (entry is! Map) {
          throw ApiException(
            'Unexpected item format in notifications response.',
          );
        }
        return _mapNotificationItem(entry);
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      final unreadCount = _asInt(json['unread_count']) ??
          items.where((item) => !item.isRead).length;
      _lastUnreadCount = unreadCount;

      return NotificationListPage(
        items: List<NotificationItem>.unmodifiable(items),
        unreadCount: unreadCount,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<List<NotificationItem>> getNotifications({
    bool unreadOnly = false,
    int? limit,
  }) async {
    final page = await fetchNotificationsPage(
      unreadOnly: unreadOnly,
      limit: limit,
    );
    return page.items;
  }

  @override
  Future<NotificationItem> markRead(int id) async {
    try {
      final response = await _apiClient.post('/notifications/$id/read');
      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from mark-read notification endpoint.',
        );
      }
      return _mapNotificationItem(response);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<int> markAllRead() async {
    try {
      final response = await _apiClient.post('/notifications/mark-all-read');
      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from mark-all-read notifications endpoint.',
        );
      }
      final json = Map<String, dynamic>.from(response);
      final updated = _asInt(json['updated']) ?? 0;
      _lastUnreadCount = 0;
      return updated;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> deleteNotification(int id) async {
    try {
      await _apiClient.delete('/notifications/$id');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  static NotificationItem _mapNotificationItem(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);
    return NotificationItem.fromJson(<String, dynamic>{
      'id': json['id'],
      'type': json['type']?.toString(),
      if (json['category'] != null) 'category': json['category']?.toString(),
      'title': json['title']?.toString() ?? '',
      'body': json['body']?.toString() ?? '',
      'read': json['read'],
      if (json.containsKey('is_read')) 'is_read': json['is_read'],
      'created_at': json['created_at'],
    });
  }

  static int _clampLimit(int value) {
    if (value < minPageLimit) return minPageLimit;
    if (value > maxPageLimit) return maxPageLimit;
    return value;
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
