import 'dart:io';

import 'package:athaar/core/database/app_database.dart';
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
        expect(database.schemaVersion, 4);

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

        expect(metadata.value, '4');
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
        final before = (await database
                .customSelect(
                  '''SELECT event_id, event_type, reference, points, created_at
                     FROM activity_events ORDER BY event_id''',
                )
                .get())
            .map((row) => row.data)
            .toList();

        await database.close();
        databaseClosed = true;

        database = AppDatabase.forTesting(NativeDatabase(databaseFile));
        databaseClosed = false;

        final after = (await database
                .customSelect(
                  'SELECT event_id, event_type, reference, points, created_at FROM activity_events ORDER BY event_id',
                )
                .get())
            .map((row) => row.data)
            .toList();
        expect(after, before);

        await database.customStatement(
          '''INSERT INTO activity_events
             (event_id, event_type, reference, points, created_at)
             VALUES (?, 'tasmi_session_recorded', ?, 5, ?)''',
          [
            'tasmi:2:1-5:2026-12-02',
            '2:1-5',
            '2026-12-02T10:00:00.000Z',
          ],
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
        expect(userVersion.read<int>('user_version'), 4);
      },
    );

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
