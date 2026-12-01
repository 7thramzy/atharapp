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
  });
}
