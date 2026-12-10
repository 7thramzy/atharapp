import 'package:athaar/features/quran/data/tanzil_hafs_renderer_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tanzil Hafs reader adapter', () {
    late TanzilHafsRendererAdapter adapter;

    setUp(() {
      adapter = TanzilHafsRendererAdapter();
    });

    test('loads the complete canonical Tanzil corpus and metadata', () async {
      await adapter.initialize();

      expect(adapter.surahs, hasLength(114));
      expect(adapter.ayahsForSurah(1), hasLength(7));
      expect(adapter.ayahsForSurah(2), hasLength(286));
      expect(adapter.ayahsForPage(1).first.surahNumber, 1);
      expect(adapter.ayahsForPage(1).first.ayahNumber, 1);
      expect(adapter.ayahsForPage(604).last.surahNumber, 114);
      expect(adapter.ayahsForPage(604).last.ayahNumber, 6);
    }, timeout: const Timeout(Duration(seconds: 45)));

    test('maps all 6,236 ayahs into all 604 logical page groups', () async {
      await adapter.initialize();

      var total = 0;
      for (var page = 1; page <= 604; page++) {
        final ayahs = adapter.ayahsForPage(page);
        expect(ayahs, isNotEmpty, reason: 'Page $page must not be empty.');
        total += ayahs.length;
        final start = adapter.pageStart(page)!;
        final end = adapter.pageEnd(page)!;
        expect(adapter.pageForAyah(start.surahNumber, start.ayahNumber), page);
        expect(adapter.pageForAyah(end.surahNumber, end.ayahNumber), page);
      }
      expect(total, 6236);
      expect(adapter.pageForAyah(1, 1), 1);
      expect(adapter.pageForAyah(2, 1), 2);
      expect(adapter.pageForAyah(114, 6), 604);
    }, timeout: const Timeout(Duration(seconds: 45)));

    test(
      'keeps text pagination independent of two-page visual layout',
      () async {
        await adapter.initialize();
        expect(adapter.firstVisiblePage(2, twoPageLayout: true), 2);
        expect(adapter.firstVisiblePage(2, twoPageLayout: false), 2);
        await adapter.ensurePageFonts(604);
        expect(() => adapter.pageStart(605), returnsNormally);
        expect(adapter.pageStart(605), isNull);
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test('retains original Uthmani text and surah-opening letters', () async {
      await adapter.initialize();
      final opening = adapter.ayahsForSurah(13).first;
      expect(opening.textUthmani, contains('الٓمٓر'));
      expect(adapter.surahByNumber(13)?.nameArabic, 'الرعد');
    }, timeout: const Timeout(Duration(seconds: 45)));
  });
}
