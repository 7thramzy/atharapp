import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:athaar/app/athaar_app.dart';
import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/firebase/athaar_firebase.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:athaar/core/notifications/athaar_push_notifications.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Android/iOS background playback uses one app-scoped just_audio player.
  // Desktop and Web retain their existing foreground playback implementation.
  final supportsBackgroundAudio =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (supportsBackgroundAudio) {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.athaar.audio.recitation',
      androidNotificationChannelName: 'Athaar Quran Recitation',
      androidNotificationOngoing: true,
    );
    final audioSession = await AudioSession.instance;
    await audioSession.configure(const AudioSessionConfiguration.speech());
  }

  final database = AppDatabase();
  await database.initializeDefaults();
  await _ensureBundledQuran(database);
  await _ensureBundledAdhkar(database);
  await AthaarFirebase.initialize();
  await AthaarPushNotifications.initialize();
  final storedSettings = await database.getLocalSettings();

  final initialLocale = Locale(storedSettings?.locale ?? 'ar');
  final initialThemeMode = ThemeMode.values.firstWhere(
    (mode) => mode.name == storedSettings?.themeMode,
    orElse: () => ThemeMode.system,
  );

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWith((ref) {
          ref.onDispose(() => unawaited(database.close()));
          return database;
        }),
        localeProvider.overrideWith(
          () => LocaleController(initialLocale: initialLocale),
        ),
        themeModeProvider.overrideWith(
          () => ThemeModeController(initialThemeMode: initialThemeMode),
        ),
      ],
      child: const AthaarApp(),
    ),
  );

  // Ask only after the first real app frame is on screen, reschedule any
  // persisted offline reminders, and sync optional remote OpenDua catalogue
  // in the background without blocking startup.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_requestNotificationsOnFirstLaunch(database));
    unawaited(_rescheduleLocalReminders(database, initialLocale.languageCode));
    unawaited(_syncOpenDuaCatalogue(database));
  });
}

Future<void> _rescheduleLocalReminders(
  AppDatabase database,
  String localeCode,
) async {
  try {
    final repo = LocalRemindersRepository(database);
    if (!repo.isSchedulingSupported) {
      return;
    }
    await repo.rescheduleEnabled(localeCode: localeCode);
  } catch (error) {
    debugPrint('Local reminders reschedule skipped: $error');
  }
}

/// Imports the bundled, checksum-verified Quran dataset once per dataset version.
Future<void> _ensureBundledQuran(AppDatabase database) async {
  const assetPath = 'assets/content/quran/tanzil-uthmani-v1.1.json';
  final sourceJson = await rootBundle.loadString(assetPath);
  final decoded = jsonDecode(sourceJson) as Map<String, dynamic>;
  final manifest = decoded['manifest'] as Map<String, dynamic>;
  final expectedSha = manifest['sha256'] as String;
  final store = AthaarFeatureStore(database);
  final storedManifest = await store.quranManifest;
  final storedSurahCount = await store.surahCount;
  final storedAyahCount = await store.ayahCount;
  if (storedManifest?['sha256'] == expectedSha &&
      storedSurahCount == 114 &&
      storedAyahCount == 6236) {
    return;
  }
  await store.importQuranJson(sourceJson);
}

/// Seeds a small offline Quranic recitation collection from the already
/// checksum-verified local Quran dataset. Hadith-based items are not inferred.
Future<void> _ensureBundledAdhkar(AppDatabase database) async {
  const assetPath = 'assets/content/adhkar/seed-v1.json';
  final sourceJson = await rootBundle.loadString(assetPath);
  final store = AthaarFeatureStore(database);
  await store.importBundledAdhkar(sourceJson);
}

Future<void> _syncOpenDuaCatalogue(AppDatabase database) async {
  const version = '0.0.4-r2';
  if (await database.readMetadata('opendua_version') == version) return;

  // First online launch downloads the complete, version-pinned catalogue.
  // Drift keeps it locally so the library remains available offline afterward.
  try {
    final response = await http
        .get(Uri.parse('https://opendua.org/v0.0.4/catalogue.json'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw FormatException('OpenDua returned HTTP ${response.statusCode}.');
    }
    final decoded =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final store = AthaarFeatureStore(database);
    await store.importOpenDuaCatalogue(decoded);
    await database.saveMetadata(key: 'opendua_version', value: version);
  } catch (error) {
    // Keep startup available offline; retry the import on the next launch.
    debugPrint(
      'OpenDua import deferred until an internet connection is available: $error',
    );
  }
}

/// Ask once after the first frame. Later launches restore the registration
/// silently, without showing another OS permission dialog.
Future<void> _requestNotificationsOnFirstLaunch(AppDatabase database) =>
    handleFirstLaunchNotificationPermission(database);

@visibleForTesting
Future<void> handleFirstLaunchNotificationPermission(
  AppDatabase database, {
  bool? pushReady,
  Future<bool> Function()? requestPushPermission,
  Future<bool> Function()? hasPushPermission,
  Future<bool> Function()? registerPushIfGranted,
  Future<bool> Function()? requestLocalPermission,
}) async {
  const handledKey = 'notifications.startupPermissionHandled.v1';
  const prefsKey = 'notifications.preferences.v1';
  final isPushReady = pushReady ?? AthaarPushNotifications.isReady;

  Map<String, dynamic> preferences = <String, dynamic>{};
  try {
    final raw = await database.readMetadata(prefsKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        preferences = Map<String, dynamic>.from(decoded);
      }
    }
  } catch (_) {
    // Ignore corrupted local preference JSON and continue safely.
  }

  final handled = await database.readMetadata(handledKey) == 'true';
  if (handled) {
    if (isPushReady && preferences['adminBroadcastsEnabled'] == true) {
      await (registerPushIfGranted ??
          AthaarPushNotifications.registerIfPermissionGranted)();
    }
    return;
  }

  bool permissionGranted;
  if (isPushReady) {
    final registered =
        await (requestPushPermission ??
            AthaarPushNotifications.requestPermissionAndEnableBroadcast)();
    permissionGranted =
        registered ||
        await (hasPushPermission ??
            AthaarPushNotifications.hasNotificationPermission)();
  } else {
    // Offline / unconfigured Firebase fallback: request local notification
    // permission once so the prompt never repeats on future launches.
    permissionGranted =
        await (requestLocalPermission ??
            AthaarNotifications.requestPermission)();
  }

  preferences['adminBroadcastsEnabled'] = permissionGranted;
  await database.saveMetadata(key: prefsKey, value: jsonEncode(preferences));
  await database.saveMetadata(key: handledKey, value: 'true');
}
