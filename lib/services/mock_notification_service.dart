import '../core/dummy_data/dummy_notifications.dart';
import '../core/network/api_exception.dart';
import '../models/notification_model.dart';
import 'notification_service.dart';

/// Offline in-memory implementation of [NotificationService] for local
/// development and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Seeds from [dummyNotificationsJson] relative to [clock] (default
///   `DateTime.now`), unless [initialItems] is explicitly provided (e.g.
///   `const []` to test empty states).
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading skeletons and error states.
class MockNotificationService implements NotificationService {
  MockNotificationService({
    List<NotificationItem>? initialItems,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load notifications. Please try again.',
    DateTime Function()? clock,
  }) : _store = initialItems != null
            ? List<NotificationItem>.of(initialItems)
            : dummyNotificationsJson(now: (clock ?? DateTime.now)().toLocal())
                .map(NotificationItem.fromJson)
                .toList();

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final List<NotificationItem> _store;

  Future<void> _delayAndCheckError() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }
  }

  @override
  Future<List<NotificationItem>> getNotifications() async {
    await _delayAndCheckError();
    final sorted = List<NotificationItem>.of(_store)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<NotificationItem>.unmodifiable(sorted);
  }

  @override
  Future<void> markRead(int id) async {
    await _delayAndCheckError();
    final index = _store.indexWhere((item) => item.id == id);
    if (index == -1) return;
    _store[index] = _store[index].copyWith(isRead: true);
  }

  @override
  Future<void> markAllRead() async {
    await _delayAndCheckError();
    for (var i = 0; i < _store.length; i++) {
      if (!_store[i].isRead) {
        _store[i] = _store[i].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> deleteNotification(int id) async {
    await _delayAndCheckError();
    _store.removeWhere((item) => item.id == id);
  }
}
