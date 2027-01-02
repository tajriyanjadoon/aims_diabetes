import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/theme/app_colors.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/notification_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/providers/notification_provider.dart';
import 'package:aims_diabetes/screens/dashboard/home_screen.dart';
import 'package:aims_diabetes/screens/medication/medication_screen.dart';
import 'package:aims_diabetes/screens/notifications/notifications_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:aims_diabetes/services/mock_notification_service.dart';
import 'package:aims_diabetes/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _CountingNotificationService implements NotificationService {
  _CountingNotificationService(
    this._delegate, {
    this.deleteError,
  });

  final MockNotificationService _delegate;
  final Object? deleteError;
  int getCalls = 0;
  final List<int> deletedIds = [];

  @override
  Future<List<NotificationItem>> getNotifications() {
    getCalls++;
    return _delegate.getNotifications();
  }

  @override
  Future<void> markRead(int id) => _delegate.markRead(id);

  @override
  Future<void> markAllRead() => _delegate.markAllRead();

  @override
  Future<void> deleteNotification(int id) async {
    deletedIds.add(id);
    if (deleteError != null) throw deleteError!;
    return _delegate.deleteNotification(id);
  }
}

void main() {
  DateTime localTodayAt(int hour, int minute) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  final testClockNow = localTodayAt(14, 0);

  NotificationProvider createProvider({
    List<NotificationItem>? initialItems,
    bool simulateError = false,
  }) {
    return NotificationProvider(
      MockNotificationService(
        initialItems: initialItems,
        simulatedDelay: Duration.zero,
        simulateError: simulateError,
        clock: () => testClockNow,
      ),
      () => testClockNow,
    );
  }

  Widget wrapWithNotifications(
    NotificationProvider provider,
    Widget child, {
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return ChangeNotifierProvider<NotificationProvider>.value(
      value: provider,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: child,
      ),
    );
  }

  group('NotificationsScreen', () {
    testWidgets(
      'renders TODAY and EARLIER sections with distinct unread vs read styling',
      (tester) async {
        final provider = createProvider();

        await tester.pumpWidget(
          wrapWithNotifications(provider, const NotificationsScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Notifications'), findsOneWidget);
        expect(find.byKey(const Key('notifications_section_today')), findsOneWidget);
        expect(
          find.byKey(const Key('notifications_section_earlier')),
          findsOneWidget,
        );

        expect(find.text('Medication reminder'), findsOneWidget);
        expect(find.text('Hydration reminder'), findsOneWidget);
        expect(find.text('Reading logged'), findsOneWidget);
        expect(find.text('Weekly insight ready'), findsOneWidget);
        expect(find.text('Risk test due'), findsOneWidget);

        // Unread items (id 1 & 2) have trailing dots and bgPrimarySubtle fill.
        expect(find.byKey(const Key('notification_unread_dot_1')), findsOneWidget);
        expect(find.byKey(const Key('notification_unread_dot_2')), findsOneWidget);
        expect(find.byKey(const Key('notification_unread_dot_3')), findsNothing);

        final unreadMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(const Key('notification_tile_1')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(unreadMaterial.color, AppThemeColors.light.bgPrimarySubtle);

        final readMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(const Key('notification_tile_3')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(readMaterial.color, AppThemeColors.light.bgSurface);
      },
    );

    testWidgets(
      '"Mark all" marks every item read, removes dots, and disables itself',
      (tester) async {
        final provider = createProvider();

        await tester.pumpWidget(
          wrapWithNotifications(provider, const NotificationsScreen()),
        );
        await tester.pumpAndSettle();

        expect(provider.unreadCount, 2);

        await tester.tap(find.byKey(const Key('notifications_mark_all_button')));
        await tester.pumpAndSettle();

        expect(provider.unreadCount, 0);
        expect(find.byKey(const Key('notification_unread_dot_1')), findsNothing);
        expect(find.byKey(const Key('notification_unread_dot_2')), findsNothing);

        final markAllInkWell = tester.widget<InkWell>(
          find.byKey(const Key('notifications_mark_all_button')),
        );
        expect(markAllInkWell.onTap, isNull);
      },
    );

    testWidgets(
      'tapping unread medication item marks it read and navigates to MedicationScreen',
      (tester) async {
        final notificationProvider = createProvider();
        final medicationProvider = MedicationProvider(
          MockMedicationService(
            simulatedDelay: Duration.zero,
            clock: () => testClockNow,
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<NotificationProvider>.value(
                value: notificationProvider,
              ),
              ChangeNotifierProvider<MedicationProvider>.value(
                value: medicationProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const NotificationsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          notificationProvider.items.firstWhere((n) => n.id == 1).isRead,
          isFalse,
        );

        await tester.tap(find.byKey(const Key('notification_tile_1')));
        await tester.pumpAndSettle();

        expect(
          notificationProvider.items.firstWhere((n) => n.id == 1).isRead,
          isTrue,
        );
        expect(find.byType(MedicationScreen), findsOneWidget);
      },
    );

    testWidgets('empty state renders "No notifications yet"', (tester) async {
      final provider = createProvider(initialItems: const []);

      await tester.pumpWidget(
        wrapWithNotifications(provider, const NotificationsScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('No notifications yet'), findsOneWidget);
      expect(find.byKey(const Key('notifications_section_today')), findsNothing);
      expect(
        find.byKey(const Key('notifications_section_earlier')),
        findsNothing,
      );
    });

    testWidgets('pull-to-refresh triggers loadInitial(refresh: true)',
        (tester) async {
      final spy = _CountingNotificationService(
        MockNotificationService(
          simulatedDelay: Duration.zero,
          clock: () => testClockNow,
        ),
      );
      final provider = NotificationProvider(spy, () => testClockNow);

      await tester.pumpWidget(
        wrapWithNotifications(provider, const NotificationsScreen()),
      );
      await tester.pumpAndSettle();
      expect(spy.getCalls, 1);

      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();

      expect(spy.getCalls, 2);
    });

    testWidgets(
      'renders gracefully without NotificationProvider (ProviderNotFoundException guard)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const NotificationsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('No notifications yet'), findsOneWidget);
      },
    );

    testWidgets(
      'delete button opens confirmation dialog, cancels cleanly, and deletes notification with correct id on confirm',
      (tester) async {
        final spy = _CountingNotificationService(
          MockNotificationService(
            simulatedDelay: Duration.zero,
            clock: () => testClockNow,
          ),
        );
        final provider = NotificationProvider(spy, () => testClockNow);

        await tester.pumpWidget(
          wrapWithNotifications(provider, const NotificationsScreen()),
        );
        await tester.pumpAndSettle();

        expect(provider.items, hasLength(5));
        expect(provider.unreadCount, 2);
        expect(
          find.byKey(const Key('notification_delete_button_1')),
          findsOneWidget,
        );

        // Tap delete -> Cancel does not remove the notification.
        await tester.tap(find.byKey(const Key('notification_delete_button_1')));
        await tester.pumpAndSettle();
        expect(find.text('Delete notification?'), findsOneWidget);
        expect(find.text("This can't be undone."), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('notification_cancel_delete_button')),
        );
        await tester.pumpAndSettle();

        expect(spy.deletedIds, isEmpty);
        expect(provider.items, hasLength(5));

        // Confirm delete -> calls deleteNotification(1) and updates list & unreadCount.
        await tester.tap(find.byKey(const Key('notification_delete_button_1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('notification_confirm_delete_button')),
        );
        await tester.pumpAndSettle();

        expect(spy.deletedIds, [1]);
        expect(provider.items, hasLength(4));
        expect(provider.unreadCount, 1);
        expect(find.byKey(const Key('notification_tile_1')), findsNothing);
      },
    );

    testWidgets(
      'delete failure shows floating SnackBar and keeps notification in list',
      (tester) async {
        final spy = _CountingNotificationService(
          MockNotificationService(
            simulatedDelay: Duration.zero,
            clock: () => testClockNow,
          ),
          deleteError: ApiException(
            'Could not delete notification',
            statusCode: 500,
          ),
        );
        final provider = NotificationProvider(spy, () => testClockNow);

        await tester.pumpWidget(
          wrapWithNotifications(provider, const NotificationsScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('notification_delete_button_2')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('notification_confirm_delete_button')),
        );
        await tester.pumpAndSettle();

        expect(spy.deletedIds, [2]);
        expect(find.text('Could not delete notification'), findsOneWidget);
        expect(provider.items, hasLength(5));
      },
    );
  });

  group('Home bell & unread badge integration', () {
    testWidgets(
      'Home bell opens NotificationsScreen and unread badge syncs live after Mark all',
      (tester) async {
        final authProvider = AuthProvider(MockAuthService());
        await authProvider.initialize();
        final dashboardProvider = DashboardProvider(
          MockDashboardService(simulatedDelay: Duration.zero),
        );
        final notificationProvider = createProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<DashboardProvider>.value(
                value: dashboardProvider,
              ),
              ChangeNotifierProvider<NotificationProvider>.value(
                value: notificationProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: HomeScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Unread badge is visible while unreadCount == 2.
        expect(find.byKey(const Key('home_header_bell_button')), findsOneWidget);
        expect(find.byKey(const Key('home_header_unread_badge')), findsOneWidget);

        // Tapping bell pushes NotificationsScreen.
        await tester.tap(find.byKey(const Key('home_header_bell_button')));
        await tester.pumpAndSettle();

        expect(find.byType(NotificationsScreen), findsOneWidget);

        // Tap "Mark all" then go back to Home.
        await tester.tap(find.byKey(const Key('notifications_mark_all_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('notifications_back_button')));
        await tester.pumpAndSettle();

        // Badge disappears once unreadCount == 0.
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byKey(const Key('home_header_unread_badge')), findsNothing);
      },
    );
  });
}
