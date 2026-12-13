import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late AthaarFeatureStore store;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.initializeDefaults();
    store = AthaarFeatureStore(database);
  });

  tearDown(() async => database.close());

  test(
    'reading position stores its coordinate and explicit reading mode',
    () async {
      await store.saveReadingPosition(2, 255, readingMode: 'hafs_mushaf');

      final position = await store.getReadingPosition();

      expect(position?.surahNumber, 2);
      expect(position?.ayahNumber, 255);
      expect(position?.readingMode, 'hafs_mushaf');
    },
  );

  test('unspecified reading mode retains the legacy surah default', () async {
    await store.saveReadingPosition(3, 8);

    final position = await store.getReadingPosition();

    expect(position?.surahNumber, 3);
    expect(position?.ayahNumber, 8);
    expect(position?.readingMode, 'surah');
  });

  test('adhkar counters persist and increment per local day', () async {
    await store.createAdhkarItem(
      textArabic: 'ذكر اختباري',
      targetCount: 3,
      sourceReference: 'اختبار فقط',
    );
    var items = await store.listAdhkar();
    expect(items, hasLength(1));
    await store.incrementAdhkar(items.single['id']! as String);
    items = await store.listAdhkar();
    expect(items.single['count'], 1);
  });

  test('bundled Quranic adhkar seed is offline and idempotent', () async {
    final quran = await rootBundle.loadString(
      'assets/content/quran/tanzil-uthmani-v1.1.json',
    );
    await store.importQuranJson(quran);
    final seed = await rootBundle.loadString(
      'assets/content/adhkar/seed-v1.json',
    );

    await store.importBundledAdhkar(seed);
    await store.importBundledAdhkar(seed);

    final items = await store.listAdhkar();
    expect(items, hasLength(8));
    expect(
      items.where((item) => item['category_id'] == 'morning'),
      hasLength(4),
    );
    expect(
      items.where((item) => item['category_id'] == 'evening'),
      hasLength(4),
    );
    expect(items.every((item) => item['verified'] == true), isTrue);
    expect(items.every((item) => item['review_status'] == 'reviewed'), isTrue);
  });

  test(
    'OpenDua import includes every chapter and preserves repeat counts',
    () async {
      final catalogue = <String, dynamic>{
        'dataVersion': '0.0.4',
        'counts': {'entries': 267},
        'chapters': [
          {'id': 'chapter-000081', 'title': 'دعاء الأسرة'},
          {'id': 'chapter-000001', 'title': 'أذكار متنوعة'},
        ],
        'entries': List.generate(267, (index) {
          final entryNumber = index + 1;
          return <String, dynamic>{
            'id': 'entry-${entryNumber.toString().padLeft(6, '0')}',
            'chapterId': index == 0 ? 'chapter-000081' : 'chapter-000001',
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
                          'arabic': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                        },
                        'times': 3,
                      },
                    ],
                  },
                ],
              },
            ],
          };
        }),
      };

      final imported = await store.importOpenDuaCatalogue(catalogue);
      final items = await store.listAdhkar();

      expect(imported, 267);
      expect(items, hasLength(267));
      final familyInvocation = items.firstWhere(
        (item) => item['id'] == 'opendua-entry-000001-standard-dua-000001',
      );
      expect(familyInvocation['target'], 3);
      expect(familyInvocation['verified'], isFalse);
      expect(familyInvocation['review_status'], 'unreviewed');
      expect(familyInvocation['source'], contains('دعاء الأسرة'));
    },
  );

  test(
    'reading completion awards points once per ayah per local day',
    () async {
      await store.recordReadingCompletion('2:255');
      await store.recordReadingCompletion('2:255');
      final summary = await store.activityPointsSummary();
      expect(summary['points'], 1);
      expect(summary['events'], 1);
    },
  );

  test('activity points summary separates reading and memorization', () async {
    final source = await rootBundle.loadString(
      'assets/content/quran/tanzil-uthmani-v1.1.json',
    );
    await store.importQuranJson(source);
    await store.recordReadingCompletion('1:1');
    await store.recordMemorizationSession(
      surah: 1,
      startAyah: 1,
      endAyah: 2,
      outcome: 'learning',
    );

    final summary = await store.activityPointsSummary();
    expect(summary['points'], 6);
    expect(summary['reading_points'], 1);
    expect(summary['reading_events'], 1);
    expect(summary['memorization_points'], 5);
    expect(summary['memorization_events'], 1);
  });

  test('personal adhkar are saved as unverified custom entries', () async {
    await store.createAdhkarItem(
      textArabic: 'نص شخصي للاختبار',
      targetCount: 2,
      sourceReference: 'مرجع أدخله المستخدم',
    );
    final item = (await store.listAdhkar()).single;
    expect(item['category_id'], 'personal');
    expect(item['verified'], isFalse);
    expect(item['review_status'], 'unreviewed');
    expect(item['source'], 'مرجع أدخله المستخدم');
  });

  test('favorite toggle is persisted in the adhkar library', () async {
    await store.createAdhkarItem(
      textArabic: 'ذكر اختباري',
      targetCount: 1,
      sourceReference: 'اختبار',
    );
    final item = (await store.listAdhkar()).single;
    final id = item['id']! as String;
    await store.toggleAdhkarFavorite(id);
    expect((await store.listAdhkar()).single['favorite'], isTrue);
    await store.toggleAdhkarFavorite(id);
    expect((await store.listAdhkar()).single['favorite'], isFalse);
  });

  test('memorization session updates every ayah atomically', () async {
    final source = await rootBundle.loadString(
      'assets/content/quran/tanzil-uthmani-v1.1.json',
    );
    await store.importQuranJson(source);

    await store.recordMemorizationSession(
      surah: 1,
      startAyah: 1,
      endAyah: 3,
      outcome: 'stable',
    );
    final summary = await store.memorizationSummary();
    expect(summary['stable'], 3);
  });

  test(
    'rejects memorization references outside canonical surah bounds',
    () async {
      final source = await rootBundle.loadString(
        'assets/content/quran/tanzil-uthmani-v1.1.json',
      );
      await store.importQuranJson(source);

      await expectLater(
        store.setMemorizationStatus(1, 8, 'stable'),
        throwsRangeError,
      );
      await expectLater(
        store.recordMemorizationSession(
          surah: 13,
          startAyah: 1,
          endAyah: 44,
          outcome: 'learning',
        ),
        throwsRangeError,
      );
      expect((await store.memorizationSummary())['stable'], 0);
      expect((await store.personalImpactSummary())['sessions'], 0);
    },
  );

  test('personal impact is derived from saved local activity', () async {
    final source = await rootBundle.loadString(
      'assets/content/quran/tanzil-uthmani-v1.1.json',
    );
    await store.importQuranJson(source);

    await store.recordMemorizationSession(
      surah: 2,
      startAyah: 1,
      endAyah: 2,
      outcome: 'learning',
    );
    final impact = await store.personalImpactSummary();
    expect(impact['sessions'], 1);
    expect(impact['learning_ayahs'], 2);
  });

  test(
    'downloaded text is read from local Drift rows and keeps its reader mode',
    () async {
      await database.customStatement(
        'INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(?, ?, ?, ?)',
        [2, 'البقرة', 'Al-Baqarah', 1],
      );
      await database.customStatement(
        'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
        [2, 1, 'الم ذَٰلِكَ الْكِتَابُ', 'الم ذلك الكتاب', 1, 2],
      );

      final surahs = await store.listSurahs();
      final ayahs = await store.getSurahAyahs(2);
      await store.saveReadingPosition(2, 1, readingMode: 'downloaded_text');

      expect(surahs.single['number'], 2);
      expect(ayahs.single['number'], 1);
      expect(ayahs.single['text'], 'الم ذَٰلِكَ الْكِتَابُ');
      expect(
        (await store.getReadingPosition())?.readingMode,
        'downloaded_text',
      );
    },
  );
}
