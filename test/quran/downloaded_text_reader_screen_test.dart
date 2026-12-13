import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/features/quran/presentation/downloaded_text_reader_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<AppDatabase> _databaseWithLocalQuran() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  await db.initializeDefaults();
  await db.customStatement(
    'INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(?, ?, ?, ?)',
    [2, 'البقرة', 'Al-Baqarah', 2],
  );
  await db.customStatement(
    'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
    [2, 1, 'الم ذَٰلِكَ الْكِتَابُ', 'الم ذلك الكتاب', 1, 2],
  );
  await db.customStatement(
    'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
    [2, 2, 'لَا رَيْبَ فِيهِ', 'لا ريب فيه', 1, 2],
  );
  return db;
}

Future<void> _pumpReader(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opens the standalone reader from local Drift Quran rows', (
    tester,
  ) async {
    final db = await _databaseWithLocalQuran();
    addTearDown(db.close);
    final router = GoRouter(
      initialLocation: '/quran/text?surah=2&ayah=1',
      routes: [
        GoRoute(
          path: '/quran/text',
          builder: (context, state) => DownloadedTextReaderScreen(
            initialSurahNumber: int.tryParse(
              state.uri.queryParameters['surah'] ?? '',
            ),
            initialAyahNumber: int.tryParse(
              state.uri.queryParameters['ayah'] ?? '',
            ),
          ),
        ),
        GoRoute(
          path: '/quran/mushaf',
          builder: (context, state) =>
              const Scaffold(body: Text('Mushaf mode')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => db)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await _pumpReader(tester);

    expect(find.text('النص المحلي — Tanzil Uthmani 1.1'), findsOneWidget);
    expect(find.text('البقرة'), findsOneWidget);
    expect(find.text('الم ذَٰلِكَ الْكِتَابُ'), findsOneWidget);
    expect(find.text('محلي دون اتصال'), findsOneWidget);

    final saved = await db.getReadingPosition();
    expect(saved?.surahNumber, 2);
    expect(saved?.ayahNumber, 1);
    expect(saved?.readingMode, 'downloaded_text');
  });

  testWidgets(
    'ayah navigation, typography and night contrast persist offline',
    (tester) async {
      final db = await _databaseWithLocalQuran();
      addTearDown(db.close);
      await db.saveReadingPosition(
        surahNumber: 2,
        ayahNumber: 1,
        readingMode: 'downloaded_text',
      );
      final router = GoRouter(
        initialLocation: '/quran/text?surah=2&ayah=1',
        routes: [
          GoRoute(
            path: '/quran/text',
            builder: (context, state) => DownloadedTextReaderScreen(
              initialSurahNumber: 2,
              initialAyahNumber: 1,
            ),
          ),
          GoRoute(
            path: '/quran/mushaf',
            builder: (context, state) =>
                const Scaffold(body: Text('Mushaf mode')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => db)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await _pumpReader(tester);

      await tester.tap(find.text('لَا رَيْبَ فِيهِ'));
      await _pumpReader(tester);
      expect((await db.getReadingPosition())?.ayahNumber, 2);

      await tester.tap(find.byTooltip('تكبير النص'));
      await _pumpReader(tester);
      expect(await db.readMetadata('quran_text_font_size'), '29.0');

      await tester.tap(find.byTooltip('الوضع الليلي'));
      await _pumpReader(tester);
      expect(await db.readMetadata('quran_text_night_mode'), 'true');
      expect((await db.getReadingPosition())?.readingMode, 'downloaded_text');
    },
  );
}
