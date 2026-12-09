import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/features/quran/presentation/hafs_mushaf_screen.dart';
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


Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  // Asset decoding and async reader initialization can outlast a fixed number
  // of frames. Wait for the expected UI with a hard bound, not pumpAndSettle.
  for (var frame = 0; frame < 100 && finder.evaluate().isEmpty; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders reflowable Amiri Quran text with verse and word actions',
      (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.initializeDefaults();
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: [Locale('en')],
          home: HafsMushafScreen(),
        ),
      ),
    );
    await _pumpUntilFound(tester, find.text('عرض نصي مرن'));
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
    expect(find.byTooltip('البحث عن معنى الكلمة'), findsOneWidget);
    final saved = await database.getReadingPosition();
    expect(saved?.surahNumber, 1);
    expect(saved?.ayahNumber, 1);
    expect(saved?.readingMode, 'hafs_mushaf');
  });
}
