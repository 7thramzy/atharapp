import 'dart:async';
import 'dart:convert';

import 'package:athaar/app/athaar_app.dart';
import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/firebase/athaar_firebase.dart';
import 'package:athaar/core/notifications/athaar_push_notifications.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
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

  // Optional administrator broadcasts: initialize Firebase/FCM on mobile,
  // without requesting permission or creating an account for ordinary users.
  // The shared-topic subscription remains controlled by the user's local opt-in.
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    try {
      if (await AthaarFirebase.initialize()) {
        await AthaarPushNotifications.initialize();
      }
    } catch (error) {
      debugPrint('Administrator push initialization skipped: $error');
    }
  }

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

  // Restore local reminders after the first frame. Push reception uses only
  // an opt-in FCM topic; user accounts and activity uploads remain disabled.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_rescheduleLocalReminders(database, initialLocale.languageCode));
    unawaited(_syncAdminBroadcastPreference(database));
  });
}

Future<void> _syncAdminBroadcastPreference(AppDatabase database) async {
  try {
    final raw = await database.readMetadata('notifications.preferences.v1');
    var enabled = false;
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      enabled = decoded is Map && decoded['adminBroadcastsEnabled'] == true;
    }

    // Reconcile a saved opt-in/opt-out after every launch. This is best-effort
    // and never blocks offline reading or the first frame.
    if (enabled) {
      await AthaarPushNotifications.registerIfPermissionGranted();
    } else {
      await AthaarPushNotifications.setBroadcastEnabledDetailed(false);
    }
  } catch (error) {
    debugPrint('Administrator broadcast preference sync skipped: $error');
  }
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
