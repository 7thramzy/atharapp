import 'dart:io';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDatabase', () {
    late Directory temporaryDirectory;
    late File databaseFile;
    late AppDatabase database;
    var databaseClosed = false;

    setUp(() async {
      temporaryDirectory = await Directory.systemTemp.createTemp(
        'athaar_db_test_',
      );
      databaseFile = File('${temporaryDirectory.path}/athaar_test.sqlite');
      databaseClosed = false;

      database = AppDatabase.forTesting(NativeDatabase(databaseFile));
      await database.initializeDefaults();
    });

    tearDown(() async {
      if (!databaseClosed) {
        await database.close();
      }
      if (await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
    });

    test(
      'creates default settings, reading position and schema metadata',
      () async {
        expect(database.schemaVersion, 5);

        final settings = await database.getLocalSettings();
        final position = await database.getReadingPosition();
        final metadata = await (database.select(
          database.appMetadata,
        )..where((row) => row.key.equals('schema_version'))).getSingle();

        expect(settings, isNotNull);
        expect(settings!.locale, 'ar');
        expect(settings.themeMode, 'system');

        expect(position, isNotNull);
        expect(position!.surahNumber, 1);
        expect(position.ayahNumber, 1);
        expect(position.readingMode, 'surah');

        expect(metadata.value, '5');
      },
    );

    test(
      'migrates schema v3 activity events without losing existing ledger rows',
      () async {
        // Recreate the exact v3 custom table constraint and user_version on
        // disk, then reopen through the production Drift migration strategy.
        await database.customStatement('DROP TABLE activity_events');
        await database.customStatement('''
          CREATE TABLE activity_events (
            event_id TEXT PRIMARY KEY,
            event_type TEXT NOT NULL CHECK (
              event_type IN ('reading_completed', 'memorization_session_recorded')
            ),
            reference TEXT NOT NULL,
            points INTEGER NOT NULL CHECK (points >= 0),
            created_at TEXT NOT NULL
          )
        ''');
        await database.customStatement(
          '''INSERT INTO activity_events
             (event_id, event_type, reference, points, created_at)
             VALUES (?, ?, ?, ?, ?)''',
          [
            'reading:2:255:2026-12-02',
            'reading_completed',
            '2:255',
            1,
            '2026-12-02T08:00:00.000Z',
          ],
        );
        await database.customStatement(
          '''INSERT INTO activity_events
             (event_id, event_type, reference, points, created_at)
             VALUES (?, ?, ?, ?, ?)''',
          [
            'memorization:2:1-5:2026-12-02',
            'memorization_session_recorded',
            '2:1-5',
            5,
            '2026-12-02T09:00:00.000Z',
          ],
        );
        await database.customStatement('PRAGMA user_version = 3');
        final before = (await database.customSelect(
          '''SELECT event_id, event_type, reference, points, created_at
                     FROM activity_events ORDER BY event_id''',
        ).get()).map((row) => row.data).toList();

        await database.close();
        databaseClosed = true;

        database = AppDatabase.forTesting(NativeDatabase(databaseFile));
        databaseClosed = false;

        final after =
            (await database
                    .customSelect(
                      'SELECT event_id, event_type, reference, points, created_at FROM activity_events ORDER BY event_id',
                    )
                    .get())
                .map((row) => row.data)
                .toList();
        expect(after, before);
        final v5Tables = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('recitation_sessions', 'recitation_mistakes', 'review_schedule')",
            )
            .get();
        expect(v5Tables, hasLength(3));

        await database.customStatement(
          '''INSERT INTO activity_events
             (event_id, event_type, reference, points, created_at)
             VALUES (?, 'tasmi_session_recorded', ?, 5, ?)''',
          ['tasmi:2:1-5:2026-12-02', '2:1-5', '2026-12-02T10:00:00.000Z'],
        );
        final eventTypes = await database
            .customSelect(
              'SELECT event_type FROM activity_events ORDER BY event_id',
            )
            .get();
        expect(
          eventTypes.map((row) => row.read<String>('event_type')).toSet(),
          {
            'reading_completed',
            'memorization_session_recorded',
            'tasmi_session_recorded',
          },
        );

        final userVersion = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(userVersion.read<int>('user_version'), 5);
      },
    );

    test('v4 to v5 migration preserves all existing user data and creates only the three review tables', () async {
      await database.customStatement(
        "INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(1, 'الفاتحة', 'Al-Fatihah', 7)",
      );
      await database.customStatement(
        "INSERT INTO app_metadata(key, value, updated_at) VALUES('user_preference', 'preserve-me', '2026-12-01T08:00:00Z')",
      );
      await database.customStatement(
        "INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(1, 1, 'بسم الله', 'بسم الله', 1, 1)",
      );
      await database.customStatement(
        "INSERT INTO quran_bookmarks(id, surah_number, ayah_number, created_at) VALUES('bookmark-v4', 1, 1, '2026-12-01T08:00:00Z')",
      );
      await database.customStatement(
        "INSERT INTO memorization_progress(surah_number, ayah_number, status, updated_at) VALUES(1, 1, 'stable', '2026-12-01T08:00:00Z')",
      );
      await database.customStatement(
        "INSERT INTO memorization_sessions(id, surah_number, start_ayah, end_ayah, outcome, notes, started_at, completed_at) VALUES('memo-v4', 1, 1, 1, 'stable', 'kept', '2026-12-01T08:00:00Z', '2026-12-01T08:05:00Z')",
      );
      await database.customStatement(
        "INSERT INTO activity_events(event_id, event_type, reference, points, created_at) VALUES('reading-v4', 'reading_completed', '1:1', 1, '2026-12-01T08:00:00Z')",
      );
      await database.customStatement(
        "INSERT INTO adhkar_categories(id, name_ar, name_en) VALUES('test', 'اختبار', 'Test')",
      );
      await database.customStatement(
        "INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at) VALUES('adhkar-v4', 'test', 'ذكر', 3, 'source', 1, '2026-12-01T08:00:00Z')",
      );
      await database.customStatement(
        "INSERT INTO adhkar_progress(item_id, local_date, count, updated_at) VALUES('adhkar-v4', '2026-12-01', 2, '2026-12-01T08:00:00Z')",
      );
      // Model a genuine v4 file: remove the v5-only tables before reopening.
      await database.customStatement('DROP TABLE recitation_mistakes');
      await database.customStatement('DROP TABLE recitation_sessions');
      await database.customStatement('DROP TABLE review_schedule');
      // Recreate the real v4 state: remove all v5-only tables before
      // downgrading user_version and reopening through the migration path.
      await database.customStatement(
        'DROP TABLE IF EXISTS recitation_mistakes',
      );
      await database.customStatement('DROP TABLE IF EXISTS review_schedule');
      await database.customStatement(
        'DROP TABLE IF EXISTS recitation_sessions',
      );
      await database.customStatement('PRAGMA user_version = 4');
      final tablesBefore =
          (await database
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type='table'",
                  )
                  .get())
              .map((row) => row.read<String>('name'))
              .toSet();
      final before = <String, Object?>{
        'locale':
            (await database
                    .customSelect(
                      'SELECT locale FROM local_settings WHERE id = 1',
                    )
                    .getSingle())
                .read<String>('locale'),
        'position':
            (await database
                    .customSelect(
                      'SELECT surah_number || \' : \' || ayah_number AS value FROM reading_positions WHERE id = 1',
                    )
                    .getSingle())
                .read<String>('value'),
        'metadata':
            (await database
                    .customSelect(
                      "SELECT value FROM app_metadata WHERE key='user_preference'",
                    )
                    .getSingle())
                .read<String>('value'),
        'bookmark':
            (await database
                    .customSelect(
                      "SELECT id FROM quran_bookmarks WHERE id='bookmark-v4'",
                    )
                    .getSingle())
                .read<String>('id'),
        'ayah':
            (await database
                    .customSelect(
                      'SELECT text_uthmani FROM quran_ayahs WHERE surah_number=1 AND ayah_number=1',
                    )
                    .getSingle())
                .read<String>('text_uthmani'),
        'progress':
            (await database
                    .customSelect(
                      'SELECT status FROM memorization_progress WHERE surah_number=1 AND ayah_number=1',
                    )
                    .getSingle())
                .read<String>('status'),
        'session':
            (await database
                    .customSelect(
                      "SELECT notes FROM memorization_sessions WHERE id='memo-v4'",
                    )
                    .getSingle())
                .read<String>('notes'),
        'activity':
            (await database
                    .customSelect(
                      "SELECT points FROM activity_events WHERE event_id='reading-v4'",
                    )
                    .getSingle())
                .read<int>('points'),
        'adhkar':
            (await database
                    .customSelect(
                      "SELECT count FROM adhkar_progress WHERE item_id='adhkar-v4'",
                    )
                    .getSingle())
                .read<int>('count'),
      };

      await database.close();
      databaseClosed = true;
      database = AppDatabase.forTesting(NativeDatabase(databaseFile));
      databaseClosed = false;

      final after = <String, Object?>{
        'locale':
            (await database
                    .customSelect(
                      'SELECT locale FROM local_settings WHERE id = 1',
                    )
                    .getSingle())
                .read<String>('locale'),
        'position':
            (await database
                    .customSelect(
                      'SELECT surah_number || \' : \' || ayah_number AS value FROM reading_positions WHERE id = 1',
                    )
                    .getSingle())
                .read<String>('value'),
        'metadata':
            (await database
                    .customSelect(
                      "SELECT value FROM app_metadata WHERE key='user_preference'",
                    )
                    .getSingle())
                .read<String>('value'),
        'bookmark':
            (await database
                    .customSelect(
                      "SELECT id FROM quran_bookmarks WHERE id='bookmark-v4'",
                    )
                    .getSingle())
                .read<String>('id'),
        'ayah':
            (await database
                    .customSelect(
                      'SELECT text_uthmani FROM quran_ayahs WHERE surah_number=1 AND ayah_number=1',
                    )
                    .getSingle())
                .read<String>('text_uthmani'),
        'progress':
            (await database
                    .customSelect(
                      'SELECT status FROM memorization_progress WHERE surah_number=1 AND ayah_number=1',
                    )
                    .getSingle())
                .read<String>('status'),
        'session':
            (await database
                    .customSelect(
                      "SELECT notes FROM memorization_sessions WHERE id='memo-v4'",
                    )
                    .getSingle())
                .read<String>('notes'),
        'activity':
            (await database
                    .customSelect(
                      "SELECT points FROM activity_events WHERE event_id='reading-v4'",
                    )
                    .getSingle())
                .read<int>('points'),
        'adhkar':
            (await database
                    .customSelect(
                      "SELECT count FROM adhkar_progress WHERE item_id='adhkar-v4'",
                    )
                    .getSingle())
                .read<int>('count'),
      };
      expect(after, before);

      final tablesAfter =
          (await database
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type='table'",
                  )
                  .get())
              .map((row) => row.read<String>('name'))
              .toSet();
      expect(tablesAfter.difference(tablesBefore), {
        'recitation_sessions',
        'recitation_mistakes',
        'review_schedule',
      });
      final userVersion = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(userVersion.read<int>('user_version'), 5);
    });

    test('stores only confirmed recitation mistakes and schedules reviews from self-rating', () async {
      await database.customStatement(
        "INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(1, 'الفاتحة', 'Al-Fatihah', 7)",
      );
      final store = AthaarFeatureStore(database);
      await store.saveRecitationReview(
        sessionId: 'recitation-test-1',
        surah: 1,
        startAyah: 1,
        endAyah: 2,
        transcript: 'الحمد لله',
        rating: 'good',
        startedAt: DateTime.utc(2026, 12, 1),
        confirmedMistakes: [
          {
            'ayah_number': 2,
            'expected_text': 'رب العالمين',
            'recognized_text': 'رب العالمون',
            'mistake_kind': 'substituted',
          },
        ],
      );

      final sessions = await database
          .customSelect('SELECT COUNT(*) AS c FROM recitation_sessions')
          .getSingle();
      final mistakes = await database
          .customSelect('SELECT COUNT(*) AS c FROM recitation_mistakes')
          .getSingle();
      final schedules = await database
          .customSelect('SELECT COUNT(*) AS c FROM review_schedule')
          .getSingle();
      final activity = await database
          .customSelect(
            "SELECT COUNT(*) AS c FROM activity_events WHERE event_type = 'tasmi_session_recorded'",
          )
          .getSingle();
      final memorizationSessions = await database
          .customSelect('SELECT COUNT(*) AS c FROM memorization_sessions')
          .getSingle();
      final schedule = await database
          .customSelect(
            'SELECT interval_days, repetitions, last_rating FROM review_schedule WHERE surah_number = 1 AND ayah_number = 1',
          )
          .getSingle();

      expect(sessions.read<int>('c'), 1);
      expect(mistakes.read<int>('c'), 1);
      expect(schedules.read<int>('c'), 2);
      expect(activity.read<int>('c'), 1);
      expect(memorizationSessions.read<int>('c'), 0);
      expect(schedule.read<int>('interval_days'), 1);
      expect(schedule.read<int>('repetitions'), 1);
      expect(schedule.read<String>('last_rating'), 'good');
      final map = await store.memorizationMap();
      expect(map.single['stable'], 2);
      final mistakeHistory = await store.listConfirmedRecitationMistakes();
      expect(mistakeHistory, hasLength(1));
      expect(mistakeHistory.single['ayah'], 2);
      final daily = await store.dailyAthaarSummary();
      expect(daily['recitations'], 1);
    });

    test('updates user settings without replacing other values', () async {
      await database.updateLocalSettings(locale: 'en');

      var settings = await database.getLocalSettings();
      expect(settings!.locale, 'en');
      expect(settings.themeMode, 'system');

      await database.updateLocalSettings(themeMode: 'dark');

      settings = await database.getLocalSettings();
      expect(settings!.locale, 'en');
      expect(settings.themeMode, 'dark');
    });

    test('saves a validated reading position', () async {
      await database.saveReadingPosition(
        surahNumber: 2,
        ayahNumber: 255,
        readingMode: 'surah',
      );

      final position = await database.getReadingPosition();
      expect(position!.surahNumber, 2);
      expect(position.ayahNumber, 255);
    });

    test('rejects a surah number outside the Quran range', () async {
      await expectLater(
        database.saveReadingPosition(surahNumber: 115, ayahNumber: 1),
        throwsA(isA<RangeError>()),
      );
    });

    test(
      'persists settings and reading position after database reopen',
      () async {
        await database.updateLocalSettings(locale: 'en', themeMode: 'dark');
        await database.saveReadingPosition(surahNumber: 18, ayahNumber: 10);

        await database.close();
        databaseClosed = true;

        final reopened = AppDatabase.forTesting(NativeDatabase(databaseFile));
        try {
          final settings = await reopened.getLocalSettings();
          final position = await reopened.getReadingPosition();

          expect(settings!.locale, 'en');
          expect(settings.themeMode, 'dark');
          expect(position!.surahNumber, 18);
          expect(position.ayahNumber, 10);
        } finally {
          await reopened.close();
        }
      },
    );
  });
}
