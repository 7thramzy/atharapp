import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/quran_study/presentation/tasmi_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Tasmi screen exposes live and record-then-analyze modes', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          athaarFeatureStoreProvider.overrideWithValue(_FakeFeatureStore()),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const TasmiScreen(
            surahNumber: 1,
            initialAyah: 1,
            surahName: 'الفاتحة',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('بدء التسميع'), findsOneWidget);
    expect(find.byTooltip('تلميح بالحرف الأول'), findsOneWidget);
    expect(find.byTooltip('إظهار النص مؤقتاً'), findsOneWidget);
    expect(find.byTooltip('تراجع عن آخر كلمة'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(find.text('التسميع الحي'), findsOneWidget);
    expect(find.text('التسجيل ثم التحليل'), findsOneWidget);

    await tester.tap(find.text('التسجيل ثم التحليل'));
    await tester.pumpAndSettle();

    expect(find.text('التسجيل ثم التحليل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tasmi screen opens an offline verse completion quiz', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          athaarFeatureStoreProvider.overrideWithValue(_FakeFeatureStore()),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const TasmiScreen(
            surahNumber: 1,
            initialAyah: 1,
            surahName: 'الفاتحة',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    await tester.tap(find.text('اختبر حفظك'));
    await tester.pumpAndSettle();
    expect(find.text('أكمل الآية'), findsOneWidget);
    expect(find.textContaining('بِسْمِ اللَّهِ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeFeatureStore implements AthaarFeatureStore {
  @override
  Future<List<Map<String, Object?>>> getSurahAyahs(int surah) async => [
    {'number': 1, 'text': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ'},
    {'number': 2, 'text': 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ'},
  ];

  @override
  Future<void> recordTasmiSession({
    required int surah,
    required int startAyah,
    required int endAyah,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
