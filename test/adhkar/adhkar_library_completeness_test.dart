import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/adhkar/data/adhkar_library_repository.dart';
import 'package:athaar/features/adhkar/data/adhkar_seed_catalog.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const requiredCategoryIds = <String>[
    'morning',
    'evening',
    'after_prayer',
    'sleep',
    'waking',
    'travel',
    'masjid',
    'food',
  ];

  group('Curated OpenDua v0.0.4 adhkar catalog', () {
    test('covers all 8 required categories with non-empty entries', () {
      final definedIds = kCoreAdhkarCategories.map((c) => c.id).toList();
      expect(definedIds, orderedEquals(requiredCategoryIds));

      for (final categoryId in requiredCategoryIds) {
        final items = kCoreOpenDuaAdhkarEntries
            .where((e) => e.categoryId == categoryId)
            .toList();
        expect(
          items,
          isNotEmpty,
          reason: 'Expected curated entries for category $categoryId',
        );
      }
    });

    test(
      'every entry has valid Arabic text, source attribution, and target',
      () {
        final arabicPattern = RegExp(r'[\u0600-\u06FF]');

        for (final entry in kCoreOpenDuaAdhkarEntries) {
          expect(entry.id.trim(), isNotEmpty);
          expect(requiredCategoryIds, contains(entry.categoryId));
          expect(entry.textAr.trim(), isNotEmpty);
          expect(
            arabicPattern.hasMatch(entry.textAr),
            isTrue,
            reason: 'Entry ${entry.id} must contain Arabic text',
          );
          expect(entry.target, greaterThanOrEqualTo(1));
          expect(entry.sourceReference, contains('حصن المسلم'));
          expect(entry.sourceReference, contains('OpenDua v0.0.4'));
          expect(entry.openDuaEntryId, startsWith('entry-'));
          expect(entry.openDuaChapterId, startsWith('chapter-'));
          expect(entry.sourceDataset, 'OpenDua / Hisn al-Muslim');
          expect(entry.sourceVersion, '0.0.4');
          expect(entry.reviewStatus, 'unreviewed');
        }
      },
    );

    test('Arabic search ignores tashkeel and matches category and source', () {
      const item = <String, Object?>{
        'text': 'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ',
        'category': 'أذكار الصباح',
        'source': 'حصن المسلم — OpenDua v0.0.4',
      };

      expect(adhkarItemMatchesSearch(item, 'اصبحنا'), isTrue);
      expect(adhkarItemMatchesSearch(item, 'اذكار الصباح'), isTrue);
      expect(adhkarItemMatchesSearch(item, 'حصن المسلم'), isTrue);
      expect(adhkarItemMatchesSearch(item, 'ذكر غير موجود'), isFalse);
      expect(adhkarItemMatchesSearch(item, '   '), isTrue);
    });

    test('contains no duplicate IDs or duplicate Arabic texts per category', () {
      final seenIds = <String>{};
      final seenTextsByCategory = <String, Set<String>>{};

      for (final entry in kCoreOpenDuaAdhkarEntries) {
        expect(
          seenIds.add(entry.id),
          isTrue,
          reason: 'Duplicate entry id: ${entry.id}',
        );
        final categoryTexts = seenTextsByCategory.putIfAbsent(
          entry.categoryId,
          () => <String>{},
        );
        expect(
          categoryTexts.add(entry.textAr.trim()),
          isTrue,
          reason:
              'Duplicate Arabic text in category ${entry.categoryId}: ${entry.id}',
        );
      }
    });

    test('does not duplicate Quranic morning/evening entries from seed-v1', () {
      for (final entry in kCoreOpenDuaAdhkarEntries) {
        expect(entry.openDuaEntryId, isNot('entry-000075'));
        expect(entry.openDuaEntryId, isNot('entry-000076'));
      }
    });
  });

  group('AdhkarLibraryRepository offline Drift integration', () {
    late AppDatabase database;
    late AthaarFeatureStore store;
    late AdhkarLibraryRepository repository;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      await database.initializeDefaults();
      store = AthaarFeatureStore(database);
      repository = AdhkarLibraryRepository(store);
    });

    tearDown(() async => database.close());

    test(
      'records each repetition and exposes the target completion guard',
      () async {
        await repository.ensureCuratedLibrarySeeded();
        final entry = kCoreOpenDuaAdhkarEntries.first;

        await repository.increment(entry.id);
        await repository.increment(entry.id);

        final item = (await repository.listAdhkar()).firstWhere(
          (row) => row['id'] == entry.id,
        );
        expect(item['count'], 2);
        expect(canIncrementAdhkar(count: 0, target: entry.target), isTrue);
        expect(
          canIncrementAdhkar(count: entry.target, target: entry.target),
          isFalse,
        );
        expect(canIncrementAdhkar(count: 2, target: entry.target), isFalse);
      },
    );

    test(
      'seeds all 8 categories offline and preserves progress on re-seed',
      () async {
        await repository.ensureCuratedLibrarySeeded();

        final categories = await repository.listCategories();
        final categoryIds = categories.map((c) => c['id'] as String).toList();
        expect(
          categoryIds.take(8).toList(),
          orderedEquals(requiredCategoryIds),
        );

        final items = await repository.listAdhkar();
        expect(items, hasLength(kCoreOpenDuaAdhkarEntries.length));
        expect(
          items.every(
            (item) =>
                item['verified'] == false &&
                item['review_status'] == 'unreviewed',
          ),
          isTrue,
        );

        final firstId = items.first['id']! as String;
        await repository.increment(firstId);
        await repository.toggleFavorite(firstId);

        // Re-seeding must be idempotent and preserve user progress & favorites.
        await repository.ensureCuratedLibrarySeeded();

        final reseededItems = await repository.listAdhkar();
        expect(reseededItems, hasLength(kCoreOpenDuaAdhkarEntries.length));
        final updatedFirst = reseededItems.firstWhere(
          (item) => item['id'] == firstId,
        );
        expect(updatedFirst['count'], 1);
        expect(updatedFirst['favorite'], isTrue);
      },
    );

    Map<String, dynamic> buildOpenDuaCatalogueWithOverlappingWakingEntry() {
      final wakingEntry = kCoreOpenDuaAdhkarEntries.firstWhere(
        (e) => e.categoryId == 'waking' && e.openDuaEntryId == 'entry-000001',
      );
      return <String, dynamic>{
        'dataVersion': '0.0.4',
        'counts': {'entries': 267},
        'chapters': [
          {
            'id': 'chapter-000001',
            'title': 'Supplications for when you wake up',
          },
          {'id': 'chapter-000081', 'title': 'دعاء الأسرة'},
        ],
        'entries': List.generate(267, (index) {
          final entryNumber = index + 1;
          // Only the first row intentionally overlaps a curated OpenDua source.
          // Synthetic fixture rows use a high ID range to avoid accidentally
          // matching other real source keys during migration tests.
          final sourceNumber = entryNumber == 1 ? 1 : 900000 + entryNumber - 1;
          final paddedSourceNumber = sourceNumber.toString().padLeft(6, '0');
          final entryId = 'entry-$paddedSourceNumber';
          if (entryNumber == 1) {
            return <String, dynamic>{
              'id': entryId,
              'chapterId': 'chapter-000001',
              'sourceReference': '1',
              'tags': ['sleep-and-waking'],
              'variations': [
                {
                  'id': 'standard',
                  'steps': [
                    {
                      'type': 'recitation',
                      'items': [
                        {
                          'dua': {
                            'id': 'dua-000001',
                            'arabic': wakingEntry.textAr,
                          },
                          'times': wakingEntry.target,
                        },
                      ],
                    },
                  ],
                },
              ],
            };
          }
          return <String, dynamic>{
            'id': entryId,
            'chapterId': 'chapter-000081',
            'sourceReference': '$entryNumber',
            'tags': ['home-and-family'],
            'variations': [
              {
                'id': 'standard',
                'steps': [
                  {
                    'type': 'recitation',
                    'items': [
                      {
                        'dua': {
                          'id': 'dua-$paddedSourceNumber',
                          'arabic': 'ذكر رقم $entryNumber من أذكار الأسرة',
                        },
                        'times': 1,
                      },
                    ],
                  },
                ],
              },
            ],
          };
        }),
      };
    }

    test('seed migration does not merge ambiguous text shared across core categories', () async {
      await repository.ensureCuratedLibrarySeeded();
      await database.customStatement(
        'INSERT OR IGNORE INTO adhkar_categories(id, name_ar, name_en) VALUES(?, ?, ?)',
        [
          'opendua-morning-and-evening',
          'أذكار الصباح والمساء',
          'morning-and-evening',
        ],
      );
      final morningEntry = kCoreOpenDuaAdhkarEntries.firstWhere(
        (entry) => entry.categoryId == 'morning',
      );
      await database.customStatement(
        '''INSERT INTO adhkar_items(
               id, category_id, text_ar, target_count, source_reference,
               source_verified, created_at
             ) VALUES(?, ?, ?, 1, 'test fixture', 0, '2026-12-02T00:00:00Z')''',
        ['core-test-evening-collision', 'evening', morningEntry.textAr],
      );
      await database.customStatement(
        '''INSERT INTO adhkar_items(
               id, category_id, text_ar, target_count, source_reference,
               source_verified, created_at
             ) VALUES(?, ?, ?, 1, 'legacy test fixture', 0, '2026-12-02T00:00:00Z')''',
        [
          'opendua-test-ambiguous',
          'opendua-morning-and-evening',
          morningEntry.textAr,
        ],
      );

      await repository.ensureCuratedLibrarySeeded();

      final legacyRows = await database
          .customSelect(
            'SELECT id FROM adhkar_items WHERE id = ?',
            variables: [Variable.withString('opendua-test-ambiguous')],
          )
          .get();
      expect(
        legacyRows,
        hasLength(1),
        reason: 'An ambiguous cross-category text match must not be migrated.',
      );
    });

    test('curated seed + importOpenDuaCatalogue avoids duplicates and preserves progress', () async {
      await repository.ensureCuratedLibrarySeeded();
      const coreWakingId = 'core-waking-entry-000001-standard-dua-000001';
      await repository.increment(coreWakingId);
      await repository.toggleFavorite(coreWakingId);

      final catalogue = buildOpenDuaCatalogueWithOverlappingWakingEntry();
      await store.importOpenDuaCatalogue(catalogue);

      final items = await repository.listAdhkar();
      expect(items, hasLength(kCoreOpenDuaAdhkarEntries.length + 266));
      expect(
        items.where(
          (item) => item['id'] == 'opendua-entry-000001-standard-dua-000001',
        ),
        isEmpty,
      );
      final wakingItem = items.firstWhere((item) => item['id'] == coreWakingId);
      expect(wakingItem['count'], 1);
      expect(wakingItem['favorite'], isTrue);
    });

    test('ambiguous identical text across morning and evening is not merged by text fallback', () async {
      await repository.ensureCuratedLibrarySeeded();
      const collisionText =
          'ذِكْرٌ مُتَطَابِقٌ لِاخْتِبَارِ تَصَادُمِ التَّصْنِيفَاتِ';
      for (final categoryId in ['morning', 'evening']) {
        await database.customStatement(
          '''INSERT INTO adhkar_items(
                 id, category_id, text_ar, target_count, source_reference,
                 source_verified, created_at
               ) VALUES(?, ?, ?, 1, 'test fixture', 0, '2026-12-02T00:00:00Z')''',
          ['core-test-$categoryId', categoryId, collisionText],
        );
      }

      final catalogue = buildOpenDuaCatalogueWithOverlappingWakingEntry();
      final entries = catalogue['entries']! as List;
      final secondEntry = entries[1] as Map<String, dynamic>;
      final secondVariation =
          (secondEntry['variations']! as List).first as Map<String, dynamic>;
      final secondStep =
          (secondVariation['steps']! as List).first as Map<String, dynamic>;
      final secondItem =
          (secondStep['items']! as List).first as Map<String, dynamic>;
      final secondDua = secondItem['dua']! as Map<String, dynamic>;
      secondDua['arabic'] = collisionText;
      secondEntry['tags'] = ['morning-and-evening'];

      await store.importOpenDuaCatalogue(catalogue);

      final items = await repository.listAdhkar();
      expect(
        items.any(
          (item) => item['id'] == 'opendua-entry-900001-standard-dua-900001',
        ),
        isTrue,
        reason: 'Ambiguous cross-category text must remain a separate item.',
      );
    });

    test('importOpenDuaCatalogue followed by curated seed migrates progress without duplicates', () async {
      final catalogue = buildOpenDuaCatalogueWithOverlappingWakingEntry();
      await store.importOpenDuaCatalogue(catalogue);

      const openDuaWakingId = 'opendua-entry-000001-standard-dua-000001';
      const coreWakingId = 'core-waking-entry-000001-standard-dua-000001';
      await repository.increment(openDuaWakingId);
      await repository.toggleFavorite(openDuaWakingId);

      await repository.ensureCuratedLibrarySeeded();

      final items = await repository.listAdhkar();
      expect(items, hasLength(kCoreOpenDuaAdhkarEntries.length + 266));
      expect(items.where((item) => item['id'] == openDuaWakingId), isEmpty);
      final wakingItem = items.firstWhere((item) => item['id'] == coreWakingId);
      expect(wakingItem['count'], 1);
      expect(wakingItem['favorite'], isTrue);
    });
  });
}
