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

/// Detailed outcome for toggling remote admin broadcasts.
enum PushBroadcastUpdateStatus {
  enabled,
  disabled,
  permissionDenied,
  unavailable,
}

/// Abstract backend operations for push registration, enabling unit tests
/// without live Firebase services.
@visibleForTesting
abstract class PushRegistrationBackend {
  Future<void> setPreference({required String uid, required bool enabled});
  Future<void> upsertDevice({
    required String docId,
    required String token,
    required String uid,
    required String platform,
  });
  Future<void> disableDevice({required String docId});
  Future<void> disableAllDevicesForUser({required String uid});
}

class _FirestorePushBackend implements PushRegistrationBackend {
  const _FirestorePushBackend();

  @override
  Future<void> setPreference({
    required String uid,
    required bool enabled,
  }) async {
    await FirebaseFirestore.instance
        .collection('pushPreferences')
        .doc(uid)
        .set({
          'enabled': enabled,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  @override
  Future<void> upsertDevice({
    required String docId,
    required String token,
    required String uid,
    required String platform,
  }) async {
    await FirebaseFirestore.instance.collection('pushDevices').doc(docId).set({
      'token': token,
      'userUid': uid,
      'enabled': true,
      'platform': platform,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> disableDevice({required String docId}) async {
    await FirebaseFirestore.instance.collection('pushDevices').doc(docId).update(
      {
        'enabled': false,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  @override
  Future<void> disableAllDevicesForUser({required String uid}) async {
    final devices = await FirebaseFirestore.instance
        .collection('pushDevices')
        .where('userUid', isEqualTo: uid)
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
}

/// Remote announcements are enabled after the user accepts the OS permission
/// prompt on first launch. Users can still opt out from notification settings.
class AthaarPushNotifications {
  AthaarPushNotifications._();

  static bool _ready = false;
  static bool _enabled = false;
  static bool _listening = false;
  static bool _authListening = false;
  static bool _registering = false;
  static String? _lastRegisteredUid;
  static String? _lastRegisteredToken;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<User?>? _authSubscription;
  static PushRegistrationBackend _backend = const _FirestorePushBackend();

  static bool get isReady => _ready;
  static bool get isBroadcastEnabled => _enabled;

  /// Deterministic document ID scoped to both [userUid] and [token] so
  /// reinstalls or user switches never collide on Firestore ownership rules.
  static String deviceDocumentId({
    required String userUid,
    required String token,
  }) => sha256.convert(utf8.encode('$userUid:$token')).toString();

  @visibleForTesting
  static void setBackendForTesting(PushRegistrationBackend? backend) {
    _backend = backend ?? const _FirestorePushBackend();
  }

  @visibleForTesting
  static Future<void> resetForTesting() async {
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;
    await _authSubscription?.cancel();
    _authSubscription = null;
    _ready = false;
    _enabled = false;
    _listening = false;
    _authListening = false;
    _registering = false;
    _lastRegisteredUid = null;
    _lastRegisteredToken = null;
    _backend = const _FirestorePushBackend();
  }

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
      if (!_authListening) {
        _authSubscription = FirebaseAuth.instance.authStateChanges().listen((
          user,
        ) {
          unawaited(handleAuthChange(user?.uid));
        });
        _authListening = true;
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
    if (_registering) {
      return _enabled;
    }
    _registering = true;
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
      await _backend.setPreference(uid: uid, enabled: true);

      final token = await messaging.getToken();
      if (token == null || token.isEmpty) {
        return false;
      }
      await registerTokenForUid(uid: uid, token: token);
      _enabled = true;
      await _listenForTokenRefresh(messaging);
      return true;
    } catch (_) {
      return false;
    } finally {
      _registering = false;
    }
  }

  /// Disables the current device registration before signing out while the
  /// user is still authenticated to satisfy Firestore ownership rules.
  static Future<void> prepareForSignOut() async {
    final uid = _lastRegisteredUid;
    final token = _lastRegisteredToken;
    _lastRegisteredUid = null;
    _lastRegisteredToken = null;
    _enabled = false;
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;
    if (uid != null && token != null) {
      try {
        await _backend.disableDevice(
          docId: deviceDocumentId(userUid: uid, token: token),
        );
      } catch (_) {
        // Best-effort cleanup; invalid/stale tokens are pruned by the worker.
      }
    }
  }

  /// Handles Firebase Auth sign-out or user switch.
  static Future<void> handleAuthChange(String? nextUid) async {
    if (nextUid == null) {
      _lastRegisteredUid = null;
      _lastRegisteredToken = null;
      _enabled = false;
      await _tokenSubscription?.cancel();
      _tokenSubscription = null;
      return;
    }
    if (nextUid == _lastRegisteredUid || _registering) {
      return;
    }
    _lastRegisteredToken = null;
    if (_enabled) {
      await registerIfPermissionGranted();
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
        // Permission was requested during first launch. A later settings
        // change must never trigger another OS prompt after a denial.
        if (!await hasNotificationPermission()) {
          return PushBroadcastUpdateStatus.permissionDenied;
        }
        final registered = await _registerAuthorizedInstallation();
        return registered
            ? PushBroadcastUpdateStatus.enabled
            : PushBroadcastUpdateStatus.unavailable;
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _backend.setPreference(uid: user.uid, enabled: false);
        await _backend.disableAllDevicesForUser(uid: user.uid);
      }
      _enabled = false;
      _lastRegisteredToken = null;
      await _tokenSubscription?.cancel();
      _tokenSubscription = null;
      return PushBroadcastUpdateStatus.disabled;
    } catch (_) {
      return PushBroadcastUpdateStatus.unavailable;
    }
  }

  static Future<bool> setBroadcastEnabled(bool enabled) async {
    final status = await setBroadcastEnabledDetailed(enabled);
    return status == PushBroadcastUpdateStatus.enabled ||
        status == PushBroadcastUpdateStatus.disabled;
  }

  static Future<void> _listenForTokenRefresh(
    FirebaseMessaging messaging,
  ) async {
    await _tokenSubscription?.cancel();
    _tokenSubscription = messaging.onTokenRefresh.listen((nextToken) {
      if (_enabled) {
        unawaited(handleTokenRefresh(nextToken));
      }
    });
  }

  @visibleForTesting
  static Future<void> handleTokenRefresh(
    String nextToken, {
    String? uidOverride,
  }) async {
    if (!_enabled || nextToken.isEmpty) {
      return;
    }
    try {
      final uid = uidOverride ?? FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        return;
      }
      await registerTokenForUid(uid: uid, token: nextToken);
    } catch (_) {
      // Never propagate unhandled async errors or log tokens on refresh failure.
    }
  }

  @visibleForTesting
  static Future<void> registerTokenForUid({
    required String uid,
    required String token,
  }) async {
    if (token.isEmpty) {
      return;
    }
    if (_lastRegisteredUid == uid && _lastRegisteredToken == token) {
      return;
    }
    final previousUid = _lastRegisteredUid;
    final previousToken = _lastRegisteredToken;
    final docId = deviceDocumentId(userUid: uid, token: token);
    await _backend.upsertDevice(
      docId: docId,
      token: token,
      uid: uid,
      platform: _normalizedPlatform(),
    );
    _lastRegisteredUid = uid;
    _lastRegisteredToken = token;

    if (previousUid == uid &&
        previousToken != null &&
        previousToken != token) {
      try {
        await _backend.disableDevice(
          docId: deviceDocumentId(userUid: uid, token: previousToken),
        );
      } catch (_) {
        // Best-effort cleanup of rotated token.
      }
    }
  }

  static String _normalizedPlatform() {
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'iOS';
    return 'unknown';
  }
}
