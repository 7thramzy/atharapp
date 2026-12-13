import 'dart:convert';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/backup/data/local_backup_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late AthaarFeatureStore store;
  late LocalBackupService backupService;

  Future<void> seedReferenceData(AppDatabase targetDb) async {
    await targetDb.customStatement('''INSERT INTO quran_content_manifest(
           id, source, source_url, edition, version, sha256,
           license_notice, imported_at, surah_count, ayah_count
         ) VALUES(
           1, 'Tanzil', 'https://tanzil.net', 'uthmani', '1.1',
           '0000000000000000000000000000000000000000000000000000000000000000',
           'Tanzil license', '2026-01-01T00:00:00Z', 1, 7
         )''');
    await targetDb.customStatement(
      "INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(1, 'الفاتحة', 'Al-Fatihah', 7)",
    );
    await targetDb.customStatement(
      "INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(1, 1, 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ', 'بسم الله الرحمن الرحيم', 1, 1)",
    );
    await targetDb.customStatement(
      "INSERT INTO adhkar_categories(id, name_ar, name_en) VALUES('opendua-morning', 'أذكار الصباح', 'morning')",
    );
    await targetDb.customStatement(
      "INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at) VALUES('opendua-1-default-1', 'opendua-morning', 'أصبحنا وأصبح الملك لله (OpenDua reference)', 1, 'حصن المسلم', 0, '2026-01-01T00:00:00Z')",
    );
    await targetDb.customStatement(
      "INSERT INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status) VALUES('opendua-1-default-1', 'OpenDua / Hisn al-Muslim', '0.0.4', 1, 0, 'unreviewed')",
    );
  }

  Future<void> seedUserData() async {
    await db.updateLocalSettings(locale: 'en', themeMode: 'dark');
    await store.saveReadingPosition(1, 5, readingMode: 'hafs_mushaf');
    await store.addBookmark(1, 1);
    await store.saveNote(1, 1, 'ملاحظة شخصية');
    await store.recordMemorizationSession(
      surah: 1,
      startAyah: 1,
      endAyah: 3,
      outcome: 'stable',
      notes: 'مراجعة صباحية',
    );
    await store.recordReadingCompletion('1:1-7');
    await store.saveRecitationReview(
      sessionId: 'recitation-backup-1',
      surah: 1,
      startAyah: 1,
      endAyah: 2,
      transcript: 'بسم الله',
      rating: 'good',
      startedAt: DateTime.utc(2026, 1, 1),
      confirmedMistakes: [
        {
          'ayah_number': 2,
          'expected_text': 'الرحمن',
          'recognized_text': 'الرحيم',
          'mistake_kind': 'substituted',
        },
      ],
    );
    await store.createAdhkarItem(
      textArabic: 'ذكر مخصص للمستخدم',
      targetCount: 33,
      sourceReference: 'مذكرة شخصية',
    );
    final items = await store.listAdhkar();
    final customItem = items.firstWhere(
      (item) => item['category_id'] == 'personal',
    );
    final customId = customItem['id']! as String;
    await store.toggleAdhkarFavorite(customId);
    await store.toggleAdhkarFavorite('opendua-1-default-1');
    await store.incrementAdhkar(customId);
    await store.incrementAdhkar('opendua-1-default-1');
  }

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
    store = AthaarFeatureStore(db);
    backupService = LocalBackupService(db);
    await seedReferenceData(db);
  });

  tearDown(() async => db.close());

  test('export excludes Quran text and OpenDua reference content', () async {
    await seedUserData();
    const reminderJson =
        '[{"id":"morning_adhkar","notificationId":4201,"titleAr":"أذكار الصباح","bodyAr":"تذكير محلي","titleEn":"Morning Adhkar","bodyEn":"Local reminder","hour":5,"minute":45,"enabled":true,"daysOfWeek":[1,3,5]}]';
    await db.saveMetadata(
      key: LocalBackupService.localReminderMetadataKey,
      value: reminderJson,
    );

    final exported = await backupService.exportBackupJson();
    final decoded = jsonDecode(exported) as Map<String, dynamic>;
    final payload = decoded['payload'] as Map<String, dynamic>;

    expect(decoded['schemaVersion'], 2);
    expect(decoded['exportedAtUtc'], isA<String>());
    expect(
      decoded['sha256'],
      LocalBackupService.calculatePayloadSha256(payload),
    );

    expect(payload.containsKey('quran_surahs'), isFalse);
    expect(payload.containsKey('quran_ayahs'), isFalse);
    expect(payload.containsKey('quran_content_manifest'), isFalse);
    expect((payload['recitation_sessions'] as List), hasLength(1));
    expect((payload['recitation_mistakes'] as List), hasLength(1));
    expect((payload['review_schedule'] as List), hasLength(2));
    expect(payload['local_reminder_configs_json'], reminderJson);

    expect(
      exported,
      isNot(contains('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ')),
    );
    expect(
      exported,
      isNot(contains('أصبحنا وأصبح الملك لله (OpenDua reference)')),
    );

    final exportedAdhkar = payload['adhkar_items'] as List;
    expect(exportedAdhkar, hasLength(1));
    expect(
      (exportedAdhkar.single as Map<String, dynamic>)['textArabic'],
      'ذكر مخصص للمستخدم',
    );
  });

  test('restore recovers settings, memorization, recitation, mistakes, reviews, adhkar, reminders, and points', () async {
    await seedUserData();
    const reminderJson =
        '[{"id":"morning_adhkar","notificationId":4201,"titleAr":"أذكار الصباح","bodyAr":"تذكير محلي","titleEn":"Morning Adhkar","bodyEn":"Local reminder","hour":5,"minute":45,"enabled":true,"daysOfWeek":[1,3,5]}]';
    await db.saveMetadata(
      key: LocalBackupService.localReminderMetadataKey,
      value: reminderJson,
    );
    final exported = await backupService.exportBackupJson();

    final freshDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(freshDb.close);
    await freshDb.initializeDefaults();
    await seedReferenceData(freshDb);

    final freshService = LocalBackupService(freshDb);
    final freshStore = AthaarFeatureStore(freshDb);
    final summary = await freshService.restoreBackupJson(exported);

    expect(summary.bookmarksCount, 1);
    expect(summary.notesCount, 1);
    expect(summary.memorizationProgressCount, 3);
    expect(summary.memorizationSessionsCount, 1);
    expect(summary.customAdhkarCount, 1);
    expect(summary.favoriteAdhkarCount, 2);
    expect(summary.adhkarProgressCount, 2);
    expect(summary.activityPointsCount, 3);
    expect(summary.recitationSessionsCount, 1);
    expect(summary.recitationMistakesCount, 1);
    expect(summary.reviewScheduleCount, 2);

    expect(
      await freshDb.readMetadata(LocalBackupService.localReminderMetadataKey),
      reminderJson,
    );

    final settings = await freshDb.getLocalSettings();
    expect(settings?.locale, 'en');
    expect(settings?.themeMode, 'dark');

    final position = await freshDb.getReadingPosition();
    expect(position?.surahNumber, 1);
    expect(position?.ayahNumber, 5);
    expect(position?.readingMode, 'hafs_mushaf');

    final bookmarks = await freshStore.listBookmarks();
    expect(bookmarks, hasLength(1));
    expect(bookmarks.single['surah'], 1);
    expect(bookmarks.single['ayah'], 1);

    final notes = await freshDb
        .customSelect('SELECT note FROM quran_notes')
        .get();
    expect(notes.single.read<String>('note'), 'ملاحظة شخصية');

    final memSummary = await freshStore.memorizationSummary();
    expect(memSummary['stable'], 3);

    final points = await freshStore.activityPointsSummary();
    expect(points['points'], 11); // reading + memorization + one Tasmi event

    final adhkar = await freshStore.listAdhkar();
    expect(adhkar, hasLength(2));
    expect(adhkar.every((item) => item['favorite'] == true), isTrue);
    expect(adhkar.every((item) => item['count'] == 1), isTrue);
  });

  test('restores legacy v1 backups without recitation records', () async {
    await seedUserData();
    final decoded = jsonDecode(
      await backupService.exportBackupJson(),
    ) as Map<String, dynamic>;
    final payload = decoded['payload'] as Map<String, dynamic>;
    payload.remove('recitation_sessions');
    payload.remove('recitation_mistakes');
    payload.remove('review_schedule');
    decoded['schemaVersion'] = 1;
    decoded['sha256'] = LocalBackupService.calculatePayloadSha256(payload);

    await backupService.wipeUserData();
    final summary = await backupService.restoreBackupJson(jsonEncode(decoded));

    expect(summary.recitationSessionsCount, 0);
    expect(summary.recitationMistakesCount, 0);
    expect(summary.reviewScheduleCount, 0);
    expect(
      await db.customSelect('SELECT * FROM recitation_sessions').get(),
      isEmpty,
    );
    expect(
      await db.customSelect('SELECT * FROM recitation_mistakes').get(),
      isEmpty,
    );
    expect(
      await db.customSelect('SELECT * FROM review_schedule').get(),
      isEmpty,
    );
    expect(await store.listBookmarks(), hasLength(1));
  });

  test('rejects corrupted JSON or mismatched sha256 checksum', () async {
    await seedUserData();
    final exported = await backupService.exportBackupJson();
    final decoded = jsonDecode(exported) as Map<String, dynamic>;

    // Tamper with payload without updating sha256
    final payload = decoded['payload'] as Map<String, dynamic>;
    (payload['local_settings'] as Map<String, dynamic>)['locale'] = 'fr';
    final tamperedJson = jsonEncode(decoded);

    await expectLater(
      backupService.restoreBackupJson(tamperedJson),
      throwsA(isA<FormatException>()),
    );

    // Wrong sha256 format
    decoded['sha256'] = 'deadbeef';
    await expectLater(
      backupService.restoreBackupJson(jsonEncode(decoded)),
      throwsA(isA<FormatException>()),
    );

    // Unsupported schemaVersion
    decoded['schemaVersion'] = 99;
    await expectLater(
      backupService.restoreBackupJson(jsonEncode(decoded)),
      throwsA(isA<FormatException>()),
    );

    // Malformed JSON string
    await expectLater(
      backupService.restoreBackupJson('{not-valid-json'),
      throwsA(isA<FormatException>()),
    );
  });

  test('restoring the same backup twice is idempotent', () async {
    await seedUserData();
    final exported = await backupService.exportBackupJson();
    await backupService.wipeUserData();

    await backupService.restoreBackupJson(exported);
    await backupService.restoreBackupJson(exported);

    expect(await store.listBookmarks(), hasLength(1));
    expect(
      await db.customSelect('SELECT * FROM quran_notes').get(),
      hasLength(1),
    );
    expect(
      await db.customSelect('SELECT * FROM memorization_sessions').get(),
      hasLength(1),
    );
    expect(await store.listAdhkar(), hasLength(2));
    expect((await store.activityPointsSummary())['points'], 11);
    expect(
      await db.customSelect('SELECT * FROM recitation_sessions').get(),
      hasLength(1),
    );
    expect(
      await db.customSelect('SELECT * FROM recitation_mistakes').get(),
      hasLength(1),
    );
    expect(
      await db.customSelect('SELECT * FROM review_schedule').get(),
      hasLength(2),
    );
  });

  test(
    'wipeUserData deletes user data and preserves Quran and OpenDua',
    () async {
      await seedUserData();
      await db.saveMetadata(
        key: LocalBackupService.localReminderMetadataKey,
        value: '[{"id":"morning_adhkar"}]',
      );

      await backupService.wipeUserData();

      final settings = await db.getLocalSettings();
      expect(settings?.locale, 'ar');
      expect(settings?.themeMode, 'system');

      final position = await db.getReadingPosition();
      expect(position?.surahNumber, 1);
      expect(position?.ayahNumber, 1);
      expect(position?.readingMode, 'surah');

      expect(await store.listBookmarks(), isEmpty);
      expect(await db.customSelect('SELECT * FROM quran_notes').get(), isEmpty);
      expect(
        await db.customSelect('SELECT * FROM memorization_progress').get(),
        isEmpty,
      );
      expect(
        await db.customSelect('SELECT * FROM memorization_sessions').get(),
        isEmpty,
      );
      expect(
        await db.customSelect('SELECT * FROM recitation_sessions').get(),
        isEmpty,
      );
      expect(
        await db.customSelect('SELECT * FROM recitation_mistakes').get(),
        isEmpty,
      );
      expect(
        await db.customSelect('SELECT * FROM review_schedule').get(),
        isEmpty,
      );
      expect(
        await db.customSelect('SELECT * FROM adhkar_progress').get(),
        isEmpty,
      );
      expect((await store.activityPointsSummary())['points'], 0);
      expect(
        await db.readMetadata(LocalBackupService.localReminderMetadataKey),
        isNull,
      );

      // Quran reference data remains intact
      expect(await store.hasQuranDataset, isTrue);
      expect(await store.surahCount, 1);
      expect(await store.ayahCount, 1);

      // Reference OpenDua item remains intact, custom item deleted, favorite reset
      final remainingAdhkar = await store.listAdhkar();
      expect(remainingAdhkar, hasLength(1));
      expect(remainingAdhkar.single['id'], 'opendua-1-default-1');
      expect(remainingAdhkar.single['favorite'], isFalse);
      expect(remainingAdhkar.single['count'], 0);
    },
  );
}
