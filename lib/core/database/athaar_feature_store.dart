import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';

/// Computes the deterministic checksum for the ordered Quran import payload.
/// The manifest is intentionally excluded so it can contain this checksum.
String calculateQuranPayloadSha256(Map<String, dynamic> decoded) {
  final payload = <String, dynamic>{
    'surahs': decoded['surahs'],
    'ayahs': decoded['ayahs'],
  };
  return sha256.convert(utf8.encode(jsonEncode(payload))).toString();
}

final athaarFeatureStoreProvider = Provider<AthaarFeatureStore>(
  (ref) => AthaarFeatureStore(ref.watch(appDatabaseProvider)),
);

class AthaarFeatureStore {
  AthaarFeatureStore(this.db);
  final AppDatabase db;

  String _id() {
    final random = Random.secure();
    final chars = List<int>.generate(16, (_) => random.nextInt(256));
    chars[6] = (chars[6] & 0x0f) | 0x40;
    chars[8] = (chars[8] & 0x3f) | 0x80;
    final hex = chars.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  String get _now => DateTime.now().toUtc().toIso8601String();
  String get _today =>
      DateTime.now().toLocal().toIso8601String().substring(0, 10);

  Future<bool> get hasQuranDataset async =>
      (await db
              .customSelect(
                'SELECT id FROM quran_content_manifest WHERE id = 1',
              )
              .get())
          .isNotEmpty;

  Future<Map<String, Object?>?> get quranManifest async {
    final rows = await db
        .customSelect('SELECT * FROM quran_content_manifest WHERE id = 1')
        .get();
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.first;
    return {
      'source': row.read<String>('source'),
      'source_url': row.read<String>('source_url'),
      'edition': row.read<String>('edition'),
      'version': row.read<String>('version'),
      'sha256': row.read<String>('sha256'),
      'license_notice': row.read<String>('license_notice'),
      'ayah_count': row.read<int>('ayah_count'),
    };
  }

  Future<int> get ayahCount async =>
      (await db.customSelect('SELECT COUNT(*) AS c FROM quran_ayahs').get())
          .first
          .read<int>('c');

  Future<int> get surahCount async =>
      (await db.customSelect('SELECT COUNT(*) AS c FROM quran_surahs').get())
          .first
          .read<int>('c');

  Future<List<Map<String, Object?>>> listSurahs() async {
    final rows = await db
        .customSelect('SELECT * FROM quran_surahs ORDER BY surah_number')
        .get();
    return rows
        .map(
          (r) => <String, Object?>{
            'number': r.read<int>('surah_number'),
            'name': r.read<String>('name_arabic'),
            'transliteration': r.read<String>('name_transliteration'),
            'ayah_count': r.read<int>('ayah_count'),
          },
        )
        .toList();
  }

  Future<List<Map<String, Object?>>> searchAyahs(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return [];
    }
    final rows = await db
        .customSelect(
          '''SELECT a.surah_number, a.ayah_number, a.text_uthmani, s.name_arabic
         FROM quran_ayahs a JOIN quran_surahs s USING(surah_number)
         WHERE a.normalized_text LIKE ? ORDER BY a.surah_number, a.ayah_number LIMIT 100''',
          variables: [Variable.withString('%$trimmed%')],
        )
        .get();
    return rows
        .map(
          (r) => <String, Object?>{
            'surah_number': r.read<int>('surah_number'),
            'ayah_number': r.read<int>('ayah_number'),
            'text': r.read<String>('text_uthmani'),
            'surah_name': r.read<String>('name_arabic'),
          },
        )
        .toList();
  }

  Future<List<Map<String, Object?>>> getSurahAyahs(int surah) async {
    final rows = await db
        .customSelect(
          'SELECT ayah_number, text_uthmani FROM quran_ayahs WHERE surah_number = ? ORDER BY ayah_number',
          variables: [Variable.withInt(surah)],
        )
        .get();
    return rows
        .map(
          (r) => <String, Object?>{
            'number': r.read<int>('ayah_number'),
            'text': r.read<String>('text_uthmani'),
          },
        )
        .toList();
  }

  Future<Map<String, Object?>?> getAyahForShare(int surah, int ayah) async {
    final rows = await db
        .customSelect(
          '''SELECT a.text_uthmani, s.name_arabic
         FROM quran_ayahs a JOIN quran_surahs s USING(surah_number)
         WHERE a.surah_number = ? AND a.ayah_number = ?''',
          variables: [Variable.withInt(surah), Variable.withInt(ayah)],
        )
        .get();
    if (rows.isEmpty) {
      return null;
    }
    return {
      'text': rows.single.read<String>('text_uthmani'),
      'surah_name': rows.single.read<String>('name_arabic'),
      'surah': surah,
      'ayah': ayah,
    };
  }

  Future<ReadingPosition?> getReadingPosition() => db.getReadingPosition();

  Future<void> saveReadingPosition(
    int surah,
    int ayah, {
    String readingMode = 'surah',
  }) => db.saveReadingPosition(
    surahNumber: surah,
    ayahNumber: ayah,
    readingMode: readingMode,
  );

  Future<void> addBookmark(int surah, int ayah) => db.customStatement(
    'INSERT OR IGNORE INTO quran_bookmarks(id, surah_number, ayah_number, created_at) VALUES(?, ?, ?, ?)',
    [_id(), surah, ayah, _now],
  );

  Future<List<Map<String, Object?>>> listBookmarks() async {
    final rows = await db
        .customSelect(
          'SELECT b.surah_number, b.ayah_number, s.name_arabic FROM quran_bookmarks b LEFT JOIN quran_surahs s USING(surah_number) ORDER BY b.created_at DESC',
        )
        .get();
    return rows
        .map(
          (r) => <String, Object?>{
            'surah': r.read<int>('surah_number'),
            'ayah': r.read<int>('ayah_number'),
            'name': r.readNullable<String>('name_arabic') ?? 'سورة',
          },
        )
        .toList();
  }

  Future<void> saveNote(int surah, int ayah, String note) async {
    final existing = await db
        .customSelect(
          'SELECT id FROM quran_notes WHERE surah_number = ? AND ayah_number = ?',
          variables: [Variable.withInt(surah), Variable.withInt(ayah)],
        )
        .get();
    if (existing.isEmpty) {
      await db.customStatement(
        'INSERT INTO quran_notes(id, surah_number, ayah_number, note, created_at, updated_at) VALUES(?, ?, ?, ?, ?, ?)',
        [_id(), surah, ayah, note, _now, _now],
      );
    } else {
      await db.customStatement(
        'UPDATE quran_notes SET note = ?, updated_at = ? WHERE id = ?',
        [note, _now, existing.first.read<String>('id')],
      );
    }
  }

  Future<void> createAdhkarItem({
    required String textArabic,
    required int targetCount,
    required String sourceReference,
  }) async {
    if (textArabic.trim().isEmpty || sourceReference.trim().isEmpty) {
      throw ArgumentError('Text and source reference are required.');
    }
    if (targetCount < 1 || targetCount > 10000) {
      throw RangeError.range(targetCount, 1, 10000, 'targetCount');
    }
    const categoryId = 'personal';
    await db.customStatement(
      'INSERT OR IGNORE INTO adhkar_categories(id, name_ar, name_en) VALUES(?, ?, ?)',
      [categoryId, 'أذكاري', 'My adhkar'],
    );
    final itemId = _id();
    await db.customStatement(
      'INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at) VALUES(?, ?, ?, ?, ?, 0, ?)',
      [
        itemId,
        categoryId,
        textArabic.trim(),
        targetCount,
        sourceReference.trim(),
        _now,
      ],
    );
    await db.customStatement(
      "INSERT INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status) VALUES(?, 'manual', 'local', 9999, 0, 'unreviewed')",
      [itemId],
    );
  }

  Future<List<Map<String, Object?>>> listAdhkar() async {
    final rows = await db
        .customSelect(
          '''SELECT i.id, i.text_ar, i.target_count, i.source_reference, i.source_verified,
         COALESCE(p.count, 0) AS today_count, i.category_id,
         c.name_ar AS category_name,
         COALESCE(m.is_favorite, 0) AS is_favorite,
         COALESCE(m.review_status, 'unreviewed') AS review_status
         FROM adhkar_items i
         JOIN adhkar_categories c ON c.id = i.category_id
         LEFT JOIN adhkar_item_metadata m ON m.item_id = i.id
         LEFT JOIN adhkar_progress p ON p.item_id = i.id AND p.local_date = ?
         ORDER BY COALESCE(m.sort_order, 9999), i.created_at''',
          variables: [Variable.withString(_today)],
        )
        .get();
    return rows
        .map(
          (r) => <String, Object?>{
            'id': r.read<String>('id'),
            'text': r.read<String>('text_ar'),
            'target': r.read<int>('target_count'),
            'source': r.read<String>('source_reference'),
            'verified': r.read<int>('source_verified') == 1,
            'category_id': r.read<String>('category_id'),
            'category': r.read<String>('category_name'),
            'favorite': r.read<int>('is_favorite') == 1,
            'review_status': r.read<String>('review_status'),
            'count': r.read<int>('today_count'),
          },
        )
        .toList();
  }

  Future<void> incrementAdhkar(String id) async {
    await db.transaction(() async {
      final rows = await db
          .customSelect(
            'SELECT count FROM adhkar_progress WHERE item_id = ? AND local_date = ?',
            variables: [Variable.withString(id), Variable.withString(_today)],
          )
          .get();
      final count = rows.isEmpty ? 0 : rows.first.read<int>('count');
      await db.customStatement(
        '''INSERT INTO adhkar_progress(item_id, local_date, count, updated_at) VALUES(?, ?, ?, ?)
           ON CONFLICT(item_id, local_date) DO UPDATE SET count = excluded.count, updated_at = excluded.updated_at''',
        [id, _today, count + 1, _now],
      );
    });
  }

  Future<void> importBundledAdhkar(String sourceJson) async {
    final decoded = jsonDecode(sourceJson) as Map<String, dynamic>;
    if (decoded['schemaVersion'] != 1 || decoded['source'] != 'Quran') {
      throw const FormatException('Unsupported adhkar seed manifest.');
    }
    final entries = (decoded['entries'] as List).cast<Map<String, dynamic>>();
    await db.transaction(() async {
      for (final entry in entries) {
        final id = entry['id'] as String;
        final categoryId = entry['categoryId'] as String;
        final categoryAr = entry['categoryAr'] as String;
        final categoryEn = entry['categoryEn'] as String;
        final surah = entry['surah'] as int;
        final ayahStart = entry['ayahStart'] as int;
        final ayahEnd = entry['ayahEnd'] as int;
        final target = entry['target'] as int;
        final order = entry['order'] as int;
        if (ayahStart < 1 || ayahEnd < ayahStart || target < 1) {
          throw FormatException('Invalid Quran range in adhkar seed: $id');
        }
        final sourceRows = await db
            .customSelect(
              '''SELECT a.ayah_number, a.text_uthmani, s.name_arabic
             FROM quran_ayahs a JOIN quran_surahs s USING(surah_number)
             WHERE a.surah_number = ? AND a.ayah_number BETWEEN ? AND ?
             ORDER BY a.ayah_number''',
              variables: [
                Variable.withInt(surah),
                Variable.withInt(ayahStart),
                Variable.withInt(ayahEnd),
              ],
            )
            .get();
        if (sourceRows.length != ayahEnd - ayahStart + 1) {
          throw FormatException(
            'Missing Quran range $surah:$ayahStart-$ayahEnd in adhkar seed.',
          );
        }
        final text = sourceRows
            .map((row) => row.read<String>('text_uthmani'))
            .join(' ');
        final surahName = sourceRows.first.read<String>('name_arabic');
        await db.customStatement(
          'INSERT OR IGNORE INTO adhkar_categories(id, name_ar, name_en) VALUES(?, ?, ?)',
          [categoryId, categoryAr, categoryEn],
        );
        await db.customStatement(
          '''INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at)
             VALUES(?, ?, ?, ?, ?, 0, ?)
             ON CONFLICT(id) DO UPDATE SET
               category_id = excluded.category_id,
               text_ar = excluded.text_ar,
               target_count = excluded.target_count,
               source_reference = excluded.source_reference,
               source_verified = 1''',
          [
            id,
            categoryId,
            text,
            target,
            'القرآن الكريم — سورة $surahName، الآيات $ayahStart-$ayahEnd',
            _now,
          ],
        );
        await db.customStatement(
          '''INSERT INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status)
             VALUES(?, 'Tanzil Quran text', 'Uthmani v1.1', ?, 0, 'reviewed')
             ON CONFLICT(item_id) DO UPDATE SET
               source_dataset = excluded.source_dataset,
               source_version = excluded.source_version,
               sort_order = excluded.sort_order,
               review_status = excluded.review_status''',
          [id, order],
        );
      }
    });
  }

  /// Imports the pinned OpenDua catalogue into the offline Drift store.
  /// Each recitation variant is stored separately with its own repetition count.
  Future<int> importOpenDuaCatalogue(Map<String, dynamic> decoded) async {
    final counts = decoded['counts'];
    if (decoded['dataVersion'] != '0.0.4' ||
        counts is! Map<String, dynamic> ||
        counts['entries'] != 267 ||
        decoded['entries'] is! List ||
        decoded['chapters'] is! List) {
      throw const FormatException(
        'Unsupported OpenDua catalogue version or shape.',
      );
    }

    const categoryNames = <String, String>{
      'morning-and-evening': 'أذكار الصباح والمساء',
      'sleep-and-waking': 'أذكار النوم والاستيقاظ',
      'prayer-and-the-masjid': 'أذكار الصلاة والمسجد',
      'wudu-and-purification': 'أذكار الطهارة والوضوء',
      'home-and-family': 'أذكار الأسرة والحياة الزوجية',
      'food-and-drink': 'أذكار الطعام والشراب',
      'travel': 'أذكار السفر',
      'protection-and-refuge': 'الاستعاذة والحفظ',
      'forgiveness-and-repentance': 'الاستغفار والتوبة',
      'dhikr-and-praise': 'ذكر الله والثناء عليه',
      'illness-and-healing': 'أذكار المرض والشفاء',
      'gatherings-and-greetings': 'أذكار المجالس والتحية',
      'knowledge-and-guidance': 'أذكار العلم والهداية',
      'provision-and-debt': 'الرزق وقضاء الدين',
      'hajj-and-umrah': 'أذكار الحج والعمرة',
      'weather-and-nature': 'أذكار المطر والرياح',
    };

    final chapters = <String, Map<String, dynamic>>{
      for (final value in (decoded['chapters'] as List))
        if (value is Map<String, dynamic>) value['id'] as String: value,
    };
    var imported = 0;

    await db.transaction(() async {
      final coreRows = await db
          .customSelect(
            "SELECT id, category_id, text_ar FROM adhkar_items WHERE id LIKE 'core-%'",
          )
          .get();
      final coreIdBySourceKey = <String, String>{};
      final coreIdsByText = <String, List<Map<String, String>>>{};
      for (final row in coreRows) {
        final coreId = row.read<String>('id');
        final categoryId = row.read<String>('category_id');
        final textAr = row.read<String>('text_ar').trim();
        coreIdsByText.putIfAbsent(textAr, () => <Map<String, String>>[]).add({
          'id': coreId,
          'categoryId': categoryId,
        });
        final entryIndex = coreId.indexOf('entry-');
        if (entryIndex != -1) {
          coreIdBySourceKey.putIfAbsent(
            coreId.substring(entryIndex),
            () => coreId,
          );
        }
      }

      const coreCategoriesByOpenDuaTag = <String, Set<String>>{
        'morning-and-evening': {'morning', 'evening'},
        'sleep-and-waking': {'sleep', 'waking'},
        'prayer-and-the-masjid': {'after_prayer', 'masjid'},
        'food-and-drink': {'food'},
        'travel': {'travel'},
      };

      for (final rawEntry in decoded['entries'] as List) {
        if (rawEntry is! Map<String, dynamic>) continue;
        final entry = rawEntry;
        final tagsRaw = entry['tags'];
        final tags = tagsRaw is List
            ? tagsRaw.whereType<String>().toList()
            : <String>[];
        final tag = tags.isEmpty ? 'general' : tags.first;
        final categoryId = 'opendua-$tag';
        final categoryAr = categoryNames[tag] ?? 'أذكار متنوعة';
        final chapter = chapters[entry['chapterId']];
        final chapterTitle = chapter?['title']?.toString() ?? 'أذكار متنوعة';
        final sourceNumber = entry['sourceReference']?.toString() ?? '';
        final source =
            'حصن المسلم، $chapterTitle${sourceNumber.isEmpty ? '' : ' — رقم $sourceNumber'}';
        final entryId = entry['id']?.toString() ?? '';
        if (entryId.isEmpty) continue;

        await db.customStatement(
          'INSERT OR IGNORE INTO adhkar_categories(id, name_ar, name_en) VALUES(?, ?, ?)',
          [categoryId, categoryAr, tag],
        );

        final legacyId = 'opendua-$entryId';
        final legacyMetadata = await db
            .customSelect(
              'SELECT is_favorite FROM adhkar_item_metadata WHERE item_id = ?',
              variables: [Variable.withString(legacyId)],
            )
            .get();
        final legacyFavorite =
            legacyMetadata.isNotEmpty &&
            legacyMetadata.first.read<int>('is_favorite') == 1;
        final legacyProgress = await db
            .customSelect(
              'SELECT local_date, count, updated_at FROM adhkar_progress WHERE item_id = ?',
              variables: [Variable.withString(legacyId)],
            )
            .get();

        final recitations = <Map<String, Object?>>[];
        void collectRecitationItems(Object? stepsValue, String variationId) {
          if (stepsValue is! List) return;
          var itemIndex = 0;
          for (final rawStep in stepsValue) {
            if (rawStep is! Map<String, dynamic> ||
                rawStep['type'] != 'recitation') {
              continue;
            }
            final items = rawStep['items'];
            if (items is! List) {
              final arabic = rawStep['arabic'];
              if (arabic is String && arabic.trim().isNotEmpty) {
                recitations.add({
                  'id': 'opendua-$entryId-$variationId-step-$itemIndex',
                  'text': arabic.trim(),
                  'count': 1,
                  'index': recitations.length,
                });
              }
              continue;
            }
            for (final rawItem in items) {
              if (rawItem is! Map<String, dynamic>) continue;
              final dua = rawItem['dua'];
              if (dua is! Map<String, dynamic>) continue;
              final arabic = dua['arabic'];
              if (arabic is! String ||
                  arabic.trim().isEmpty ||
                  !RegExp(r'[\u0600-\u06FF]').hasMatch(arabic)) {
                continue;
              }
              final duaId = dua['id']?.toString() ?? 'item-$itemIndex';
              final times = rawItem['times'];
              recitations.add({
                'id': 'opendua-$entryId-$variationId-$duaId',
                'text': arabic.trim(),
                'count': times is int && times > 0 ? times : 1,
                'index': recitations.length,
              });
              itemIndex++;
            }
          }
        }

        final variations = entry['variations'];
        if (variations is List) {
          var variationIndex = 0;
          for (final rawVariation in variations) {
            if (rawVariation is! Map<String, dynamic>) continue;
            final variationId =
                rawVariation['id']?.toString() ?? 'variation-$variationIndex';
            collectRecitationItems(rawVariation['steps'], variationId);
            variationIndex++;
          }
        } else {
          collectRecitationItems(entry['steps'], 'default');
        }

        for (final recitation in recitations) {
          final itemId = recitation['id']! as String;
          final text = recitation['text']! as String;
          final targetCount = recitation['count']! as int;
          final itemIndex = recitation['index']! as int;
          final sourceKey = itemId.startsWith('opendua-')
              ? itemId.substring('opendua-'.length)
              : itemId;
          final sourceMatch = coreIdBySourceKey[sourceKey];
          final compatibleCategories =
              coreCategoriesByOpenDuaTag[tag] ?? const <String>{};
          final textCandidates = (coreIdsByText[text] ?? const [])
              .where(
                (candidate) =>
                    compatibleCategories.contains(candidate['categoryId']),
              )
              .toList();
          final matchingCoreId =
              sourceMatch ??
              (textCandidates.length == 1 ? textCandidates.single['id'] : null);
          if (matchingCoreId != null) {
            final existingFav = await db
                .customSelect(
                  'SELECT is_favorite FROM adhkar_item_metadata WHERE item_id = ?',
                  variables: [Variable.withString(itemId)],
                )
                .get();
            if (existingFav.isNotEmpty &&
                existingFav.first.read<int>('is_favorite') == 1) {
              await db.customStatement(
                'UPDATE adhkar_item_metadata SET is_favorite = 1 WHERE item_id = ?',
                [matchingCoreId],
              );
            }
            final existingProgress = await db
                .customSelect(
                  'SELECT local_date, count, updated_at FROM adhkar_progress WHERE item_id = ?',
                  variables: [Variable.withString(itemId)],
                )
                .get();
            for (final progress in existingProgress) {
              await db.customStatement(
                '''INSERT INTO adhkar_progress(item_id, local_date, count, updated_at)
                   VALUES(?, ?, ?, ?)
                   ON CONFLICT(item_id, local_date) DO UPDATE SET
                     count=MAX(count, excluded.count),
                     updated_at=excluded.updated_at''',
                [
                  matchingCoreId,
                  progress.read<String>('local_date'),
                  progress.read<int>('count'),
                  progress.read<String>('updated_at'),
                ],
              );
            }
            await db.customStatement('DELETE FROM adhkar_items WHERE id = ?', [
              itemId,
            ]);
            imported++;
            continue;
          }
          final sourceOrder = (int.tryParse(sourceNumber) ?? 9999) * 100;
          await db.customStatement(
            '''INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at)
               VALUES(?, ?, ?, ?, ?, 0, ?)
               ON CONFLICT(id) DO UPDATE SET
                 category_id=excluded.category_id,
                 text_ar=excluded.text_ar,
                 target_count=excluded.target_count,
                 source_reference=excluded.source_reference,
                 source_verified=0''',
            [itemId, categoryId, text, targetCount, source, _now],
          );
          await db.customStatement(
            '''INSERT INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status)
               VALUES(?, 'OpenDua / Hisn al-Muslim', '0.0.4', ?, ?, 'unreviewed')
               ON CONFLICT(item_id) DO UPDATE SET
                 source_dataset=excluded.source_dataset,
                 source_version=excluded.source_version,
                 sort_order=excluded.sort_order,
                 review_status=excluded.review_status''',
            [
              itemId,
              sourceOrder + itemIndex,
              itemIndex == 0 && legacyFavorite ? 1 : 0,
            ],
          );
          if (itemIndex == 0) {
            for (final progress in legacyProgress) {
              await db.customStatement(
                '''INSERT INTO adhkar_progress(item_id, local_date, count, updated_at)
                   VALUES(?, ?, ?, ?)
                   ON CONFLICT(item_id, local_date) DO UPDATE SET
                     count=MAX(count, excluded.count),
                     updated_at=excluded.updated_at''',
                [
                  itemId,
                  progress.read<String>('local_date'),
                  progress.read<int>('count'),
                  progress.read<String>('updated_at'),
                ],
              );
            }
          }
          imported++;
        }
        // Remove the former combined record after migrating its progress/favorite.
        await db.customStatement('DELETE FROM adhkar_items WHERE id = ?', [
          legacyId,
        ]);
      }
    });

    if (imported < 150) {
      throw FormatException('OpenDua import unexpectedly small: $imported');
    }
    return imported;
  }

  Future<List<Map<String, Object?>>> listAdhkarCategories() async {
    final rows = await db
        .customSelect(
          'SELECT id, name_ar, name_en FROM adhkar_categories ORDER BY name_ar',
        )
        .get();
    return rows
        .map(
          (r) => <String, Object?>{
            'id': r.read<String>('id'),
            'name': r.read<String>('name_ar'),
            'name_en': r.read<String>('name_en'),
          },
        )
        .toList();
  }

  Future<void> toggleAdhkarFavorite(String id) async {
    await db.customStatement(
      'UPDATE adhkar_item_metadata SET is_favorite = CASE WHEN is_favorite = 1 THEN 0 ELSE 1 END WHERE item_id = ?',
      [id],
    );
  }

  Future<void> recordReadingCompletion(String reference) async {
    final normalized = reference.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A Quran reference is required.');
    }
    final eventId = 'reading:$normalized:$_today';
    await db.customStatement(
      "INSERT OR IGNORE INTO activity_events(event_id, event_type, reference, points, created_at) VALUES(?, 'reading_completed', ?, 1, ?)",
      [eventId, normalized, _now],
    );
  }

  /// Persists one completed recitation and only the mistakes explicitly
  /// confirmed by the learner. The self-rating, never ASR confidence, drives SM-2.
  Future<void> saveRecitationReview({
    required String sessionId,
    required int surah,
    required int startAyah,
    required int endAyah,
    required String transcript,
    required String rating,
    required DateTime startedAt,
    required List<Map<String, Object?>> confirmedMistakes,
  }) async {
    if (!const {'forgot', 'hard', 'good', 'easy'}.contains(rating)) {
      throw ArgumentError.value(rating, 'rating');
    }
    final ayahCount = await _ayahCountForSurah(surah);
    if (startAyah < 1 || endAyah < startAyah || endAyah > ayahCount) {
      throw RangeError('Invalid recitation range $surah:$startAyah-$endAyah.');
    }
    final quality = switch (rating) {
      'forgot' => 0,
      'hard' => 3,
      'good' => 4,
      'easy' => 5,
      _ => 0,
    };
    final completedAt = DateTime.now().toUtc();
    await db.transaction(() async {
      await db.customStatement(
        '''INSERT INTO recitation_sessions
           (session_id, surah_number, start_ayah, end_ayah, transcript, rating, started_at, completed_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
        [
          sessionId,
          surah,
          startAyah,
          endAyah,
          transcript,
          rating,
          startedAt.toUtc().toIso8601String(),
          completedAt.toIso8601String(),
        ],
      );

      for (final mistake in confirmedMistakes) {
        final ayah = mistake['ayah_number'] as int? ?? startAyah;
        if (ayah < startAyah || ayah > endAyah) continue;
        final kind = mistake['mistake_kind'] as String? ?? 'missing';
        if (!const {'substituted', 'missing', 'extra'}.contains(kind)) continue;
        await db.customStatement(
          '''INSERT INTO recitation_mistakes
             (mistake_id, session_id, surah_number, ayah_number, expected_text, recognized_text, mistake_kind, confirmed_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
          [
            _id(),
            sessionId,
            surah,
            ayah,
            (mistake['expected_text'] as String? ?? '').trim(),
            (mistake['recognized_text'] as String? ?? '').trim(),
            kind,
            completedAt.toIso8601String(),
          ],
        );
      }

      final selfRatedStatus = switch (rating) {
        'forgot' => 'needs_revision',
        'hard' => 'learning',
        'good' || 'easy' => 'stable',
        _ => 'learning',
      };
      for (var ayah = startAyah; ayah <= endAyah; ayah++) {
        await _writeMemorizationStatus(surah, ayah, selfRatedStatus);
        final existing = await db
            .customSelect(
              'SELECT interval_days, repetitions, ease_factor FROM review_schedule WHERE surah_number = ? AND ayah_number = ?',
              variables: [Variable.withInt(surah), Variable.withInt(ayah)],
            )
            .getSingleOrNull();
        var interval = existing?.read<int>('interval_days') ?? 0;
        var repetitions = existing?.read<int>('repetitions') ?? 0;
        var ease = existing?.read<double>('ease_factor') ?? 2.5;
        if (quality < 3) {
          repetitions = 0;
          interval = 1;
        } else {
          if (repetitions == 0) {
            interval = 1;
          } else if (repetitions == 1) {
            interval = 6;
          } else {
            interval = (interval * ease).round().clamp(1, 3650).toInt();
          }
          repetitions += 1;
        }
        final delta = 0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02);
        ease = (ease + delta).clamp(1.3, 3.0).toDouble();
        final dueAt = completedAt.add(Duration(days: interval));
        await db.customStatement(
          '''INSERT INTO review_schedule
             (schedule_id, surah_number, ayah_number, due_at, interval_days, repetitions, ease_factor, last_rating, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(surah_number, ayah_number) DO UPDATE SET
               due_at = excluded.due_at,
               interval_days = excluded.interval_days,
               repetitions = excluded.repetitions,
               ease_factor = excluded.ease_factor,
               last_rating = excluded.last_rating,
               updated_at = excluded.updated_at''',
          [
            _id(),
            surah,
            ayah,
            dueAt.toIso8601String(),
            interval,
            repetitions,
            ease,
            rating,
            completedAt.toIso8601String(),
          ],
        );
      }

      // One canonical activity event per recitation session. We deliberately do
      // not create a memorization_sessions row for this same Tasmi session.
      await db.customStatement(
        "INSERT OR IGNORE INTO activity_events(event_id, event_type, reference, points, created_at) VALUES(?, 'tasmi_session_recorded', ?, 5, ?)",
        [
          'tasmi:$sessionId',
          '$surah:$startAyah-$endAyah',
          completedAt.toIso8601String(),
        ],
      );
    });
  }

  Future<List<Map<String, Object?>>> listDueReviews({int limit = 200}) async {
    final rows = await db
        .customSelect(
          '''SELECT r.surah_number, r.ayah_number, r.due_at, r.interval_days,
                s.name_arabic
         FROM review_schedule r
         LEFT JOIN quran_surahs s USING(surah_number)
         WHERE r.due_at <= ?
         ORDER BY r.due_at, r.surah_number, r.ayah_number
         LIMIT ?''',
          variables: [Variable.withString(_now), Variable.withInt(limit)],
        )
        .get();
    return rows
        .map(
          (row) => <String, Object?>{
            'surah': row.read<int>('surah_number'),
            'ayah': row.read<int>('ayah_number'),
            'due_at': row.read<String>('due_at'),
            'interval_days': row.read<int>('interval_days'),
            'surah_name': row.readNullable<String>('name_arabic') ?? 'سورة',
          },
        )
        .toList();
  }

  Future<List<Map<String, Object?>>> listConfirmedRecitationMistakes({
    int limit = 100,
  }) async {
    final rows = await db
        .customSelect(
          '''SELECT m.surah_number, m.ayah_number, m.expected_text,
                m.recognized_text, m.mistake_kind, m.confirmed_at,
                s.name_arabic
         FROM recitation_mistakes m
         LEFT JOIN quran_surahs s USING(surah_number)
         ORDER BY m.confirmed_at DESC
         LIMIT ?''',
          variables: [Variable.withInt(limit)],
        )
        .get();
    return rows
        .map(
          (row) => <String, Object?>{
            'surah': row.read<int>('surah_number'),
            'ayah': row.read<int>('ayah_number'),
            'expected': row.read<String>('expected_text'),
            'recognized': row.read<String>('recognized_text'),
            'kind': row.read<String>('mistake_kind'),
            'confirmed_at': row.read<String>('confirmed_at'),
            'surah_name': row.readNullable<String>('name_arabic') ?? 'سورة',
          },
        )
        .toList();
  }

  Future<List<Map<String, Object?>>> memorizationMap() async {
    final rows = await db.customSelect(
      '''SELECT s.surah_number, s.name_arabic, s.ayah_count,
                SUM(CASE WHEN p.status = 'stable' THEN 1 ELSE 0 END) AS stable_count,
                SUM(CASE WHEN p.status = 'learning' THEN 1 ELSE 0 END) AS learning_count,
                SUM(CASE WHEN p.status = 'needs_revision' THEN 1 ELSE 0 END) AS revision_count,
                COUNT(CASE WHEN p.status != 'not_started' THEN p.ayah_number END) AS recorded_count
         FROM quran_surahs s
         LEFT JOIN memorization_progress p USING(surah_number)
         GROUP BY s.surah_number, s.name_arabic, s.ayah_count
         ORDER BY s.surah_number''',
    ).get();
    return rows
        .map(
          (row) => <String, Object?>{
            'surah': row.read<int>('surah_number'),
            'name': row.read<String>('name_arabic'),
            'ayah_count': row.read<int>('ayah_count'),
            'stable': row.read<int>('stable_count'),
            'learning': row.read<int>('learning_count'),
            'needs_revision': row.read<int>('revision_count'),
            'recorded': row.read<int>('recorded_count'),
          },
        )
        .toList();
  }

  Future<Map<int, String>> memorizationAyahStatuses(int surah) async {
    final rows = await db
        .customSelect(
          'SELECT ayah_number, status FROM memorization_progress WHERE surah_number = ? ORDER BY ayah_number',
          variables: [Variable.withInt(surah)],
        )
        .get();
    return {
      for (final row in rows)
        row.read<int>('ayah_number'): row.read<String>('status'),
    };
  }

  Future<Map<String, int>> dailyAthaarSummary() async {
    final localNow = DateTime.now().toLocal();
    final localStart = DateTime(localNow.year, localNow.month, localNow.day);
    final startUtc = localStart.toUtc().toIso8601String();
    final endUtc = localStart
        .add(const Duration(days: 1))
        .toUtc()
        .toIso8601String();
    final reading = await db
        .customSelect(
          "SELECT COUNT(*) AS c FROM activity_events WHERE event_type = 'reading_completed' AND created_at >= ? AND created_at < ?",
          variables: [
            Variable.withString(startUtc),
            Variable.withString(endUtc),
          ],
        )
        .getSingle();
    final adhkar = await db
        .customSelect(
          'SELECT COALESCE(SUM(count), 0) AS c FROM adhkar_progress WHERE local_date = ?',
          variables: [Variable.withString(_today)],
        )
        .getSingle();
    final due = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM review_schedule WHERE due_at <= ?',
          variables: [Variable.withString(_now)],
        )
        .getSingle();
    final recitations = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM recitation_sessions WHERE completed_at >= ? AND completed_at < ?',
          variables: [
            Variable.withString(startUtc),
            Variable.withString(endUtc),
          ],
        )
        .getSingle();
    return {
      'reading': reading.read<int>('c'),
      'adhkar': adhkar.read<int>('c'),
      'due_reviews': due.read<int>('c'),
      'recitations': recitations.read<int>('c'),
    };
  }

  Future<void> recordTasmiSession({
    required int surah,
    required int startAyah,
    required int endAyah,
  }) async {
    if (startAyah < 1 || endAyah < startAyah) {
      throw ArgumentError('Invalid tasmi ayah range.');
    }
    final ayahCount = await _ayahCountForSurah(surah);
    if (endAyah > ayahCount) {
      throw RangeError('Invalid tasmi Quran range $surah:$startAyah-$endAyah.');
    }
    final reference = '$surah:$startAyah-$endAyah';
    final eventId = 'tasmi:$reference:$_today';
    await db.customStatement(
      "INSERT OR IGNORE INTO activity_events(event_id, event_type, reference, points, created_at) VALUES(?, 'tasmi_session_recorded', ?, 5, ?)",
      [eventId, reference, _now],
    );
  }

  Future<Map<String, int>> activityPointsSummary() async {
    final rows = await db.customSelect('''SELECT
         COALESCE(SUM(points), 0) AS points,
         COUNT(*) AS events,
         COALESCE(SUM(CASE WHEN event_type = 'reading_completed' THEN points ELSE 0 END), 0) AS reading_points,
         COALESCE(SUM(CASE WHEN event_type = 'reading_completed' THEN 1 ELSE 0 END), 0) AS reading_events,
         COALESCE(SUM(CASE WHEN event_type = 'memorization_session_recorded' THEN points ELSE 0 END), 0) AS memorization_points,
         COALESCE(SUM(CASE WHEN event_type = 'memorization_session_recorded' THEN 1 ELSE 0 END), 0) AS memorization_events,
         COALESCE(SUM(CASE WHEN event_type = 'tasmi_session_recorded' THEN points ELSE 0 END), 0) AS tasmi_points,
         COALESCE(SUM(CASE WHEN event_type = 'tasmi_session_recorded' THEN 1 ELSE 0 END), 0) AS tasmi_events
         FROM activity_events''').get();
    final row = rows.first;
    return {
      'points': row.read<int>('points'),
      'events': row.read<int>('events'),
      'reading_points': row.read<int>('reading_points'),
      'reading_events': row.read<int>('reading_events'),
      'memorization_points': row.read<int>('memorization_points'),
      'memorization_events': row.read<int>('memorization_events'),
      'tasmi_points': row.read<int>('tasmi_points'),
      'tasmi_events': row.read<int>('tasmi_events'),
    };
  }

  Future<int> _ayahCountForSurah(int surah) async {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
    final rows = await db
        .customSelect(
          'SELECT ayah_count FROM quran_surahs WHERE surah_number = ?',
          variables: [Variable.withInt(surah)],
        )
        .get();
    if (rows.isEmpty) {
      throw StateError('The Quran dataset is not imported for surah $surah.');
    }
    return rows.single.read<int>('ayah_count');
  }

  Future<void> _writeMemorizationStatus(
    int surah,
    int ayah,
    String status,
  ) async {
    await db.customStatement(
      '''INSERT INTO memorization_progress(surah_number, ayah_number, status, updated_at) VALUES(?, ?, ?, ?)
         ON CONFLICT(surah_number, ayah_number) DO UPDATE SET status = excluded.status, updated_at = excluded.updated_at''',
      [surah, ayah, status, _now],
    );
  }

  Future<void> setMemorizationStatus(int surah, int ayah, String status) async {
    const allowed = ['not_started', 'learning', 'needs_revision', 'stable'];
    if (!allowed.contains(status)) {
      throw ArgumentError.value(status, 'status');
    }
    final ayahCount = await _ayahCountForSurah(surah);
    if (ayah < 1 || ayah > ayahCount) {
      throw RangeError('Invalid Quran reference $surah:$ayah.');
    }
    await _writeMemorizationStatus(surah, ayah, status);
  }

  Future<void> recordMemorizationSession({
    required int surah,
    required int startAyah,
    required int endAyah,
    required String outcome,
    String notes = '',
  }) async {
    if (startAyah < 1 || endAyah < startAyah) {
      throw ArgumentError('Invalid ayah range.');
    }
    if (!['learning', 'needs_revision', 'stable'].contains(outcome)) {
      throw ArgumentError.value(outcome, 'outcome');
    }
    final ayahCount = await _ayahCountForSurah(surah);
    if (endAyah > ayahCount) {
      throw RangeError('Invalid Quran range $surah:$startAyah-$endAyah.');
    }
    await db.transaction(() async {
      for (var ayah = startAyah; ayah <= endAyah; ayah++) {
        await _writeMemorizationStatus(surah, ayah, outcome);
      }
      final sessionId = _id();
      await db.customStatement(
        'INSERT INTO memorization_sessions(id, surah_number, start_ayah, end_ayah, outcome, notes, started_at, completed_at) VALUES(?, ?, ?, ?, ?, ?, ?, ?)',
        [sessionId, surah, startAyah, endAyah, outcome, notes, _now, _now],
      );
      await db.customStatement(
        "INSERT OR IGNORE INTO activity_events(event_id, event_type, reference, points, created_at) VALUES(?, 'memorization_session_recorded', ?, 5, ?)",
        [
          'memorization:$surah:$startAyah-$endAyah:$_today',
          '$surah:$startAyah-$endAyah',
          _now,
        ],
      );
    });
  }

  Future<Map<String, int>> memorizationSummary() async {
    final rows = await db
        .customSelect(
          'SELECT status, COUNT(*) AS c FROM memorization_progress GROUP BY status',
        )
        .get();
    final result = <String, int>{
      'learning': 0,
      'needs_revision': 0,
      'stable': 0,
      'not_started': 0,
    };
    for (final row in rows) {
      result[row.read<String>('status')] = row.read<int>('c');
    }
    return result;
  }

  Future<Map<String, int>> personalImpactSummary() async {
    final bookmarks =
        (await db
                .customSelect('SELECT COUNT(*) AS c FROM quran_bookmarks')
                .get())
            .first
            .read<int>('c');
    final notes =
        (await db.customSelect('SELECT COUNT(*) AS c FROM quran_notes').get())
            .first
            .read<int>('c');
    final sessions =
        (await db
                .customSelect('SELECT COUNT(*) AS c FROM memorization_sessions')
                .get())
            .first
            .read<int>('c');
    final tasmiSessions =
        (await db
                .customSelect(
                  "SELECT COUNT(*) AS c FROM activity_events WHERE event_type = 'tasmi_session_recorded'",
                )
                .get())
            .first
            .read<int>('c');
    final adhkar =
        (await db
                .customSelect(
                  'SELECT COALESCE(SUM(count), 0) AS c FROM adhkar_progress',
                )
                .get())
            .first
            .read<int>('c');
    final progress = await memorizationSummary();
    return {
      'bookmarks': bookmarks,
      'notes': notes,
      'sessions': sessions,
      'tasmi_sessions': tasmiSessions,
      'adhkar_counts': adhkar,
      'stable_ayahs': progress['stable'] ?? 0,
      'learning_ayahs': progress['learning'] ?? 0,
      'points': (await activityPointsSummary())['points'] ?? 0,
    };
  }

  Future<void> importQuranJson(String sourceJson) async {
    final decoded = jsonDecode(sourceJson) as Map<String, dynamic>;
    final manifest = decoded['manifest'] as Map<String, dynamic>;
    final surahs = (decoded['surahs'] as List).cast<Map<String, dynamic>>();
    final ayahs = (decoded['ayahs'] as List).cast<Map<String, dynamic>>();
    final sha = (manifest['sha256'] as String?) ?? '';
    if (surahs.length != 114 || !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha)) {
      throw FormatException(
        'The source manifest or 114-surah structure is invalid.',
      );
    }
    for (final key in [
      'source',
      'sourceUrl',
      'edition',
      'version',
      'licenseNotice',
    ]) {
      if ((manifest[key] as String?)?.trim().isNotEmpty != true) {
        throw FormatException('Missing required source manifest field: $key');
      }
    }
    final actualSha = calculateQuranPayloadSha256(decoded);
    if (actualSha.toLowerCase() != sha.toLowerCase()) {
      throw FormatException(
        'The Quran JSON SHA-256 does not match its manifest.',
      );
    }
    const canonicalAyahCounts = [
      7,
      286,
      200,
      176,
      120,
      165,
      206,
      75,
      129,
      109,
      123,
      111,
      43,
      52,
      99,
      128,
      111,
      110,
      98,
      135,
      112,
      78,
      118,
      64,
      77,
      227,
      93,
      88,
      69,
      60,
      34,
      30,
      73,
      54,
      45,
      83,
      182,
      88,
      75,
      85,
      54,
      53,
      89,
      59,
      37,
      35,
      38,
      29,
      18,
      45,
      60,
      49,
      62,
      55,
      78,
      96,
      29,
      22,
      24,
      13,
      14,
      11,
      11,
      18,
      12,
      12,
      30,
      52,
      52,
      44,
      28,
      28,
      20,
      56,
      40,
      31,
      50,
      40,
      46,
      42,
      29,
      19,
      36,
      25,
      22,
      17,
      19,
      26,
      30,
      20,
      15,
      21,
      11,
      8,
      8,
      19,
      5,
      8,
      8,
      11,
      11,
      8,
      3,
      9,
      5,
      4,
      7,
      3,
      6,
      3,
      5,
      4,
      5,
      6,
    ];
    for (var index = 0; index < 114; index++) {
      final surah = surahs[index];
      if (surah['surahNumber'] != index + 1 ||
          surah['ayahCount'] != canonicalAyahCounts[index]) {
        throw FormatException(
          'Unexpected surah order or ayah count at ${index + 1}.',
        );
      }
    }
    final expectedAyahs = canonicalAyahCounts.fold<int>(
      0,
      (sum, count) => sum + count,
    );
    if (ayahs.length != expectedAyahs) {
      throw FormatException(
        'The imported Quran must contain exactly $expectedAyahs ayahs.',
      );
    }
    final seen = <String>{};
    final nextAyahBySurah = <int, int>{};
    for (final ayah in ayahs) {
      final surahNumber = ayah['surahNumber'] as int;
      final ayahNumber = ayah['ayahNumber'] as int;
      final key = '$surahNumber:$ayahNumber';
      final expectedNext = (nextAyahBySurah[surahNumber] ?? 0) + 1;
      if (surahNumber < 1 ||
          surahNumber > 114 ||
          ayahNumber != expectedNext ||
          !seen.add(key) ||
          (ayah['textUthmani'] as String? ?? '').isEmpty) {
        throw FormatException(
          'Duplicate, missing, unordered, or empty ayah: $key',
        );
      }
      nextAyahBySurah[surahNumber] = ayahNumber;
    }
    for (var surahNumber = 1; surahNumber <= 114; surahNumber++) {
      if (nextAyahBySurah[surahNumber] !=
          canonicalAyahCounts[surahNumber - 1]) {
        throw FormatException(
          'Incomplete ayah sequence for surah $surahNumber',
        );
      }
    }
    await db.transaction(() async {
      await db.customStatement('DELETE FROM quran_ayahs');
      await db.customStatement('DELETE FROM quran_surahs');
      for (final surah in surahs) {
        await db.customStatement(
          'INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(?, ?, ?, ?)',
          [
            surah['surahNumber'] as int,
            surah['nameArabic'] as String,
            surah['nameTransliteration'] as String,
            surah['ayahCount'] as int,
          ],
        );
      }
      for (final ayah in ayahs) {
        await db.customStatement(
          'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
          [
            ayah['surahNumber'] as int,
            ayah['ayahNumber'] as int,
            ayah['textUthmani'] as String,
            (ayah['normalizedText'] as String?) ??
                ayah['textUthmani'] as String,
            ayah['juzNumber'] as int? ?? 1,
            ayah['pageNumber'] as int? ?? 1,
          ],
        );
      }
      await db.customStatement(
        '''INSERT OR REPLACE INTO quran_content_manifest(id, source, source_url, edition, version, sha256, license_notice, imported_at, surah_count, ayah_count)
           VALUES(1, ?, ?, ?, ?, ?, ?, ?, 114, ?)''',
        [
          manifest['source'] as String,
          manifest['sourceUrl'] as String,
          manifest['edition'] as String,
          manifest['version'] as String,
          sha.toLowerCase(),
          manifest['licenseNotice'] as String,
          _now,
          ayahs.length,
        ],
      );
    });
  }
}
