import 'package:athaar/core/notifications/notification_admin_access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shows admin notification entry to administrators', () {
    expect(canManageNotificationUi({'roles': ['admin']}), isTrue);
  });

  test('shows admin notification entry to notification managers', () {
    expect(
      canManageNotificationUi({'roles': ['notification_manager']}),
      isTrue,
    );
  });

  test('hides admin notification entry from ordinary users', () {
    expect(canManageNotificationUi({'roles': <String>[]}), isFalse);
    expect(canManageNotificationUi(null), isFalse);
    expect(canManageNotificationUi({'roles': 'admin'}), isFalse);
  });
}
