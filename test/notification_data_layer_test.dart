import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/notification_model.dart';
import 'package:aims_diabetes/services/mock_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime localTodayAt(int hour, int minute) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  group('NotificationItem model', () {
    test('round-trips JSON, normalizes UTC without Z, and supports copyWith',
        () {
      final created = localTodayAt(14, 0).subtract(const Duration(minutes: 2));
      final item = NotificationItem(
        id: 10,
        category: NotificationCategory.medication,
        title: 'Medication reminder',
        body: 'Time for your evening Metformin 500 mg',
        createdAt: created,
        isRead: false,
      );

      final roundTripped = NotificationItem.fromJson(item.toJson());
      expect(roundTripped.id, 10);
      expect(roundTripped.category, NotificationCategory.medication);
      expect(roundTripped.title, item.title);
      expect(roundTripped.body, item.body);
      expect(roundTripped.isRead, isFalse);
      expect(
        roundTripped.createdAt.toUtc().difference(created.toUtc()).abs(),
        lessThan(const Duration(seconds: 1)),
      );

      // UTC string without trailing Z is normalized cleanly.
      final noZUtc = created.toUtc().toIso8601String().replaceAll('Z', '');
      final parsedNoZ = NotificationItem.fromJson({
        ...item.toJson(),
        'created_at': noZUtc,
      });
      expect(
        parsedNoZ.createdAt.toUtc().difference(created.toUtc()).abs(),
        lessThan(const Duration(seconds: 1)),
      );

      final markedRead = item.copyWith(isRead: true);
      expect(markedRead.id, item.id);
      expect(markedRead.isRead, isTrue);
      expect(markedRead.title, item.title);
    });

    test('formatRelativeTime formats minutes, hours, Yesterday, and days', () {
      final ref = localTodayAt(15, 30);

      NotificationItem at(DateTime dt) => NotificationItem(
            id: 1,
            category: NotificationCategory.glucose,
            title: 'Test',
            body: 'Body',
            createdAt: dt,
          );

      expect(
        at(ref.subtract(const Duration(seconds: 20))).formatRelativeTime(ref),
        'Just now',
      );
      expect(
        at(ref.subtract(const Duration(minutes: 2))).formatRelativeTime(ref),
        '2m',
      );
      expect(
        at(ref.subtract(const Duration(hours: 3))).formatRelativeTime(ref),
        '3h',
      );
      expect(
        at(ref.subtract(const Duration(hours: 5))).formatRelativeTime(ref),
        '5h',
      );
      expect(
        at(DateTime(ref.year, ref.month, ref.day - 1, 14, 0))
            .formatRelativeTime(ref),
        'Yesterday',
      );
      expect(
        at(DateTime(ref.year, ref.month, ref.day - 2, 10, 0))
            .formatRelativeTime(ref),
        '2d',
      );
    });
  });

  group('MockNotificationService', () {
    test('seeds 5 Figma items relative to now (newest-first, never future, never fixed date)',
        () async {
      final afternoonClock = localTodayAt(14, 0);
      final shiftedClock = afternoonClock.subtract(const Duration(days: 10));

      final serviceA = MockNotificationService(
        simulatedDelay: Duration.zero,
        clock: () => afternoonClock,
      );
      final serviceB = MockNotificationService(
        simulatedDelay: Duration.zero,
        clock: () => shiftedClock,
      );

      final itemsA = await serviceA.getNotifications();
      final itemsB = await serviceB.getNotifications();

      expect(itemsA, hasLength(5));
      expect(
        itemsA.map((n) => n.category).toList(),
        [
          NotificationCategory.medication,
          NotificationCategory.water,
          NotificationCategory.glucose,
          NotificationCategory.insight,
          NotificationCategory.risk,
        ],
      );
      expect(
        itemsA.map((n) => n.formatRelativeTime(afternoonClock)).toList(),
        ['2m', '3h', '5h', 'Yesterday', '2d'],
      );
      expect(itemsA.where((n) => !n.isRead), hasLength(2));

      // Verify newest-first ordering and no future timestamps.
      for (var i = 0; i < itemsA.length; i++) {
        expect(itemsA[i].createdAt.isAfter(afternoonClock), isFalse);
        if (i > 0) {
          expect(
            itemsA[i - 1].createdAt.isBefore(itemsA[i].createdAt),
            isFalse,
          );
        }
      }

      // Different clocks yield different timestamps (never fixed calendar dates).
      expect(itemsA.first.createdAt, isNot(equals(itemsB.first.createdAt)));
    });

    test('midnight clamp keeps today items on today and <= now during early morning',
        () async {
      for (final earlyClock in [localTodayAt(0, 0), localTodayAt(0, 20)]) {
        final service = MockNotificationService(
          simulatedDelay: Duration.zero,
          clock: () => earlyClock,
        );
        final items = await service.getNotifications();
        final todayMidnight =
            DateTime(earlyClock.year, earlyClock.month, earlyClock.day);

        // First 3 items are TODAY's items: must stay >= todayMidnight and <= earlyClock.
        for (final todayItem in items.take(3)) {
          final localCreated = todayItem.createdAt.toLocal();
          expect(localCreated.isBefore(todayMidnight), isFalse);
          expect(localCreated.isAfter(earlyClock), isFalse);
        }

        // Last 2 items are EARLIER items: strictly before todayMidnight.
        for (final earlierItem in items.skip(3)) {
          expect(
            earlierItem.createdAt.toLocal().isBefore(todayMidnight),
            isTrue,
          );
        }
      }
    });

    test('markRead flips single item isRead without altering others', () async {
      final service = MockNotificationService(
        simulatedDelay: Duration.zero,
        clock: () => localTodayAt(14, 0),
      );

      await service.markRead(1);
      final items = await service.getNotifications();

      expect(items.firstWhere((n) => n.id == 1).isRead, isTrue);
      expect(items.firstWhere((n) => n.id == 2).isRead, isFalse);
    });

    test('markAllRead marks every unread notification as read', () async {
      final service = MockNotificationService(
        simulatedDelay: Duration.zero,
        clock: () => localTodayAt(14, 0),
      );

      await service.markAllRead();
      final items = await service.getNotifications();

      expect(items.every((n) => n.isRead), isTrue);
    });

    test('deleteNotification removes the target item and supports empty initialItems',
        () async {
      final service = MockNotificationService(
        simulatedDelay: Duration.zero,
        clock: () => localTodayAt(14, 0),
      );

      await service.deleteNotification(2);
      final items = await service.getNotifications();

      expect(items, hasLength(4));
      expect(items.any((n) => n.id == 2), isFalse);

      final emptyService = MockNotificationService(
        initialItems: const [],
        simulatedDelay: Duration.zero,
      );
      expect(await emptyService.getNotifications(), isEmpty);
    });

    test('simulateError throws ApiException with custom message across all operations',
        () async {
      const customMessage = 'Simulated notification service failure';
      final service = MockNotificationService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: customMessage,
        clock: () => localTodayAt(14, 0),
      );

      final matcher = throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', customMessage)
            .having((e) => e.statusCode, 'statusCode', 500),
      );

      await expectLater(service.getNotifications(), matcher);
      await expectLater(service.markRead(1), matcher);
      await expectLater(service.markAllRead(), matcher);
      await expectLater(service.deleteNotification(1), matcher);
    });
  });
}
