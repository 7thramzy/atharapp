import 'dart:io';

import 'package:athaar/core/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDatabase migrations & reopen defaults', () {
    late Directory temporaryDirectory;
    late File databaseFile;

    setUp(() async {
      temporaryDirectory = await Directory.systemTemp.createTemp(
        'athaar_migration_test_',
      );
      databaseFile = File('${temporaryDirectory.path}/athaar_migration.sqlite');
    });

    tearDown(() async {
      if (await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
    });

    test(
      'migrates from schema v1 to v3 preserving settings, reading position, and metadata',
      () async {
        final database = AppDatabase.forTesting(
          NativeDatabase(
            databaseFile,
            setup: (rawDb) {
              final version =
                  rawDb.select('PRAGMA user_version').first['user_version']
                      as int;
              if (version != 0) return;

              rawDb.execute('''
                CREATE TABLE local_settings (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  locale TEXT NOT NULL DEFAULT 'ar',
                  theme_mode TEXT NOT NULL DEFAULT 'system',
                  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER))
                );
                CREATE TABLE reading_positions (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  surah_number INTEGER NOT NULL DEFAULT 1,
                  ayah_number INTEGER NOT NULL DEFAULT 1,
                  reading_mode TEXT NOT NULL DEFAULT 'surah',
                  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER))
                );
                CREATE TABLE app_metadata (
                  key TEXT NOT NULL PRIMARY KEY,
                  value TEXT NOT NULL,
                  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER))
                );
                INSERT INTO local_settings (id, locale, theme_mode)
                  VALUES (1, 'en', 'dark');
                INSERT INTO reading_positions (id, surah_number, ayah_number, reading_mode)
                  VALUES (1, 18, 10, 'hafs_mushaf');
                INSERT INTO app_metadata (key, value)
                  VALUES ('schema_version', '1'), ('custom_key', 'preserved');
                PRAGMA user_version = 1;
              ''');
            },
          ),
        );

        try {
          await database.initializeDefaults();

          final settings = await database.getLocalSettings();
          expect(settings?.locale, 'en');
          expect(settings?.themeMode, 'dark');

          final position = await database.getReadingPosition();
          expect(position?.surahNumber, 18);
          expect(position?.ayahNumber, 10);
          expect(position?.readingMode, 'hafs_mushaf');

          expect(await database.readMetadata('custom_key'), 'preserved');
          expect(await database.readMetadata('schema_version'), '3');

          final tables = await database
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'table'",
              )
              .get();
          final tableNames = tables.map((r) => r.read<String>('name')).toSet();

          expect(tableNames, containsAll(<String>[
            'quran_content_manifest',
            'quran_surahs',
            'quran_ayahs',
            'quran_bookmarks',
            'quran_notes',
            'adhkar_categories',
            'adhkar_items',
            'adhkar_progress',
            'adhkar_item_metadata',
            'activity_events',
            'memorization_progress',
            'memorization_sessions',
          ]));
        } finally {
          await database.close();
        }
      },
    );

    test(
      'migrates from schema v2 to v3 preserving bookmarks, adhkar, and memorization data',
      () async {
        final database = AppDatabase.forTesting(
          NativeDatabase(
            databaseFile,
            setup: (rawDb) {
              final version =
                  rawDb.select('PRAGMA user_version').first['user_version']
                      as int;
              if (version != 0) return;

              rawDb.execute('''
                CREATE TABLE local_settings (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  locale TEXT NOT NULL DEFAULT 'ar',
                  theme_mode TEXT NOT NULL DEFAULT 'system',
                  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER))
                );
                CREATE TABLE reading_positions (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  surah_number INTEGER NOT NULL DEFAULT 1,
                  ayah_number INTEGER NOT NULL DEFAULT 1,
                  reading_mode TEXT NOT NULL DEFAULT 'surah',
                  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER))
                );
                CREATE TABLE app_metadata (
                  key TEXT NOT NULL PRIMARY KEY,
                  value TEXT NOT NULL,
                  updated_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER))
                );
                CREATE TABLE quran_content_manifest (
                  id INTEGER PRIMARY KEY CHECK (id = 1),
                  source TEXT NOT NULL,
                  source_url TEXT NOT NULL,
                  edition TEXT NOT NULL,
                  version TEXT NOT NULL,
                  sha256 TEXT NOT NULL,
                  license_notice TEXT NOT NULL,
                  imported_at TEXT NOT NULL,
                  surah_count INTEGER NOT NULL,
                  ayah_count INTEGER NOT NULL
                );
                CREATE TABLE quran_surahs (
                  surah_number INTEGER PRIMARY KEY CHECK (surah_number BETWEEN 1 AND 114),
                  name_arabic TEXT NOT NULL,
                  name_transliteration TEXT NOT NULL,
                  ayah_count INTEGER NOT NULL CHECK (ayah_count > 0)
                );
                CREATE TABLE quran_ayahs (
                  surah_number INTEGER NOT NULL,
                  ayah_number INTEGER NOT NULL CHECK (ayah_number > 0),
                  text_uthmani TEXT NOT NULL,
                  normalized_text TEXT NOT NULL,
                  juz_number INTEGER,
                  page_number INTEGER,
                  PRIMARY KEY (surah_number, ayah_number),
                  FOREIGN KEY (surah_number) REFERENCES quran_surahs(surah_number) ON DELETE CASCADE
                );
                CREATE TABLE quran_bookmarks (
                  id TEXT PRIMARY KEY,
                  surah_number INTEGER NOT NULL,
                  ayah_number INTEGER NOT NULL,
                  created_at TEXT NOT NULL,
                  UNIQUE (surah_number, ayah_number)
                );
                CREATE TABLE quran_notes (
                  id TEXT PRIMARY KEY,
                  surah_number INTEGER NOT NULL,
                  ayah_number INTEGER NOT NULL,
                  note TEXT NOT NULL,
                  created_at TEXT NOT NULL,
                  updated_at TEXT NOT NULL
                );
                CREATE TABLE adhkar_categories (
                  id TEXT PRIMARY KEY,
                  name_ar TEXT NOT NULL,
                  name_en TEXT NOT NULL
                );
                CREATE TABLE adhkar_items (
                  id TEXT PRIMARY KEY,
                  category_id TEXT NOT NULL,
                  text_ar TEXT NOT NULL,
                  target_count INTEGER NOT NULL CHECK (target_count > 0),
                  source_reference TEXT NOT NULL,
                  source_verified INTEGER NOT NULL DEFAULT 0 CHECK (source_verified IN (0, 1)),
                  created_at TEXT NOT NULL,
                  FOREIGN KEY (category_id) REFERENCES adhkar_categories(id) ON DELETE CASCADE
                );
                CREATE TABLE adhkar_progress (
                  item_id TEXT NOT NULL,
                  local_date TEXT NOT NULL,
                  count INTEGER NOT NULL DEFAULT 0 CHECK (count >= 0),
                  updated_at TEXT NOT NULL,
                  PRIMARY KEY (item_id, local_date),
                  FOREIGN KEY (item_id) REFERENCES adhkar_items(id) ON DELETE CASCADE
                );
                CREATE TABLE memorization_progress (
                  surah_number INTEGER NOT NULL,
                  ayah_number INTEGER NOT NULL,
                  status TEXT NOT NULL CHECK (status IN ('not_started', 'learning', 'needs_revision', 'stable')),
                  updated_at TEXT NOT NULL,
                  PRIMARY KEY (surah_number, ayah_number)
                );
                CREATE TABLE memorization_sessions (
                  id TEXT PRIMARY KEY,
                  surah_number INTEGER NOT NULL,
                  start_ayah INTEGER NOT NULL,
                  end_ayah INTEGER NOT NULL,
                  outcome TEXT NOT NULL CHECK (outcome IN ('learning', 'needs_revision', 'stable')),
                  notes TEXT NOT NULL DEFAULT '',
                  started_at TEXT NOT NULL,
                  completed_at TEXT NOT NULL
                );

                INSERT INTO local_settings (id, locale, theme_mode)
                  VALUES (1, 'en', 'light');
                INSERT INTO quran_bookmarks (id, surah_number, ayah_number, created_at)
                  VALUES ('bm-1', 2, 255, '2026-01-01T00:00:00Z');
                INSERT INTO adhkar_categories (id, name_ar, name_en)
                  VALUES ('morning', 'الصباح', 'Morning');
                INSERT INTO adhkar_items (id, category_id, text_ar, target_count, source_reference, source_verified, created_at)
                  VALUES ('dhikr-1', 'morning', 'سبحان الله', 33, 'صحيح مسلم', 1, '2026-01-01T00:00:00Z');
                INSERT INTO memorization_progress (surah_number, ayah_number, status, updated_at)
                  VALUES (1, 1, 'stable', '2026-01-01T00:00:00Z');
                PRAGMA user_version = 2;
              ''');
            },
          ),
        );

        try {
          await database.initializeDefaults();

          final settings = await database.getLocalSettings();
          expect(settings?.locale, 'en');
          expect(settings?.themeMode, 'light');

          final bookmarks = await database
              .customSelect('SELECT * FROM quran_bookmarks')
              .get();
          expect(bookmarks, hasLength(1));
          expect(bookmarks.single.read<int>('ayah_number'), 255);

          final adhkar = await database
              .customSelect('SELECT * FROM adhkar_items')
              .get();
          expect(adhkar, hasLength(1));
          expect(adhkar.single.read<String>('id'), 'dhikr-1');

          final mem = await database
              .customSelect('SELECT * FROM memorization_progress')
              .get();
          expect(mem, hasLength(1));
          expect(mem.single.read<String>('status'), 'stable');

          final tables = await database
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'table'",
              )
              .get();
          final tableNames = tables.map((r) => r.read<String>('name')).toSet();
          expect(
            tableNames,
            containsAll(<String>['adhkar_item_metadata', 'activity_events']),
          );
        } finally {
          await database.close();
        }
      },
    );

    test(
      'initializeDefaults on reopen preserves previously saved locale and themeMode',
      () async {
        final first = AppDatabase.forTesting(NativeDatabase(databaseFile));
        await first.initializeDefaults();
        await first.updateLocalSettings(locale: 'en', themeMode: 'dark');
        await first.saveReadingPosition(
          surahNumber: 36,
          ayahNumber: 12,
          readingMode: 'downloaded_text',
        );
        await first.close();

        final reopened = AppDatabase.forTesting(NativeDatabase(databaseFile));
        try {
          await reopened.initializeDefaults();

          final settings = await reopened.getLocalSettings();
          final position = await reopened.getReadingPosition();

          expect(settings?.locale, 'en');
          expect(settings?.themeMode, 'dark');
          expect(position?.surahNumber, 36);
          expect(position?.ayahNumber, 12);
          expect(position?.readingMode, 'downloaded_text');
        } finally {
          await reopened.close();
        }
      },
    );
  });
}
