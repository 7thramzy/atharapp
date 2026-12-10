import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/features/quran/presentation/downloaded_quran_reader_screen.dart';
import 'package:athaar/features/quran/presentation/hafs_mushaf_screen.dart';
import 'package:athaar/features/quran/data/tanzil_hafs_renderer_adapter.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<AppDatabase> _createDatabase() async {
  final database = AppDatabase.forTesting(NativeDatabase.memory());
  await database.initializeDefaults();
  await database.customStatement(
    'INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(?, ?, ?, ?)',
    [2, 'البقرة', 'Al-Baqarah', 286],
  );
  await database.customStatement(
    'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
    [2, 1, 'الم', 'الم', 1, 2],
  );
  await database.customStatement(
    'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
    [2, 2, 'ذَٰلِكَ الْكِتَابُ', 'ذلك الكتاب', 1, 2],
  );
  return database;
}

Future<void> _pumpUi(WidgetTester tester) async {
  // The app shell can retain an indeterminate Material animation; avoid
  // pumpAndSettle so the test waits for the reader/router without waiting
  // for unrelated perpetual tickers.
  for (var frame = 0; frame < 6; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'reader mode navigation preserves the selected ayah in Drift',
    (tester) async {
      final adapter = TanzilHafsRendererAdapter();
      await adapter.initialize();
      final database = await _createDatabase();
      addTearDown(database.close);

      final router = GoRouter(
        initialLocation: '/quran/mushaf?surah=2&ayah=2',
        routes: [
          GoRoute(
            path: '/quran/mushaf',
            builder: (context, state) => HafsMushafScreen(
              initialSurahNumber:
                  int.tryParse(state.uri.queryParameters['surah'] ?? ''),
              initialAyahNumber:
                  int.tryParse(state.uri.queryParameters['ayah'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/quran/text/:surah',
            builder: (context, state) => DownloadedQuranReaderScreen(
              surahNumber: int.parse(state.pathParameters['surah'] ?? '2'),
              initialAyahNumber:
                  int.tryParse(state.uri.queryParameters['ayah'] ?? '') ?? 1,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            hafsRendererAdapterProvider.overrideWithValue(adapter),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await _pumpUi(tester);

      expect(find.text('المصحف المعتمد — حفص عن عاصم'), findsOneWidget);
      expect(find.textContaining('السورة 2 · الآية 2'), findsOneWidget);

      await tester.tap(find.byTooltip('القراءة النصية المحلية — تنزيل'));
      await _pumpUi(tester);

      final saved = await database.getReadingPosition();
      expect(saved?.surahNumber, 2);
      expect(saved?.ayahNumber, 2);
      // The destination reader owns the active mode after navigation.
      expect(saved?.readingMode, 'downloaded_text');
      expect(find.byType(DownloadedQuranReaderScreen), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
