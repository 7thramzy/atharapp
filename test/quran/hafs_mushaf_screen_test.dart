import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/features/quran/presentation/hafs_mushaf_screen.dart';
import 'package:athaar/features/quran/data/tanzil_hafs_renderer_adapter.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
    'keeps the Mushaf readable at maximum text scale in dark mode',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final adapter = TanzilHafsRendererAdapter();
      await adapter.initialize();
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      await database.initializeDefaults();
      addTearDown(database.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            hafsRendererAdapterProvider.overrideWithValue(adapter),
          ],
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: const HafsMushafScreen(),
            ),
          ),
        ),
      );
      await _pumpUi(tester);

      expect(find.text('صفحة 1 / 604'), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  testWidgets(
    'renders reflowable Amiri Quran text with verse and word actions',
    (tester) async {
      final adapter = TanzilHafsRendererAdapter();
      await adapter.initialize();
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      await database.initializeDefaults();
      addTearDown(database.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            hafsRendererAdapterProvider.overrideWithValue(adapter),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en')],
            home: HafsMushafScreen(),
          ),
        ),
      );
      await _pumpUi(tester);

      expect(find.text('المصحف المعتمد — حفص عن عاصم'), findsOneWidget);
      expect(find.text('عرض نصي مرن'), findsOneWidget);
      expect(find.text('صفحة 1 / 604'), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);
      expect(find.text('بِسْمِ'), findsOneWidget);

      final pageView = find.byType(PageView);
      expect(
        find.ancestor(
          of: pageView,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Directionality &&
                widget.textDirection == TextDirection.rtl,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('بِسْمِ').first);
      await _pumpUi(tester);

      expect(find.textContaining('الكلمة 1'), findsOneWidget);
      expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_add_outlined), findsOneWidget);
      expect(find.byType(PopupMenuButton<String>), findsOneWidget);
      await tester.tap(find.byType(PopupMenuButton<String>));
      await _pumpUi(tester);
      expect(find.text('معنى الكلمة'), findsOneWidget);
      final saved = await database.getReadingPosition();
      expect(saved?.surahNumber, 1);
      expect(saved?.ayahNumber, 1);
      expect(saved?.readingMode, 'hafs_mushaf');
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
