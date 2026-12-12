import 'dart:convert';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final localBackupServiceProvider = Provider<LocalBackupService>(
  (ref) => LocalBackupService(ref.watch(appDatabaseProvider)),
);

/// Summary of restored or wiped user-data counts.
class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.bookmarksCount,
    required this.notesCount,
    required this.memorizationProgressCount,
    required this.memorizationSessionsCount,
    required this.customAdhkarCount,
    required this.favoriteAdhkarCount,
    required this.adhkarProgressCount,
    required this.activityPointsCount,
    required this.recitationSessionsCount,
    required this.recitationMistakesCount,
    required this.reviewScheduleCount,
  });

  final int bookmarksCount;
  final int notesCount;
  final int memorizationProgressCount;
  final int memorizationSessionsCount;
  final int customAdhkarCount;
  final int favoriteAdhkarCount;
  final int adhkarProgressCount;
  final int activityPointsCount;
  final int recitationSessionsCount;
  final int recitationMistakesCount;
  final int reviewScheduleCount;
}

/// Offline-first local backup, restore, and user-data wipe service.
///
/// Exports only user-owned records and settings with a deterministic SHA-256
/// payload checksum. Canonical Quran text, OpenDua catalog entries, tafsir,
/// and audio assets are intentionally excluded.
class LocalBackupService {
  LocalBackupService(this.db);

  static const int currentSchemaVersion = 2;
  static const String localReminderMetadataKey = 'reminders.local.configs.v1';

  final AppDatabase db;

  /// Computes a deterministic SHA-256 hex digest over the JSON-encoded payload.
  static String calculatePayloadSha256(Map<String, dynamic> payload) {
    return sha256.convert(utf8.encode(jsonEncode(payload))).toString();
  }

  /// Exports all local user-owned data as a versioned, checksummed JSON string.
  Future<String> exportBackupJson() async {
    final settings = await db.getLocalSettings();
    final position = await db.getReadingPosition();
    final localReminderConfigs = await db.readMetadata(
      localReminderMetadataKey,
    );

    final bookmarks = await db
        .customSelect(
          'SELECT id, surah_number, ayah_number, created_at '
          'FROM quran_bookmarks ORDER BY created_at, id',
        )
        .get();

    final notes = await db
        .customSelect(
          'SELECT id, surah_number, ayah_number, note, created_at, updated_at '
          'FROM quran_notes ORDER BY created_at, id',
        )
        .get();

    final memProgress = await db
        .customSelect(
          'SELECT surah_number, ayah_number, status, updated_at '
          'FROM memorization_progress ORDER BY surah_number, ayah_number',
        )
        .get();

    final memSessions = await db
        .customSelect(
          'SELECT id, surah_number, start_ayah, end_ayah, outcome, notes, started_at, completed_at '
          'FROM memorization_sessions ORDER BY started_at, id',
        )
        .get();

    final customAdhkar = await db.customSelect(
      '''SELECT i.id, i.category_id, i.text_ar, i.target_count,
                    i.source_reference, i.source_verified, i.created_at
             FROM adhkar_items i
             LEFT JOIN adhkar_item_metadata m ON m.item_id = i.id
             WHERE (i.id LIKE 'custom-%'
                    OR m.source_dataset = 'manual'
                    OR i.category_id = 'personal')
               AND i.id NOT LIKE 'opendua-%'
               AND COALESCE(m.source_dataset, 'manual') NOT IN ('Tanzil Quran text', 'OpenDua / Hisn al-Muslim')
             ORDER BY i.created_at, i.id''',
    ).get();

    final favoriteMetadata = await db.customSelect('''SELECT item_id, source_dataset, source_version, sort_order, is_favorite, review_status
             FROM adhkar_item_metadata
             WHERE is_favorite = 1
             ORDER BY item_id''').get();

    final adhkarProgress = await db
        .customSelect(
          'SELECT item_id, local_date, count, updated_at '
          'FROM adhkar_progress ORDER BY local_date, item_id',
        )
        .get();


    final recitationSessions = await db.customSelect(
      '''SELECT session_id, surah_number, start_ayah, end_ayah, transcript,
                rating, started_at, completed_at
         FROM recitation_sessions ORDER BY completed_at, session_id''',
    ).get();

    final recitationMistakes = await db.customSelect(
      '''SELECT mistake_id, session_id, surah_number, ayah_number,
                expected_text, recognized_text, mistake_kind, confirmed_at
         FROM recitation_mistakes ORDER BY confirmed_at, mistake_id''',
    ).get();

    final reviewSchedule = await db.customSelect(
      '''SELECT schedule_id, surah_number, ayah_number, due_at, interval_days,
                repetitions, ease_factor, last_rating, updated_at
         FROM review_schedule ORDER BY surah_number, ayah_number''',
    ).get();

    final activityEvents = await db
        .customSelect(
          'SELECT event_id, event_type, reference, points, created_at '
          'FROM activity_events ORDER BY created_at, event_id',
        )
        .get();

    final payload = <String, dynamic>{
      'local_settings': <String, dynamic>{
        'locale': settings?.locale ?? 'ar',
        'themeMode': settings?.themeMode ?? 'system',
      },
      'reading_positions': <String, dynamic>{
        'surahNumber': position?.surahNumber ?? 1,
        'ayahNumber': position?.ayahNumber ?? 1,
        'readingMode': position?.readingMode ?? 'surah',
      },
      // Reminder configurations are local user preferences, not canonical
      // content. Preserve the repository's JSON verbatim for round-trip safety.
      'local_reminder_configs_json': localReminderConfigs,
      'quran_bookmarks': bookmarks
          .map(
            (r) => <String, dynamic>{
              'id': r.read<String>('id'),
              'surahNumber': r.read<int>('surah_number'),
              'ayahNumber': r.read<int>('ayah_number'),
              'createdAt': r.read<String>('created_at'),
            },
          )
          .toList(),
      'quran_notes': notes
          .map(
            (r) => <String, dynamic>{
              'id': r.read<String>('id'),
              'surahNumber': r.read<int>('surah_number'),
              'ayahNumber': r.read<int>('ayah_number'),
              'note': r.read<String>('note'),
              'createdAt': r.read<String>('created_at'),
              'updatedAt': r.read<String>('updated_at'),
            },
          )
          .toList(),
      'memorization_progress': memProgress
          .map(
            (r) => <String, dynamic>{
              'surahNumber': r.read<int>('surah_number'),
              'ayahNumber': r.read<int>('ayah_number'),
              'status': r.read<String>('status'),
              'updatedAt': r.read<String>('updated_at'),
            },
          )
          .toList(),
      'memorization_sessions': memSessions
          .map(
            (r) => <String, dynamic>{
              'id': r.read<String>('id'),
              'surahNumber': r.read<int>('surah_number'),
              'startAyah': r.read<int>('start_ayah'),
              'endAyah': r.read<int>('end_ayah'),
              'outcome': r.read<String>('outcome'),
              'notes': r.read<String>('notes'),
              'startedAt': r.read<String>('started_at'),
              'completedAt': r.read<String>('completed_at'),
            },
          )
          .toList(),
      'adhkar_items': customAdhkar
          .map(
            (r) => <String, dynamic>{
              'id': r.read<String>('id'),
              'categoryId': r.read<String>('category_id'),
              'textArabic': r.read<String>('text_ar'),
              'targetCount': r.read<int>('target_count'),
              'sourceReference': r.read<String>('source_reference'),
              'sourceVerified': r.read<int>('source_verified'),
              'createdAt': r.read<String>('created_at'),
            },
          )
          .toList(),
      'adhkar_item_metadata': favoriteMetadata
          .map(
            (r) => <String, dynamic>{
              'itemId': r.read<String>('item_id'),
              'sourceDataset': r.read<String>('source_dataset'),
              'sourceVersion': r.read<String>('source_version'),
              'sortOrder': r.read<int>('sort_order'),
              'isFavorite': r.read<int>('is_favorite'),
              'reviewStatus': r.read<String>('review_status'),
            },
          )
          .toList(),
      'adhkar_progress': adhkarProgress
          .map(
            (r) => <String, dynamic>{
              'itemId': r.read<String>('item_id'),
              'localDate': r.read<String>('local_date'),
              'count': r.read<int>('count'),
              'updatedAt': r.read<String>('updated_at'),
            },
          )
          .toList(),

      'recitation_sessions': recitationSessions
          .map(
            (r) => <String, dynamic>{
              'sessionId': r.read<String>('session_id'),
              'surahNumber': r.read<int>('surah_number'),
              'startAyah': r.read<int>('start_ayah'),
              'endAyah': r.read<int>('end_ayah'),
              'transcript': r.read<String>('transcript'),
              'rating': r.read<String>('rating'),
              'startedAt': r.read<String>('started_at'),
              'completedAt': r.read<String>('completed_at'),
            },
          )
          .toList(),
      'recitation_mistakes': recitationMistakes
          .map(
            (r) => <String, dynamic>{
              'mistakeId': r.read<String>('mistake_id'),
              'sessionId': r.read<String>('session_id'),
              'surahNumber': r.read<int>('surah_number'),
              'ayahNumber': r.read<int>('ayah_number'),
              'expectedText': r.read<String>('expected_text'),
              'recognizedText': r.read<String>('recognized_text'),
              'mistakeKind': r.read<String>('mistake_kind'),
              'confirmedAt': r.read<String>('confirmed_at'),
            },
          )
          .toList(),
      'review_schedule': reviewSchedule
          .map(
            (r) => <String, dynamic>{
              'scheduleId': r.read<String>('schedule_id'),
              'surahNumber': r.read<int>('surah_number'),
              'ayahNumber': r.read<int>('ayah_number'),
              'dueAt': r.read<String>('due_at'),
              'intervalDays': r.read<int>('interval_days'),
              'repetitions': r.read<int>('repetitions'),
              'easeFactor': r.read<double>('ease_factor'),
              'lastRating': r.read<String>('last_rating'),
              'updatedAt': r.read<String>('updated_at'),
            },
          )
          .toList(),
      'activity_points': activityEvents
          .map(
            (r) => <String, dynamic>{
              'eventId': r.read<String>('event_id'),
              'eventType': r.read<String>('event_type'),
              'reference': r.read<String>('reference'),
              'points': r.read<int>('points'),
              'createdAt': r.read<String>('created_at'),
            },
          )
          .toList(),
    };

    final envelope = <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'sha256': calculatePayloadSha256(payload),
      'payload': payload,
    };

    return jsonEncode(envelope);
  }

  /// Validates and restores a previously exported backup JSON idempotently
  /// inside a single Drift transaction without deleting reference content.
  Future<BackupRestoreSummary> restoreBackupJson(String rawJson) async {
    final Object? decodedRaw;
    try {
      decodedRaw = jsonDecode(rawJson);
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Invalid backup JSON: $e');
    }

    if (decodedRaw is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }

    final schemaVersion = decodedRaw['schemaVersion'];
    if (schemaVersion != 1 && schemaVersion != currentSchemaVersion) {
      throw FormatException(
        'Unsupported backup schemaVersion: $schemaVersion.',
      );
    }

    final exportedAtUtc = decodedRaw['exportedAtUtc'];
    if (exportedAtUtc is! String ||
        exportedAtUtc.trim().isEmpty ||
        DateTime.tryParse(exportedAtUtc) == null) {
      throw const FormatException('Invalid or missing exportedAtUtc.');
    }

    final expectedSha = decodedRaw['sha256'];
    if (expectedSha is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(expectedSha)) {
      throw const FormatException('Invalid or missing sha256 checksum.');
    }

    final payload = decodedRaw['payload'];
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Backup payload must be a JSON object.');
    }

    final actualSha = calculatePayloadSha256(payload);
    if (actualSha.toLowerCase() != expectedSha.toLowerCase()) {
      throw const FormatException(
        'Backup checksum mismatch: payload is corrupted or modified.',
      );
    }

    final settingsMap = _requireMap(payload, 'local_settings');
    final locale = _requireString(settingsMap, 'locale');
    final themeMode = _requireString(settingsMap, 'themeMode');
    if (!['ar', 'en'].contains(locale)) {
      throw FormatException('Unsupported locale in backup: $locale');
    }
    if (!['system', 'light', 'dark'].contains(themeMode)) {
      throw FormatException('Unsupported themeMode in backup: $themeMode');
    }

    final positionMap = _requireMap(payload, 'reading_positions');
    final surahNumber = _requireInt(positionMap, 'surahNumber');
    final ayahNumber = _requireInt(positionMap, 'ayahNumber');
    final readingMode = _requireString(positionMap, 'readingMode');
    if (surahNumber < 1 || surahNumber > 114 || ayahNumber < 1) {
      throw FormatException(
        'Invalid reading position $surahNumber:$ayahNumber in backup.',
      );
    }

    final bookmarks = _requireMapList(payload, 'quran_bookmarks');
    final notes = _requireMapList(payload, 'quran_notes');
    final memProgress = _requireMapList(payload, 'memorization_progress');
    final memSessions = _requireMapList(payload, 'memorization_sessions');
    final customAdhkar = _requireMapList(payload, 'adhkar_items');
    final favoriteMetadata = _requireMapList(payload, 'adhkar_item_metadata');
    final adhkarProgress = _requireMapList(payload, 'adhkar_progress');
    final activityPoints = _requireMapList(payload, 'activity_points');
    final recitationSessions = schemaVersion == 1
        ? <Map<String, dynamic>>[]
        : _requireMapList(payload, 'recitation_sessions');
    final recitationMistakes = schemaVersion == 1
        ? <Map<String, dynamic>>[]
        : _requireMapList(payload, 'recitation_mistakes');
    final reviewSchedule = schemaVersion == 1
        ? <Map<String, dynamic>>[]
        : _requireMapList(payload, 'review_schedule');
    final rawReminderConfigsValue = payload['local_reminder_configs_json'];
    if (rawReminderConfigsValue != null && rawReminderConfigsValue is! String) {
      throw const FormatException('Invalid local reminder configuration data.');
    }
    final String? rawReminderConfigs = rawReminderConfigsValue as String?;
    if (rawReminderConfigs is String) {
      try {
        final reminderConfigs = jsonDecode(rawReminderConfigs);
        if (reminderConfigs is! List<Object?> ||
            reminderConfigs.any((entry) => entry is! Map<Object?, Object?>)) {
          throw const FormatException(
            'Reminder configuration must be a JSON list of objects.',
          );
        }
      } on FormatException {
        throw const FormatException(
          'Invalid local reminder configuration JSON.',
        );
      }
    }

    await db.transaction(() async {
      if (rawReminderConfigs == null) {
        await db.customStatement('DELETE FROM app_metadata WHERE key = ?', [
          localReminderMetadataKey,
        ]);
      } else {
        await db.saveMetadata(
          key: localReminderMetadataKey,
          value: rawReminderConfigs,
        );
      }
      await db
          .into(db.localSettings)
          .insertOnConflictUpdate(
            LocalSettingsCompanion(
              id: const Value(1),
              locale: Value(locale),
              themeMode: Value(themeMode),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );

      await db
          .into(db.readingPositions)
          .insertOnConflictUpdate(
            ReadingPositionsCompanion(
              id: const Value(1),
              surahNumber: Value(surahNumber),
              ayahNumber: Value(ayahNumber),
              readingMode: Value(readingMode),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );

      for (final row in bookmarks) {
        await db.customStatement(
          '''INSERT INTO quran_bookmarks(id, surah_number, ayah_number, created_at)
             VALUES(?, ?, ?, ?)
             ON CONFLICT(surah_number, ayah_number) DO UPDATE SET
               created_at = excluded.created_at''',
          [
            _requireString(row, 'id'),
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'ayahNumber'),
            _requireString(row, 'createdAt'),
          ],
        );
      }

      for (final row in notes) {
        await db.customStatement(
          '''INSERT INTO quran_notes(id, surah_number, ayah_number, note, created_at, updated_at)
             VALUES(?, ?, ?, ?, ?, ?)
             ON CONFLICT(id) DO UPDATE SET
               surah_number = excluded.surah_number,
               ayah_number = excluded.ayah_number,
               note = excluded.note,
               updated_at = excluded.updated_at''',
          [
            _requireString(row, 'id'),
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'ayahNumber'),
            _requireString(row, 'note'),
            _requireString(row, 'createdAt'),
            _requireString(row, 'updatedAt'),
          ],
        );
      }

      for (final row in memProgress) {
        await db.customStatement(
          '''INSERT INTO memorization_progress(surah_number, ayah_number, status, updated_at)
             VALUES(?, ?, ?, ?)
             ON CONFLICT(surah_number, ayah_number) DO UPDATE SET
               status = excluded.status,
               updated_at = excluded.updated_at''',
          [
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'ayahNumber'),
            _requireString(row, 'status'),
            _requireString(row, 'updatedAt'),
          ],
        );
      }

      for (final row in memSessions) {
        await db.customStatement(
          '''INSERT INTO memorization_sessions(id, surah_number, start_ayah, end_ayah, outcome, notes, started_at, completed_at)
             VALUES(?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(id) DO UPDATE SET
               surah_number = excluded.surah_number,
               start_ayah = excluded.start_ayah,
               end_ayah = excluded.end_ayah,
               outcome = excluded.outcome,
               notes = excluded.notes,
               started_at = excluded.started_at,
               completed_at = excluded.completed_at''',
          [
            _requireString(row, 'id'),
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'startAyah'),
            _requireInt(row, 'endAyah'),
            _requireString(row, 'outcome'),
            (row['notes'] as String?) ?? '',
            _requireString(row, 'startedAt'),
            _requireString(row, 'completedAt'),
          ],
        );
      }

      for (final row in customAdhkar) {
        final itemId = _requireString(row, 'id');
        final categoryId = _requireString(row, 'categoryId');
        await db.customStatement(
          'INSERT OR IGNORE INTO adhkar_categories(id, name_ar, name_en) VALUES(?, ?, ?)',
          [
            categoryId,
            categoryId == 'personal' ? 'أذكاري' : categoryId,
            categoryId == 'personal' ? 'My adhkar' : categoryId,
          ],
        );
        await db.customStatement(
          '''INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at)
             VALUES(?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(id) DO UPDATE SET
               category_id = excluded.category_id,
               text_ar = excluded.text_ar,
               target_count = excluded.target_count,
               source_reference = excluded.source_reference,
               source_verified = excluded.source_verified''',
          [
            itemId,
            categoryId,
            _requireString(row, 'textArabic'),
            _requireInt(row, 'targetCount'),
            _requireString(row, 'sourceReference'),
            (row['sourceVerified'] as int?) ?? 0,
            _requireString(row, 'createdAt'),
          ],
        );
        await db.customStatement(
          '''INSERT OR IGNORE INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status)
             VALUES(?, 'manual', 'local', 9999, 0, 'unreviewed')''',
          [itemId],
        );
      }

      for (final row in favoriteMetadata) {
        final itemId = _requireString(row, 'itemId');
        final exists = await db
            .customSelect(
              'SELECT id FROM adhkar_items WHERE id = ?',
              variables: [Variable.withString(itemId)],
            )
            .get();
        if (exists.isEmpty) {
          continue;
        }
        await db.customStatement(
          '''INSERT INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status)
             VALUES(?, ?, ?, ?, ?, ?)
             ON CONFLICT(item_id) DO UPDATE SET
               is_favorite = excluded.is_favorite''',
          [
            itemId,
            (row['sourceDataset'] as String?) ?? 'manual',
            (row['sourceVersion'] as String?) ?? 'local',
            (row['sortOrder'] as int?) ?? 0,
            (row['isFavorite'] as int?) ?? 1,
            (row['reviewStatus'] as String?) ?? 'unreviewed',
          ],
        );
      }

      for (final row in adhkarProgress) {
        final itemId = _requireString(row, 'itemId');
        final exists = await db
            .customSelect(
              'SELECT id FROM adhkar_items WHERE id = ?',
              variables: [Variable.withString(itemId)],
            )
            .get();
        if (exists.isEmpty) {
          continue;
        }
        await db.customStatement(
          '''INSERT INTO adhkar_progress(item_id, local_date, count, updated_at)
             VALUES(?, ?, ?, ?)
             ON CONFLICT(item_id, local_date) DO UPDATE SET
               count = excluded.count,
               updated_at = excluded.updated_at''',
          [
            itemId,
            _requireString(row, 'localDate'),
            _requireInt(row, 'count'),
            _requireString(row, 'updatedAt'),
          ],
        );
      }


      for (final row in recitationSessions) {
        await db.customStatement(
          '''INSERT INTO recitation_sessions
             (session_id, surah_number, start_ayah, end_ayah, transcript, rating, started_at, completed_at)
             VALUES(?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(session_id) DO UPDATE SET
               surah_number = excluded.surah_number,
               start_ayah = excluded.start_ayah,
               end_ayah = excluded.end_ayah,
               transcript = excluded.transcript,
               rating = excluded.rating,
               started_at = excluded.started_at,
               completed_at = excluded.completed_at''',
          [
            _requireString(row, 'sessionId'),
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'startAyah'),
            _requireInt(row, 'endAyah'),
            _requireString(row, 'transcript'),
            _requireString(row, 'rating'),
            _requireString(row, 'startedAt'),
            _requireString(row, 'completedAt'),
          ],
        );
      }

      for (final row in recitationMistakes) {
        await db.customStatement(
          '''INSERT INTO recitation_mistakes
             (mistake_id, session_id, surah_number, ayah_number, expected_text, recognized_text, mistake_kind, confirmed_at)
             VALUES(?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(mistake_id) DO UPDATE SET
               session_id = excluded.session_id,
               surah_number = excluded.surah_number,
               ayah_number = excluded.ayah_number,
               expected_text = excluded.expected_text,
               recognized_text = excluded.recognized_text,
               mistake_kind = excluded.mistake_kind,
               confirmed_at = excluded.confirmed_at''',
          [
            _requireString(row, 'mistakeId'),
            _requireString(row, 'sessionId'),
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'ayahNumber'),
            _requireString(row, 'expectedText'),
            _requireString(row, 'recognizedText'),
            _requireString(row, 'mistakeKind'),
            _requireString(row, 'confirmedAt'),
          ],
        );
      }

      for (final row in reviewSchedule) {
        await db.customStatement(
          '''INSERT INTO review_schedule
             (schedule_id, surah_number, ayah_number, due_at, interval_days, repetitions, ease_factor, last_rating, updated_at)
             VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(surah_number, ayah_number) DO UPDATE SET
               schedule_id = excluded.schedule_id,
               due_at = excluded.due_at,
               interval_days = excluded.interval_days,
               repetitions = excluded.repetitions,
               ease_factor = excluded.ease_factor,
               last_rating = excluded.last_rating,
               updated_at = excluded.updated_at''',
          [
            _requireString(row, 'scheduleId'),
            _requireInt(row, 'surahNumber'),
            _requireInt(row, 'ayahNumber'),
            _requireString(row, 'dueAt'),
            _requireInt(row, 'intervalDays'),
            _requireInt(row, 'repetitions'),
            _requireDouble(row, 'easeFactor'),
            _requireString(row, 'lastRating'),
            _requireString(row, 'updatedAt'),
          ],
        );
      }

      for (final row in activityPoints) {
        await db.customStatement(
          '''INSERT INTO activity_events(event_id, event_type, reference, points, created_at)
             VALUES(?, ?, ?, ?, ?)
             ON CONFLICT(event_id) DO UPDATE SET
               event_type = excluded.event_type,
               reference = excluded.reference,
               points = excluded.points,
               created_at = excluded.created_at''',
          [
            _requireString(row, 'eventId'),
            _requireString(row, 'eventType'),
            _requireString(row, 'reference'),
            _requireInt(row, 'points'),
            _requireString(row, 'createdAt'),
          ],
        );
      }
    });

    return BackupRestoreSummary(
      bookmarksCount: bookmarks.length,
      notesCount: notes.length,
      memorizationProgressCount: memProgress.length,
      memorizationSessionsCount: memSessions.length,
      customAdhkarCount: customAdhkar.length,
      favoriteAdhkarCount: favoriteMetadata.length,
      adhkarProgressCount: adhkarProgress.length,
      activityPointsCount: activityPoints.length,
      recitationSessionsCount: recitationSessions.length,
      recitationMistakesCount: recitationMistakes.length,
      reviewScheduleCount: reviewSchedule.length,
    );
  }

  /// Wipes all user-owned data and resets settings/reading position to defaults
  /// inside a single transaction while preserving imported Quran and reference
  /// adhkar datasets.
  Future<void> wipeUserData() async {
    await db.transaction(() async {
      await db.customStatement('DELETE FROM quran_bookmarks');
      await db.customStatement('DELETE FROM quran_notes');
      await db.customStatement('DELETE FROM memorization_progress');
      await db.customStatement('DELETE FROM memorization_sessions');
      await db.customStatement('DELETE FROM recitation_mistakes');
      await db.customStatement('DELETE FROM review_schedule');
      await db.customStatement('DELETE FROM recitation_sessions');
      await db.customStatement('DELETE FROM adhkar_progress');
      await db.customStatement('DELETE FROM activity_events');
      await db.customStatement('DELETE FROM app_metadata WHERE key = ?', [
        localReminderMetadataKey,
      ]);

      await db.customStatement('''DELETE FROM adhkar_items
           WHERE (id LIKE 'custom-%'
                  OR category_id = 'personal'
                  OR id IN (
                    SELECT item_id FROM adhkar_item_metadata
                    WHERE source_dataset = 'manual'
                  ))
             AND id NOT LIKE 'opendua-%' ''');

      await db.customStatement(
        'UPDATE adhkar_item_metadata SET is_favorite = 0 WHERE is_favorite != 0',
      );

      await db
          .into(db.localSettings)
          .insertOnConflictUpdate(
            LocalSettingsCompanion(
              id: const Value(1),
              locale: const Value('ar'),
              themeMode: const Value('system'),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );

      await db
          .into(db.readingPositions)
          .insertOnConflictUpdate(
            ReadingPositionsCompanion(
              id: const Value(1),
              surahNumber: const Value(1),
              ayahNumber: const Value(1),
              readingMode: const Value('surah'),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
    });
  }

  static Map<String, dynamic> _requireMap(
    Map<String, dynamic> parent,
    String key,
  ) {
    final value = parent[key];
    if (value is! Map<String, dynamic>) {
      throw FormatException('Missing or invalid object for "$key".');
    }
    return value;
  }

  static List<Map<String, dynamic>> _requireMapList(
    Map<String, dynamic> parent,
    String key,
  ) {
    final value = parent[key];
    if (value is! List) {
      throw FormatException('Missing or invalid list for "$key".');
    }
    final result = <Map<String, dynamic>>[];
    for (final item in value) {
      if (item is! Map<String, dynamic>) {
        throw FormatException('Invalid item in "$key" list.');
      }
      result.add(item);
    }
    return result;
  }


  static double _requireDouble(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! num) {
      throw FormatException('Missing or invalid number for "$key".');
    }
    return value.toDouble();
  }

  static String _requireString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String) {
      throw FormatException('Missing or invalid string for "$key".');
    }
    return value;
  }

  static int _requireInt(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! int) {
      throw FormatException('Missing or invalid integer for "$key".');
    }
    return value;
  }
}
