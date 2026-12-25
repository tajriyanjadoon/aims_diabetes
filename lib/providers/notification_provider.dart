import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/notification_model.dart';
import '../services/mock_notification_service.dart';
import '../services/notification_service.dart';

/// State management provider for the Notifications module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages loading, updating, error, newest-first notifications list,
/// Today/Earlier calendar-day grouping, and read/delete actions.
/// Defaults to [MockNotificationService] unless a custom [NotificationService]
/// is injected.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider([
    NotificationService? service,
    DateTime Function()? clock,
  ])  : _service = service ?? MockNotificationService(),
        _clock = clock;

  final NotificationService _service;
  final DateTime Function()? _clock;

  List<NotificationItem> _items = const [];
  bool _isLoading = false;
  bool _isUpdating = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  DateTime _now() => (_clock ?? DateTime.now)().toLocal();

  DateTime _todayMidnight() {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  // ── Public State Getters ──────────────────────────────────────────────────

  /// Unmodifiable list of notifications ordered newest-first.
  List<NotificationItem> get items => List<NotificationItem>.unmodifiable(_items);

  /// True while notifications are being fetched.
  bool get isLoading => _isLoading;

  /// True while a mark-read, mark-all-read, or delete mutation is in flight.
  bool get isUpdating => _isUpdating;

  /// True once [loadInitial] has completed successfully at least once.
  bool get hasLoaded => _hasLoaded;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  // ── Derived Getters ───────────────────────────────────────────────────────

  /// Number of unread notifications.
  int get unreadCount => _items.where((item) => !item.isRead).length;

  /// True when at least one notification is unread.
  bool get hasUnread => unreadCount > 0;

  /// True when there are no notifications stored.
  bool get isEmpty => _items.isEmpty;

  /// Notifications timestamped on today's local calendar day (newest-first).
  List<NotificationItem> get todayItems {
    final midnight = _todayMidnight();
    return List<NotificationItem>.unmodifiable(
      _items.where((item) => !item.createdAt.toLocal().isBefore(midnight)),
    );
  }

  /// Notifications timestamped before today's local calendar day (newest-first).
  List<NotificationItem> get earlierItems {
    final midnight = _todayMidnight();
    return List<NotificationItem>.unmodifiable(
      _items.where((item) => item.createdAt.toLocal().isBefore(midnight)),
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads notifications ordered newest-first.
  ///
  /// - Guards against duplicate concurrent loads while [isLoading] is `true`.
  /// - Skips redundant fetches once [hasLoaded] is `true` unless [refresh] is `true`.
  Future<void> loadInitial({bool refresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = List<NotificationItem>.of(
        await _service.getNotifications(),
      )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _items = fetched;
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Marks a single notification [id] as read and updates the in-memory list.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> markRead(int id) async {
    if (_isUpdating) return false;

    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.markRead(id);
      _items = _items
          .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
          .toList(growable: false);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Marks all notifications as read and updates the in-memory list.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> markAllRead() async {
    if (_isUpdating) return false;

    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.markAllRead();
      _items = _items
          .map((item) => item.isRead ? item : item.copyWith(isRead: true))
          .toList(growable: false);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Deletes a notification by [id] and removes it from the in-memory list.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> deleteNotification(int id) async {
    if (_isUpdating) return false;

    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteNotification(id);
      _items =
          _items.where((item) => item.id != id).toList(growable: false);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Resets all cached notification state (called on logout for shared-device privacy).
  void clear() {
    _items = const [];
    _isLoading = false;
    _isUpdating = false;
    _hasLoaded = false;
    _errorMessage = null;
    notifyListeners();
  }
}
