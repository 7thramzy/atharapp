// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';

import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Remote announcements are enabled after the user accepts the OS permission
/// prompt on first launch. Users can still opt out from notification settings.
class AthaarPushNotifications {
  AthaarPushNotifications._();

  static bool _ready = false;
  static bool _enabled = false;
  static bool _listening = false;
  static StreamSubscription<String>? _tokenSubscription;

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
    if (_ready) {
      return true;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      try {
        await AthaarNotifications.initialize();
      } catch (_) {
        // FCM remains usable without local foreground rendering.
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
          if (notification == null) {
            return;
          }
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

  static Future<bool> hasNotificationPermission() async {
    if (!_ready && !await initialize()) {
      return false;
    }
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  /// Requests OS permission and registers this installation for admin
  /// announcements when permission is granted.
  static Future<bool> requestPermissionAndEnableBroadcast() async {
    if (!_ready && !await initialize()) {
      return false;
    }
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
      return await _registerAuthorizedInstallation();
    } catch (_) {
      return false;
    }
  }

  /// Re-registers silently on later launches; never opens the OS permission UI.
  static Future<bool> registerIfPermissionGranted() async {
    if (!_ready && !await initialize()) {
      return false;
    }
    if (!await hasNotificationPermission()) {
      return false;
    }
    return _registerAuthorizedInstallation();
  }

  static Future<bool> _registerAuthorizedInstallation() async {
    try {
      final messaging = FirebaseMessaging.instance;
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

      if (FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await FirebaseFirestore.instance
          .collection('pushPreferences')
          .doc(uid)
          .set({'enabled': true, 'updatedAt': FieldValue.serverTimestamp()});

      final token = await messaging.getToken();
      if (token == null || token.isEmpty) {
        return false;
      }
      await _registerToken(token);
      _enabled = true;
      await _listenForTokenRefresh(messaging);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setBroadcastEnabled(bool enabled) async {
    if (!_ready && !await initialize()) {
      return false;
    }
    try {
      if (enabled) {
        // Permission was requested during first launch. A later settings
        // change must never trigger another OS prompt after a denial.
        return await registerIfPermissionGranted();
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('pushPreferences')
            .doc(user.uid)
            .set({
              'enabled': false,
              'updatedAt': FieldValue.serverTimestamp(),
            });
        final devices = await FirebaseFirestore.instance
            .collection('pushDevices')
            .where('userUid', isEqualTo: user.uid)
            .get();
        for (var offset = 0; offset < devices.docs.length; offset += 450) {
          final batch = FirebaseFirestore.instance.batch();
          for (final device in devices.docs.skip(offset).take(450)) {
            batch.update(device.reference, {
              'enabled': false,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit();
        }
      }
      _enabled = false;
      await _tokenSubscription?.cancel();
      _tokenSubscription = null;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _listenForTokenRefresh(
    FirebaseMessaging messaging,
  ) async {
    await _tokenSubscription?.cancel();
    _tokenSubscription = messaging.onTokenRefresh.listen((nextToken) {
      if (_enabled) {
        unawaited(_registerToken(nextToken));
      }
    });
  }

  static Future<void> _registerToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Push registration requires an authenticated user.');
    }
    final tokenId = sha256.convert(utf8.encode(token)).toString();
    await FirebaseFirestore.instance.collection('pushDevices').doc(tokenId).set(
      {
        'token': token,
        'userUid': user.uid,
        'enabled': true,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}
