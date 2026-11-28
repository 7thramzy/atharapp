// FCM registration tokens are required by the Admin SDK multicast sender.
// The newer Firebase Installation ID is not accepted by that send API yet.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Optional remote announcements. Device tokens are registered only after opt-in.
class AthaarPushNotifications {
  AthaarPushNotifications._();
  static bool _ready = false;
  static bool _enabled = false;
  static bool _listening = false;
  static StreamSubscription<String>? _tokenSubscription;
  static FirebaseFunctions get _functions =>
      FirebaseFunctions.instanceFor(region: 'us-central1');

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
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      try {
        await AthaarNotifications.initialize();
      } catch (_) {
        /* FCM remains usable without local foreground rendering. */
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );
      if (!_listening) {
        FirebaseMessaging.onMessage.listen((message) {
          final notification = message.notification;
          if (notification == null) return;
          unawaited(
            AthaarNotifications.showAdminBroadcast(
              title: notification.title ?? 'إشعار من أثَر',
              body: notification.body ?? '',
            ),
          );
        });
        _listening = true;
      }
      _ready = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setBroadcastEnabled(bool enabled) async {
    if (!_ready && !await initialize()) return false;
    try {
      final messaging = FirebaseMessaging.instance;
      if (!enabled) {
        await _functions.httpsCallable('setPushPreference').call<void>({
          'enabled': false,
        });
        await messaging.unsubscribeFromTopic('athaar_all');
        _enabled = false;
        await _tokenSubscription?.cancel();
        _tokenSubscription = null;
        return true;
      }
      if (FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized) {
        return false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        String? apnsToken;
        for (var attempt = 0; attempt < 20; attempt++) {
          apnsToken = await messaging.getAPNSToken();
          if (apnsToken != null) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        if (apnsToken == null) {
          return false;
        }
      }
      await _functions.httpsCallable('setPushPreference').call<void>({
        'enabled': true,
      });
      final token = await messaging.getToken();
      if (token == null || token.isEmpty) {
        return false;
      }
      await _registerToken(token);
      _enabled = true;
      await _tokenSubscription?.cancel();
      _tokenSubscription = messaging.onTokenRefresh.listen((nextToken) {
        if (_enabled) unawaited(_registerToken(nextToken));
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _registerToken(String token) async {
    await _functions.httpsCallable('registerPushDevice').call<void>({
      'token': token,
      'platform': defaultTargetPlatform.name,
    });
  }
}
