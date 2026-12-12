import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/features/quran/presentation/bookmarks_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'bookmarks screen shows saved ayah entries from local Drift storage',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.initializeDefaults();
      await db.customStatement(
        'INSERT INTO quran_surahs(surah_number,name_arabic,name_transliteration,ayah_count) VALUES(?,?,?,?)',
        [2, 'البقرة', 'Al-Baqarah', 286],
      );
      await db.customStatement(
        'INSERT INTO quran_bookmarks(id,surah_number,ayah_number,created_at) VALUES(?,?,?,?)',
        ['bookmark-1', 2, 255, '2026-12-10T00:00:00Z'],
      );
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWith((ref) => db)],
          child: const MaterialApp(home: BookmarksScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('علاماتي'), findsOneWidget);
      expect(find.text('البقرة · الآية 255'), findsOneWidget);
    },
  );
}
