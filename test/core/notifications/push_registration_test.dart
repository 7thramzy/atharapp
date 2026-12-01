import 'package:athaar/core/notifications/athaar_push_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePushBackend implements PushRegistrationBackend {
  final List<({String docId, String token, String uid, String platform})>
  upsertedDevices = [];
  final List<String> disabledDocIds = [];
  final List<String> disabledUserUids = [];
  final List<({String uid, bool enabled})> preferences = [];

  bool throwOnDisableDevice = false;
  bool throwOnUpsertDevice = false;

  @override
  Future<void> disableAllDevicesForUser({required String uid}) async {
    disabledUserUids.add(uid);
  }

  @override
  Future<void> disableDevice({required String docId}) async {
    if (throwOnDisableDevice) {
      throw StateError('Simulated disable failure');
    }
    disabledDocIds.add(docId);
  }

  @override
  Future<void> setPreference({
    required String uid,
    required bool enabled,
  }) async {
    preferences.add((uid: uid, enabled: enabled));
  }

  @override
  Future<void> upsertDevice({
    required String docId,
    required String token,
    required String uid,
    required String platform,
  }) async {
    if (throwOnUpsertDevice) {
      throw StateError('Simulated network failure');
    }
    upsertedDevices.add((
      docId: docId,
      token: token,
      uid: uid,
      platform: platform,
    ));
  }
}

void main() {
  late _FakePushBackend backend;

  setUp(() async {
    await AthaarPushNotifications.resetForTesting();
    backend = _FakePushBackend();
    AthaarPushNotifications.setBackendForTesting(backend);
  });

  tearDown(() async {
    await AthaarPushNotifications.resetForTesting();
  });

  test('deviceDocumentId scopes uniquely per (uid, token) as SHA-256', () {
    final docA1 = AthaarPushNotifications.deviceDocumentId(
      userUid: 'user-a',
      token: 'fcm-token-1',
    );
    final docA1Repeat = AthaarPushNotifications.deviceDocumentId(
      userUid: 'user-a',
      token: 'fcm-token-1',
    );
    final docB1 = AthaarPushNotifications.deviceDocumentId(
      userUid: 'user-b',
      token: 'fcm-token-1',
    );
    final docA2 = AthaarPushNotifications.deviceDocumentId(
      userUid: 'user-a',
      token: 'fcm-token-2',
    );

    expect(docA1, hasLength(64));
    expect(docA1, docA1Repeat);
    expect(docA1, isNot(docB1));
    expect(docA1, isNot(docA2));
  });

  test(
    'registerTokenForUid registers and deduplicates identical (uid, token)',
    () async {
      await AthaarPushNotifications.registerTokenForUid(
        uid: 'user-1',
        token: 'token-1',
      );
      await AthaarPushNotifications.registerTokenForUid(
        uid: 'user-1',
        token: 'token-1',
      );

      expect(backend.upsertedDevices, hasLength(1));
      expect(backend.upsertedDevices.single.uid, 'user-1');
      expect(backend.upsertedDevices.single.token, 'token-1');
      expect(
        backend.upsertedDevices.single.docId,
        AthaarPushNotifications.deviceDocumentId(
          userUid: 'user-1',
          token: 'token-1',
        ),
      );
      expect(backend.disabledDocIds, isEmpty);
    },
  );

  test('registerTokenForUid disables previous token on rotation and ignores cleanup errors', () async {
    await AthaarPushNotifications.registerTokenForUid(
      uid: 'user-1',
      token: 'token-old',
    );
    await AthaarPushNotifications.registerTokenForUid(
      uid: 'user-1',
      token: 'token-new',
    );

    expect(backend.upsertedDevices, hasLength(2));
    expect(backend.disabledDocIds, [
      AthaarPushNotifications.deviceDocumentId(
        userUid: 'user-1',
        token: 'token-old',
      ),
    ]);

    backend.throwOnDisableDevice = true;
    await AthaarPushNotifications.registerTokenForUid(
      uid: 'user-1',
      token: 'token-newest',
    );
    expect(backend.upsertedDevices, hasLength(3));
  });

  test('handleTokenRefresh is a safe no-op when disabled or empty', () async {
    await AthaarPushNotifications.handleTokenRefresh(
      'token-refresh',
      uidOverride: 'user-1',
    );
    await AthaarPushNotifications.handleTokenRefresh('', uidOverride: 'user-1');

    expect(backend.upsertedDevices, isEmpty);
  });

  test(
    'prepareForSignOut disables registered device and tolerates errors',
    () async {
      await AthaarPushNotifications.registerTokenForUid(
        uid: 'user-1',
        token: 'token-1',
      );

      await AthaarPushNotifications.prepareForSignOut();

      expect(backend.disabledDocIds, [
        AthaarPushNotifications.deviceDocumentId(
          userUid: 'user-1',
          token: 'token-1',
        ),
      ]);

      await AthaarPushNotifications.registerTokenForUid(
        uid: 'user-2',
        token: 'token-2',
      );
      backend.throwOnDisableDevice = true;
      await AthaarPushNotifications.prepareForSignOut();
    },
  );

  test(
    'handleAuthChange clears state on sign-out and allows user switch',
    () async {
      await AthaarPushNotifications.registerTokenForUid(
        uid: 'user-1',
        token: 'token-1',
      );

      await AthaarPushNotifications.handleAuthChange(null);
      await AthaarPushNotifications.handleAuthChange('user-2');
      await AthaarPushNotifications.registerTokenForUid(
        uid: 'user-2',
        token: 'token-1',
      );

      expect(backend.upsertedDevices, hasLength(2));
      expect(
        backend.upsertedDevices[0].docId,
        isNot(backend.upsertedDevices[1].docId),
      );
    },
  );

  test('setBroadcastEnabledDetailed returns unavailable when platform/Firebase is unready', () async {
    final status = await AthaarPushNotifications.setBroadcastEnabledDetailed(
      true,
    );
    expect(status, PushBroadcastUpdateStatus.unavailable);

    final boolResult = await AthaarPushNotifications.setBroadcastEnabled(true);
    expect(boolResult, isFalse);
  });
}
