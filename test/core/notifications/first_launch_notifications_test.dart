import 'dart:convert';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/main.dart' as app_main;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.initializeDefaults();
  });

  tearDown(() async {
    await database.close();
  });

  test('prompts once on first launch and persists grant in Drift', () async {
    var requestCalls = 0;
    var registerCalls = 0;

    await app_main.handleFirstLaunchNotificationPermission(
      database,
      pushReady: true,
      requestPushPermission: () async {
        requestCalls++;
        return true;
      },
      hasPushPermission: () async => true,
      registerPushIfGranted: () async {
        registerCalls++;
        return true;
      },
    );

    expect(requestCalls, 1);
    expect(registerCalls, 0);
    expect(
      await database.readMetadata('notifications.startupPermissionHandled.v1'),
      'true',
    );
    final rawPrefs = await database.readMetadata(
      'notifications.preferences.v1',
    );
    expect(rawPrefs, isNotNull);
    final prefs = Map<String, dynamic>.from(
      jsonDecode(rawPrefs!) as Map<Object?, Object?>,
    );
    expect(prefs['adminBroadcastsEnabled'], isTrue);
  });

  test(
    'never re-prompts on subsequent launches after grant and registers silently',
    () async {
      var requestCalls = 0;
      var registerCalls = 0;

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: true,
        requestPushPermission: () async {
          requestCalls++;
          return true;
        },
        hasPushPermission: () async => true,
        registerPushIfGranted: () async {
          registerCalls++;
          return true;
        },
      );

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: true,
        requestPushPermission: () async {
          requestCalls++;
          return true;
        },
        hasPushPermission: () async => true,
        registerPushIfGranted: () async {
          registerCalls++;
          return true;
        },
      );

      expect(requestCalls, 1);
      expect(registerCalls, 1);
    },
  );

  test(
    'persists denial and never re-prompts on subsequent launches',
    () async {
      var requestCalls = 0;
      var registerCalls = 0;

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: true,
        requestPushPermission: () async {
          requestCalls++;
          return false;
        },
        hasPushPermission: () async => false,
        registerPushIfGranted: () async {
          registerCalls++;
          return true;
        },
      );

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: true,
        requestPushPermission: () async {
          requestCalls++;
          return true;
        },
        hasPushPermission: () async => true,
        registerPushIfGranted: () async {
          registerCalls++;
          return true;
        },
      );

      expect(requestCalls, 1);
      expect(registerCalls, 0);
      expect(
        await database.readMetadata('notifications.startupPermissionHandled.v1'),
        'true',
      );
      final rawPrefs = await database.readMetadata(
        'notifications.preferences.v1',
      );
      final prefs = Map<String, dynamic>.from(
        jsonDecode(rawPrefs!) as Map<Object?, Object?>,
      );
      expect(prefs['adminBroadcastsEnabled'], isFalse);
    },
  );

  test(
    'handles corrupted preferences JSON gracefully without crashing or looping',
    () async {
      await database.saveMetadata(
        key: 'notifications.preferences.v1',
        value: '{not-valid-json',
      );

      var requestCalls = 0;
      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: true,
        requestPushPermission: () async {
          requestCalls++;
          return true;
        },
        hasPushPermission: () async => true,
      );

      expect(requestCalls, 1);
      expect(
        await database.readMetadata('notifications.startupPermissionHandled.v1'),
        'true',
      );
      final rawPrefs = await database.readMetadata(
        'notifications.preferences.v1',
      );
      final prefs = Map<String, dynamic>.from(
        jsonDecode(rawPrefs!) as Map<Object?, Object?>,
      );
      expect(prefs['adminBroadcastsEnabled'], isTrue);
    },
  );

  test(
    'falls back to local permission when push is not ready and marks handled',
    () async {
      var localRequestCalls = 0;
      var pushRequestCalls = 0;

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: false,
        requestPushPermission: () async {
          pushRequestCalls++;
          return true;
        },
        requestLocalPermission: () async {
          localRequestCalls++;
          return true;
        },
      );

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: false,
        requestPushPermission: () async {
          pushRequestCalls++;
          return true;
        },
        requestLocalPermission: () async {
          localRequestCalls++;
          return true;
        },
      );

      expect(pushRequestCalls, 0);
      expect(localRequestCalls, 1);
      expect(
        await database.readMetadata('notifications.startupPermissionHandled.v1'),
        'true',
      );
    },
  );

  test(
    'skips prompt when startup is already handled and broadcasts are enabled',
    () async {
      await database.saveMetadata(
        key: 'notifications.startupPermissionHandled.v1',
        value: 'true',
      );
      await database.saveMetadata(
        key: 'notifications.preferences.v1',
        value: jsonEncode(<String, dynamic>{'adminBroadcastsEnabled': true}),
      );

      var requestCalls = 0;
      var registerCalls = 0;

      await app_main.handleFirstLaunchNotificationPermission(
        database,
        pushReady: true,
        requestPushPermission: () async {
          requestCalls++;
          return true;
        },
        registerPushIfGranted: () async {
          registerCalls++;
          return true;
        },
      );

      expect(requestCalls, 0);
      expect(registerCalls, 1);
    },
  );
}
