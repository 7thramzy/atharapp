import 'package:athaar/core/notifications/notification_admin_access.dart';
import 'package:athaar/features/settings/presentation/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('shows admin notification entry to administrators', () {
    expect(
      canManageNotificationUi({
        'roles': ['admin'],
      }),
      isTrue,
    );
  });

  test('shows admin notification entry to notification managers', () {
    expect(
      canManageNotificationUi({
        'roles': ['notification_manager'],
      }),
      isTrue,
    );
  });

  test('hides admin notification entry from ordinary users', () {
    expect(canManageNotificationUi({'roles': <String>[]}), isFalse);
    expect(canManageNotificationUi(null), isFalse);
    expect(canManageNotificationUi({'roles': 'admin'}), isFalse);
  });

  test('handles edge-case claim shapes safely', () {
    expect(canManageNotificationUi(<String, dynamic>{}), isFalse);
    expect(canManageNotificationUi({'roles': 123}), isFalse);
    expect(
      canManageNotificationUi({
        'roles': {'admin': true},
      }),
      isFalse,
    );
    expect(
      canManageNotificationUi({
        'roles': <String>['reader', 'moderator'],
      }),
      isFalse,
    );
    expect(
      canManageNotificationUi({
        'roles': <String>['reader', 'notification_manager'],
      }),
      isTrue,
    );
    expect(
      canManageNotificationUi({
        'roles': <String>['reader', 'admin'],
      }),
      isTrue,
    );
  });

  testWidgets(
    'SettingsScreen hides admin notifications entry when unauthenticated',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: SettingsScreen())),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('الإشعارات والتذكيرات'),
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();

      expect(find.text('الإشعارات والتذكيرات'), findsOneWidget);
      expect(find.text('إدارة إشعارات أثَر'), findsNothing);
    },
  );
}
