import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/features/quran/presentation/quran_reader_entry_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('restores downloaded-text mode from the local reading position', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
    await db.customStatement(
      'INSERT INTO quran_surahs(surah_number, name_arabic, name_transliteration, ayah_count) VALUES(?, ?, ?, ?)',
      [2, 'البقرة', 'Al-Baqarah', 1],
    );
    await db.customStatement(
      'INSERT INTO quran_ayahs(surah_number, ayah_number, text_uthmani, normalized_text, juz_number, page_number) VALUES(?, ?, ?, ?, ?, ?)',
      [2, 1, 'الم', 'الم', 1, 2],
    );
    await db.saveReadingPosition(
      surahNumber: 2,
      ayahNumber: 1,
      readingMode: 'downloaded_text',
    );
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
        ],
        child: const MaterialApp(home: QuranReaderEntryScreen()),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('النص المحلي — Tanzil Uthmani 1.1'), findsOneWidget);
    expect(find.text('الم'), findsOneWidget);
    expect((await db.getReadingPosition())?.readingMode, 'downloaded_text');
  });
}
