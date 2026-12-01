/// Client-side visibility helper only. Firestore rules remain authoritative.
bool canManageNotificationUi(Map<String, dynamic>? claims) {
  final roles = claims?['roles'];
  return roles is List &&
      (roles.contains('admin') || roles.contains('notification_manager'));
}
