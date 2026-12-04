/// Immutable data models for the AIMS-Diabetes Notifications module.
///
/// Aligned with Figma `16 · Notifications` (`54:388`) and the FastAPI backend
/// notification schema (Flutter Development Guide Edition 3.0, Appendix A).
library;

/// Parses a server ISO-8601 timestamp string as UTC and converts to local time.
DateTime _parseServerTime(dynamic value) {
  if (value == null) return DateTime.now();
  final raw = value.toString().trim();
  if (raw.isEmpty) return DateTime.now();

  final hasTimezone = raw.endsWith('Z') ||
      raw.endsWith('z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
  final normalized = hasTimezone ? raw : '${raw}Z';
  return (DateTime.tryParse(normalized) ?? DateTime.now()).toLocal();
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `int`.
int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// Notification categories matching Figma `16 · Notifications` icon & tint sets.
enum NotificationCategory {
  medication,
  water,
  glucose,
  insight,
  risk;

  /// Canonical JSON key.
  String get key => name;

  /// Parses a backend/mock category string safely.
  static NotificationCategory fromJson(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return switch (normalized) {
      'medication' || 'med' || 'pill' => NotificationCategory.medication,
      'water' || 'hydration' => NotificationCategory.water,
      'glucose' || 'sugar' => NotificationCategory.glucose,
      'risk' || 'screening' => NotificationCategory.risk,
      _ => NotificationCategory.insight,
    };
  }
}

/// A single in-app notification item.
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
  });

  final int id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final rawCategory = (json['category'] ?? json['type']) as String?;
    final rawRead = json['is_read'] ?? json['read'];

    return NotificationItem(
      id: _asInt(json['id']) ?? 0,
      category: NotificationCategory.fromJson(rawCategory),
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      createdAt: _parseServerTime(json['created_at']),
      isRead: rawRead is bool ? rawRead : false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.key,
        'title': title,
        'body': body,
        'created_at': createdAt.toUtc().toIso8601String(),
        'is_read': isRead,
      };

  NotificationItem copyWith({
    int? id,
    NotificationCategory? category,
    String? title,
    String? body,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      category: category ?? this.category,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  /// Formats [createdAt] relative to [now] using the compact Figma style:
  /// `Just now`, `2m`, `3h`, `5h`, `Yesterday`, `2d`, `1w`, etc.
  String formatRelativeTime(DateTime now) {
    final localNow = now.toLocal();
    final localCreated = createdAt.toLocal();

    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final createdDay =
        DateTime(localCreated.year, localCreated.month, localCreated.day);
    final dayDiff = today.difference(createdDay).inDays;

    if (dayDiff < 0) return 'Just now';

    if (dayDiff == 0) {
      final diff = localNow.difference(localCreated);
      if (diff.isNegative || diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m';
      return '${diff.inHours}h';
    }

    if (dayDiff == 1) return 'Yesterday';
    if (dayDiff < 7) return '${dayDiff}d';
    return '${dayDiff ~/ 7}w';
  }
}
