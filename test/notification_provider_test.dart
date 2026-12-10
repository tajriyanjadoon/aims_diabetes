import 'dart:async';

import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/models/notification_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/notification_provider.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_notification_service.dart';
import 'package:aims_diabetes/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _GatedNotificationService implements NotificationService {
  _GatedNotificationService(this._delegate);

  final MockNotificationService _delegate;
  Completer<void>? loadGate;
  int getCalls = 0;

  @override
  Future<List<NotificationItem>> getNotifications() async {
    getCalls++;
    if (loadGate != null) await loadGate!.future;
    return _delegate.getNotifications();
  }

  @override
  Future<void> markRead(int id) => _delegate.markRead(id);

  @override
  Future<void> markAllRead() => _delegate.markAllRead();

  @override
  Future<void> deleteNotification(int id) => _delegate.deleteNotification(id);
}

void main() {
  DateTime localTodayAt(int hour, int minute) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  final testClockNow = localTodayAt(14, 0);

  MockNotificationService createService({
    List<NotificationItem>? initialItems,
    bool simulateError = false,
    String simulatedErrorMessage = 'Mock notification error',
  }) {
    return MockNotificationService(
      initialItems: initialItems,
      simulatedDelay: Duration.zero,
      simulateError: simulateError,
      simulatedErrorMessage: simulatedErrorMessage,
      clock: () => testClockNow,
    );
  }

  group('NotificationProvider', () {
    test(
      'loadInitial loads 5 items newest-first, sets hasLoaded, and guards concurrent calls',
      () async {
        final spy = _GatedNotificationService(createService());
        spy.loadGate = Completer<void>();

        final provider = NotificationProvider(spy, () => testClockNow);

        expect(provider.isLoading, isFalse);
        expect(provider.hasLoaded, isFalse);
        expect(provider.isEmpty, isTrue);
        expect(provider.unreadCount, 0);
        expect(provider.hasUnread, isFalse);

        final first = provider.loadInitial();
        final second = provider.loadInitial();

        expect(provider.isLoading, isTrue);
        expect(spy.getCalls, 1);

        spy.loadGate!.complete();
        await Future.wait([first, second]);

        expect(provider.isLoading, isFalse);
        expect(provider.hasLoaded, isTrue);
        expect(provider.errorMessage, isNull);
        expect(provider.items, hasLength(5));
        expect(provider.isEmpty, isFalse);
        expect(provider.unreadCount, 2);
        expect(provider.hasUnread, isTrue);

        // Newest-first ordering
        for (var i = 1; i < provider.items.length; i++) {
          expect(
            provider.items[i - 1].createdAt.isBefore(provider.items[i].createdAt),
            isFalse,
          );
        }

        // Redundant call without refresh is skipped
        await provider.loadInitial();
        expect(spy.getCalls, 1);
      },
    );

    test('todayItems and earlierItems split cleanly by local calendar day',
        () async {
      final provider = NotificationProvider(
        createService(),
        () => testClockNow,
      );
      await provider.loadInitial();

      expect(provider.todayItems, hasLength(3));
      expect(provider.earlierItems, hasLength(2));
      expect(
        provider.todayItems.map((n) => n.category).toList(),
        [
          NotificationCategory.medication,
          NotificationCategory.water,
          NotificationCategory.glucose,
        ],
      );
      expect(
        provider.earlierItems.map((n) => n.category).toList(),
        [
          NotificationCategory.insight,
          NotificationCategory.risk,
        ],
      );
    });

    test('markRead flips one item and decrements unreadCount', () async {
      final provider = NotificationProvider(
        createService(),
        () => testClockNow,
      );
      await provider.loadInitial();
      expect(provider.unreadCount, 2);

      final updatingSnapshots = <bool>[];
      provider.addListener(() => updatingSnapshots.add(provider.isUpdating));

      final ok = await provider.markRead(1);

      expect(ok, isTrue);
      expect(provider.isUpdating, isFalse);
      expect(updatingSnapshots, containsAllInOrder([true, false]));
      expect(provider.unreadCount, 1);
      expect(provider.hasUnread, isTrue);
      expect(provider.items.firstWhere((n) => n.id == 1).isRead, isTrue);
      expect(provider.items.firstWhere((n) => n.id == 2).isRead, isFalse);
    });

    test('markAllRead drives unreadCount to 0 and hasUnread to false',
        () async {
      final provider = NotificationProvider(
        createService(),
        () => testClockNow,
      );
      await provider.loadInitial();
      expect(provider.unreadCount, 2);

      final ok = await provider.markAllRead();

      expect(ok, isTrue);
      expect(provider.unreadCount, 0);
      expect(provider.hasUnread, isFalse);
      expect(provider.items.every((n) => n.isRead), isTrue);
    });

    test('deleteNotification removes item and updates counts', () async {
      final provider = NotificationProvider(
        createService(),
        () => testClockNow,
      );
      await provider.loadInitial();

      final ok = await provider.deleteNotification(2);

      expect(ok, isTrue);
      expect(provider.items, hasLength(4));
      expect(provider.items.any((n) => n.id == 2), isFalse);
      expect(provider.unreadCount, 1);
    });

    test('isEmpty is true when seeded with empty initialItems', () async {
      final provider = NotificationProvider(
        createService(initialItems: const []),
        () => testClockNow,
      );
      await provider.loadInitial();

      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.todayItems, isEmpty);
      expect(provider.earlierItems, isEmpty);
      expect(provider.unreadCount, 0);
    });

    test('error paths set errorMessage on load and mutations', () async {
      const customError = 'Notification service unreachable';
      final provider = NotificationProvider(
        createService(
          simulateError: true,
          simulatedErrorMessage: customError,
        ),
        () => testClockNow,
      );

      await provider.loadInitial();
      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, customError);

      expect(await provider.markRead(1), isFalse);
      expect(provider.isUpdating, isFalse);
      expect(provider.errorMessage, customError);

      expect(await provider.markAllRead(), isFalse);
      expect(provider.errorMessage, customError);

      expect(await provider.deleteNotification(1), isFalse);
      expect(provider.errorMessage, customError);
    });

    test('clear resets all cached state', () async {
      final provider = NotificationProvider(
        createService(),
        () => testClockNow,
      );
      await provider.loadInitial();
      expect(provider.items, hasLength(5));

      provider.clear();

      expect(provider.items, isEmpty);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.isUpdating, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.unreadCount, 0);
    });
  });

  group('performLogout integration', () {
    testWidgets('clears NotificationProvider alongside AuthProvider.logout()',
        (tester) async {
      final authProvider = AuthProvider(MockAuthService());
      await authProvider.initialize();
      final notificationProvider = NotificationProvider(
        createService(),
        () => testClockNow,
      );
      await notificationProvider.loadInitial();
      expect(notificationProvider.items, hasLength(5));

      late BuildContext capturedContext;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<NotificationProvider>.value(
              value: notificationProvider,
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      await performLogout(capturedContext);

      expect(notificationProvider.items, isEmpty);
      expect(notificationProvider.hasLoaded, isFalse);
      expect(notificationProvider.unreadCount, 0);
      expect(authProvider.isAuthenticated, isFalse);
    });
  });
}
