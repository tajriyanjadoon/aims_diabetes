import '../models/notification_model.dart';

/// Abstract service contract for in-app notification operations.
///
/// Providers depend on this interface so the app runs offline with
/// `MockNotificationService` today and can swap to a live FastAPI
/// implementation later without changing providers or screens.
abstract class NotificationService {
  /// Fetches notifications ordered newest-first.
  Future<List<NotificationItem>> getNotifications();

  /// Marks a single notification [id] as read.
  Future<void> markRead(int id);

  /// Marks every notification as read.
  Future<void> markAllRead();

  /// Deletes a notification by [id].
  Future<void> deleteNotification(int id);
}
