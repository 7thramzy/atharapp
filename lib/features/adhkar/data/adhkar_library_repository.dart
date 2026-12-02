import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/adhkar/data/adhkar_seed_catalog.dart';
import 'package:athaar/features/adhkar/domain/adhkar_models.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final adhkarLibraryRepositoryProvider = Provider<AdhkarLibraryRepository>(
  (ref) => AdhkarLibraryRepository(ref.watch(athaarFeatureStoreProvider)),
);

/// Offline-first repository for the curated Adhkar library.
///
/// Seeds the 8 core categories from OpenDua v0.0.4 (CC BY 4.0) into the local
/// Drift store idempotently without overwriting user progress or favorites.
class AdhkarLibraryRepository {
  AdhkarLibraryRepository(this._store);

  final AthaarFeatureStore _store;

  static const List<AdhkarCategorySpec> coreCategories = kCoreAdhkarCategories;
  static const List<AdhkarSeedEntry> coreOpenDuaEntries =
      kCoreOpenDuaAdhkarEntries;

  /// Ensures all 8 core categories and their curated OpenDua v0.0.4 entries
  /// exist in Drift. Safe to call repeatedly offline; preserves user progress
  /// and favorite flags.
  Future<void> ensureCuratedLibrarySeeded() async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _store.db.transaction(() async {
      for (final category in coreCategories) {
        await _store.db.customStatement(
          '''INSERT INTO adhkar_categories(id, name_ar, name_en)
             VALUES(?, ?, ?)
             ON CONFLICT(id) DO UPDATE SET
               name_ar = excluded.name_ar,
               name_en = excluded.name_en''',
          [category.id, category.nameAr, category.nameEn],
        );
      }

      for (final entry in coreOpenDuaEntries) {
        await _store.db.customStatement(
          '''INSERT INTO adhkar_items(id, category_id, text_ar, target_count, source_reference, source_verified, created_at)
             VALUES(?, ?, ?, ?, ?, 0, ?)
             ON CONFLICT(id) DO UPDATE SET
               category_id = excluded.category_id,
               text_ar = excluded.text_ar,
               target_count = excluded.target_count,
               source_reference = excluded.source_reference,
               source_verified = 0''',
          [
            entry.id,
            entry.categoryId,
            entry.textAr,
            entry.target,
            entry.sourceReference,
            now,
          ],
        );

        await _store.db.customStatement(
          '''INSERT INTO adhkar_item_metadata(item_id, source_dataset, source_version, sort_order, is_favorite, review_status)
             VALUES(?, ?, ?, ?, 0, ?)
             ON CONFLICT(item_id) DO UPDATE SET
               source_dataset = excluded.source_dataset,
               source_version = excluded.source_version,
               sort_order = excluded.sort_order,
               review_status = excluded.review_status''',
          [
            entry.id,
            entry.sourceDataset,
            entry.sourceVersion,
            entry.order,
            entry.reviewStatus,
          ],
        );

        final entryIndex = entry.id.indexOf('entry-');
        final legacyOpenDuaId = entryIndex != -1
            ? 'opendua-${entry.id.substring(entryIndex)}'
            : '';
        final duplicateIds = <String>{};
        final exactLegacyRows = await _store.db
            .customSelect(
              "SELECT id FROM adhkar_items WHERE id = ?",
              variables: [Variable.withString(legacyOpenDuaId)],
            )
            .get();
        duplicateIds.addAll(
          exactLegacyRows.map((row) => row.read<String>('id')),
        );

        const legacyCategoryByCoreCategory = <String, String>{
          'morning': 'opendua-morning-and-evening',
          'evening': 'opendua-morning-and-evening',
          'after_prayer': 'opendua-prayer-and-the-masjid',
          'masjid': 'opendua-prayer-and-the-masjid',
          'sleep': 'opendua-sleep-and-waking',
          'waking': 'opendua-sleep-and-waking',
          'travel': 'opendua-travel',
          'food': 'opendua-food-and-drink',
        };
        final legacyCategoryId = legacyCategoryByCoreCategory[entry.categoryId];
        if (legacyCategoryId != null) {
          final sameCategoryTextRows = await _store.db
              .customSelect(
                '''SELECT id FROM adhkar_items
                   WHERE id LIKE 'opendua-%'
                     AND category_id = ?
                     AND TRIM(text_ar) = ?''',
                variables: [
                  Variable.withString(legacyCategoryId),
                  Variable.withString(entry.textAr.trim()),
                ],
              )
              .get();
          // Text is only a fallback when the category-scoped match is unique.
          final compatibleCoreRows = await _store.db
              .customSelect(
                '''SELECT id, category_id FROM adhkar_items
                   WHERE id LIKE 'core-%' AND TRIM(text_ar) = ?''',
                variables: [Variable.withString(entry.textAr.trim())],
              )
              .get();
          final compatibleCoreCount = compatibleCoreRows.where((row) {
            return legacyCategoryByCoreCategory[row.read<String>(
                  'category_id',
                )] ==
                legacyCategoryId;
          }).length;
          if (sameCategoryTextRows.length == 1 && compatibleCoreCount == 1) {
            duplicateIds.add(sameCategoryTextRows.single.read<String>('id'));
          }
        }

        for (final dupId in duplicateIds) {
          final dupFav = await _store.db
              .customSelect(
                'SELECT is_favorite FROM adhkar_item_metadata WHERE item_id = ?',
                variables: [Variable.withString(dupId)],
              )
              .get();
          if (dupFav.isNotEmpty && dupFav.first.read<int>('is_favorite') == 1) {
            await _store.db.customStatement(
              'UPDATE adhkar_item_metadata SET is_favorite = 1 WHERE item_id = ?',
              [entry.id],
            );
          }
          final dupProgress = await _store.db
              .customSelect(
                'SELECT local_date, count, updated_at FROM adhkar_progress WHERE item_id = ?',
                variables: [Variable.withString(dupId)],
              )
              .get();
          for (final progress in dupProgress) {
            await _store.db.customStatement(
              '''INSERT INTO adhkar_progress(item_id, local_date, count, updated_at)
                 VALUES(?, ?, ?, ?)
                 ON CONFLICT(item_id, local_date) DO UPDATE SET
                   count = MAX(count, excluded.count),
                   updated_at = excluded.updated_at''',
              [
                entry.id,
                progress.read<String>('local_date'),
                progress.read<int>('count'),
                progress.read<String>('updated_at'),
              ],
            );
          }
          await _store.db.customStatement(
            'DELETE FROM adhkar_items WHERE id = ?',
            [dupId],
          );
        }
      }
    });
  }

  Future<List<Map<String, Object?>>> listAdhkar() => _store.listAdhkar();

  Future<List<Map<String, Object?>>> listCategories() async {
    final all = await _store.listAdhkarCategories();
    final coreOrder = <String, int>{
      for (var i = 0; i < coreCategories.length; i++) coreCategories[i].id: i,
    };
    final sorted = List<Map<String, Object?>>.from(all);
    sorted.sort((a, b) {
      final aId = a['id'] as String? ?? '';
      final bId = b['id'] as String? ?? '';
      final aIdx = coreOrder[aId];
      final bIdx = coreOrder[bId];
      if (aIdx != null && bIdx != null) return aIdx.compareTo(bIdx);
      if (aIdx != null) return -1;
      if (bIdx != null) return 1;
      return (a['name'] as String? ?? '').compareTo(b['name'] as String? ?? '');
    });
    return sorted;
  }

  Future<void> increment(String id) => _store.incrementAdhkar(id);

  Future<void> toggleFavorite(String id) => _store.toggleAdhkarFavorite(id);

  Future<void> createPersonalAdhkar({
    required String textArabic,
    required int targetCount,
    required String sourceReference,
  }) => _store.createAdhkarItem(
    textArabic: textArabic,
    targetCount: targetCount,
    sourceReference: sourceReference,
  );
}


/// Normalizes Arabic text for local Adhkar search without changing stored text.
String normalizeAdhkarSearchText(String value) {
  return value
      .toLowerCase()
      .replaceAll('ـ', '')
      .replaceAll(RegExp(r'[\\u064B-\\u065F\\u0670\\u06D6-\\u06ED]'), '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll(RegExp(r'\\s+'), ' ')
      .trim();
}

/// Matches a local Adhkar item by its Arabic text, category, or source.
bool adhkarItemMatchesSearch(Map<String, Object?> item, String query) {
  final normalizedQuery = normalizeAdhkarSearchText(query);
  if (normalizedQuery.isEmpty) return true;
  return ['text', 'category', 'source'].any((field) {
    final value = normalizeAdhkarSearchText(item[field]?.toString() ?? '');
    return value.contains(normalizedQuery);
  });
}

/// Whether the counter should still be enabled for the current target.
bool canIncrementAdhkar({required int count, required int target}) =>
    target > 0 && count < target;
