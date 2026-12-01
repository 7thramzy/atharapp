import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/adhkar/data/adhkar_library_repository.dart';
import 'package:athaar/features/adhkar/data/adhkar_seed_catalog.dart';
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
          {'id': 'chapter-000001', 'title': 'Supplications for when you wake up'},
          {'id': 'chapter-000081', 'title': 'دعاء الأسرة'},
        ],
        'entries': List.generate(267, (index) {
          final entryNumber = index + 1;
          final entryId = 'entry-${entryNumber.toString().padLeft(6, '0')}';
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
                          'id': 'dua-${entryNumber.toString().padLeft(6, '0')}',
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

    test(
      'curated seed + importOpenDuaCatalogue avoids duplicates and preserves progress',
      () async {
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
        final wakingItem = items.firstWhere(
          (item) => item['id'] == coreWakingId,
        );
        expect(wakingItem['count'], 1);
        expect(wakingItem['favorite'], isTrue);
      },
    );

    test(
      'importOpenDuaCatalogue followed by curated seed migrates progress without duplicates',
      () async {
        final catalogue = buildOpenDuaCatalogueWithOverlappingWakingEntry();
        await store.importOpenDuaCatalogue(catalogue);

        const openDuaWakingId = 'opendua-entry-000001-standard-dua-000001';
        const coreWakingId = 'core-waking-entry-000001-standard-dua-000001';
        await repository.increment(openDuaWakingId);
        await repository.toggleFavorite(openDuaWakingId);

        await repository.ensureCuratedLibrarySeeded();

        final items = await repository.listAdhkar();
        expect(items, hasLength(kCoreOpenDuaAdhkarEntries.length + 266));
        expect(
          items.where((item) => item['id'] == openDuaWakingId),
          isEmpty,
        );
        final wakingItem = items.firstWhere(
          (item) => item['id'] == coreWakingId,
        );
        expect(wakingItem['count'], 1);
        expect(wakingItem['favorite'], isTrue);
      },
    );
  });
}
