import 'dart:io';

import 'package:athaar/app/athaar_app.dart';
import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/features/adhkar/presentation/adhkar_library_screen.dart';
import 'package:athaar/features/mvp/presentation/mvp_screens.dart';
import 'package:athaar/features/notifications/presentation/notifications_screen.dart';
import 'package:athaar/features/quran_study/data/quran_study_repository.dart';
import 'package:athaar/features/settings/presentation/settings_screen.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Offline-first & app reopen behavior', () {
    late Directory temporaryDirectory;
    late File databaseFile;

    setUp(() async {
      temporaryDirectory = await Directory.systemTemp.createTemp(
        'athaar_offline_test_',
      );
      databaseFile = File('${temporaryDirectory.path}/athaar_offline.sqlite');
    });

    tearDown(() async {
      if (await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
    });

    test(
      'first offline launch seeds Quran & Adhkar and persists user progress across reopen',
      () async {
        final quranJson = await rootBundle.loadString(
          'assets/content/quran/tanzil-uthmani-v1.1.json',
        );
        final adhkarJson = await rootBundle.loadString(
          'assets/content/adhkar/seed-v1.json',
        );

        final firstDb = AppDatabase.forTesting(NativeDatabase(databaseFile));
        await firstDb.initializeDefaults();
        final firstStore = AthaarFeatureStore(firstDb);
        await firstStore.importQuranJson(quranJson);
        await firstStore.importBundledAdhkar(adhkarJson);

        await firstDb.updateLocalSettings(locale: 'en', themeMode: 'dark');
        await firstStore.saveReadingPosition(
          2,
          255,
          readingMode: 'downloaded_text',
        );
        await firstStore.addBookmark(2, 255);
        await firstStore.saveNote(2, 255, 'آية الكرسي');
        await firstStore.recordMemorizationSession(
          surah: 1,
          startAyah: 1,
          endAyah: 7,
          outcome: 'stable',
        );
        final adhkarItems = await firstStore.listAdhkar();
        await firstStore.incrementAdhkar(adhkarItems.first['id']! as String);
        await firstDb.close();

        // Simulate app reopen: initializeDefaults() runs before reading settings.
        final reopenedDb = AppDatabase.forTesting(NativeDatabase(databaseFile));
        try {
          await reopenedDb.initializeDefaults();
          final reopenedStore = AthaarFeatureStore(reopenedDb);

          final settings = await reopenedDb.getLocalSettings();
          expect(settings?.locale, 'en');
          expect(settings?.themeMode, 'dark');

          final position = await reopenedStore.getReadingPosition();
          expect(position?.surahNumber, 2);
          expect(position?.ayahNumber, 255);
          expect(position?.readingMode, 'downloaded_text');

          final bookmarks = await reopenedStore.listBookmarks();
          expect(bookmarks, hasLength(1));
          expect(bookmarks.first['ayah'], 255);

          final noteRows = await reopenedDb
              .customSelect(
                'SELECT note FROM quran_notes WHERE surah_number = ? AND ayah_number = ?',
                variables: [Variable.withInt(2), Variable.withInt(255)],
              )
              .get();
          expect(noteRows, hasLength(1));
          expect(noteRows.single.read<String>('note'), 'آية الكرسي');

          final memSummary = await reopenedStore.memorizationSummary();
          expect(memSummary['stable'], 7);

          final reopenedAdhkar = await reopenedStore.listAdhkar();
          expect(reopenedAdhkar.first['count'], 1);
        } finally {
          await reopenedDb.close();
        }
      },
    );

    testWidgets(
      'core screens render offline with local Drift database',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase(databaseFile));
        await db.initializeDefaults();

        Future<void> pumpWithDb(Widget child) async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [appDatabaseProvider.overrideWithValue(db)],
              child: MaterialApp(
                locale: const Locale('ar'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                home: child,
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                localeProvider.overrideWith(
                  () => LocaleController(initialLocale: const Locale('ar')),
                ),
                themeModeProvider.overrideWith(
                  () => ThemeModeController(initialThemeMode: ThemeMode.system),
                ),
              ],
              child: const AthaarApp(),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('أهلاً بك في أثَر'), findsOneWidget);

          await pumpWithDb(const QuranScreen());
          expect(find.text('القرآن الكريم'), findsOneWidget);

          await pumpWithDb(const AdhkarLibraryScreen());
          expect(find.text('الأذكار والأوراد'), findsOneWidget);

          await pumpWithDb(const MemorizationScreen());
          expect(find.byType(MemorizationScreen), findsOneWidget);

          await pumpWithDb(const PersonalImpactScreen());
          expect(find.byType(PersonalImpactScreen), findsOneWidget);

          await pumpWithDb(const SettingsScreen());
          expect(find.text('الإعدادات'), findsOneWidget);

          await pumpWithDb(const NotificationsScreen());
          expect(find.byType(NotificationsScreen), findsOneWidget);
        } finally {
          await db.close();
        }
      },
    );

    test(
      'QuranStudyRepository surfaces network errors cleanly without hanging',
      () async {
        final offlineClient = MockClient(
          (_) async => throw const SocketException('Network unreachable'),
        );
        final repository = QuranStudyRepository(client: offlineClient);
        try {
          await expectLater(
            repository.getTafsir(surah: 1, ayah: 1),
            throwsA(isA<SocketException>()),
          );
          await expectLater(
            repository.getTranslations(),
            throwsA(isA<SocketException>()),
          );
          await expectLater(
            repository.getAudioEditions(),
            throwsA(isA<SocketException>()),
          );
        } finally {
          repository.close();
        }

        final errorClient = MockClient(
          (_) async => http.Response('Service Unavailable', 503),
        );
        final errorRepo = QuranStudyRepository(client: errorClient);
        try {
          await expectLater(
            errorRepo.getTafsir(surah: 1, ayah: 1),
            throwsA(isA<QuranStudyException>()),
          );
        } finally {
          errorRepo.close();
        }
      },
    );
  });
}
