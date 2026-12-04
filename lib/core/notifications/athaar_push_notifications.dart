// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:athaar/core/firebase/athaar_firebase.dart';
import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

enum PushBroadcastUpdateStatus {
  enabled,
  disabled,
  permissionDenied,
  unavailable,
}

/// FCM topic subscription for unauthenticated app installations.
/// No Firebase Auth identity, Firestore user profile, or device-token record
/// is created for ordinary app users.
class AthaarPushNotifications {
  AthaarPushNotifications._();

  static const String _broadcastTopic = 'athaar_admin_broadcasts';
  static bool _ready = false;
  static bool _enabled = false;
  static StreamSubscription<RemoteMessage>? _messageSubscription;

  static bool get isReady => _ready;
  static bool get isBroadcastEnabled => _enabled;

  static Future<bool> initialize() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return false;
    }
    if (_ready) return true;
    try {
      if (!await AthaarFirebase.initialize()) return false;
      try {
        await AthaarNotifications.initialize();
      } catch (_) {
        // Push reception remains available if local foreground display fails.
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );
      _messageSubscription ??= FirebaseMessaging.onMessage.listen((message) {
        final notification = message.notification;
        if (notification == null) return;
        unawaited(
          AthaarNotifications.showAdminBroadcast(
            title: notification.title ?? 'إشعار من أثَر',
            body: notification.body ?? '',
          ),
        );
      });
      _ready = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasNotificationPermission() async {
    if (!_ready && !await initialize()) return false;
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermissionAndEnableBroadcast() async {
    if (!_ready && !await initialize()) return false;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return false;
      }
      await FirebaseMessaging.instance.subscribeToTopic(_broadcastTopic);
      _enabled = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> registerIfPermissionGranted() async {
    if (!_ready && !await initialize()) return false;
    if (!await hasNotificationPermission()) return false;
    try {
      await FirebaseMessaging.instance.subscribeToTopic(_broadcastTopic);
      _enabled = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<PushBroadcastUpdateStatus> setBroadcastEnabledDetailed(
    bool enabled,
  ) async {
    if (!_ready && !await initialize()) {
      return PushBroadcastUpdateStatus.unavailable;
    }
    try {
      if (enabled) {
        // This path is reached only after the user explicitly enables the
        // switch and taps Save; startup initialization never prompts.
        final subscribed = await requestPermissionAndEnableBroadcast();
        if (subscribed) return PushBroadcastUpdateStatus.enabled;
        return await hasNotificationPermission()
            ? PushBroadcastUpdateStatus.unavailable
            : PushBroadcastUpdateStatus.permissionDenied;
      }
      await FirebaseMessaging.instance.unsubscribeFromTopic(_broadcastTopic);
      _enabled = false;
      return PushBroadcastUpdateStatus.disabled;
    } catch (_) {
      return PushBroadcastUpdateStatus.unavailable;
    }
  }

  static Future<bool> setBroadcastEnabled(bool enabled) async {
    final result = await setBroadcastEnabledDetailed(enabled);
    return result == PushBroadcastUpdateStatus.enabled ||
        result == PushBroadcastUpdateStatus.disabled;
  }

  @visibleForTesting
  static Future<void> resetForTesting() async {
    await _messageSubscription?.cancel();
    _messageSubscription = null;
    _ready = false;
    _enabled = false;
  }
}
