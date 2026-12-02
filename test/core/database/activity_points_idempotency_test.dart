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

    final quran = await rootBundle.loadString(
      'assets/content/quran/tanzil-uthmani-v1.1.json',
    );
    await store.importQuranJson(quran);
  });

  tearDown(() async => database.close());

  test('repeating the same memorization range on one local day does not inflate points', () async {
    await store.recordMemorizationSession(
      surah: 2,
      startAyah: 1,
      endAyah: 5,
      outcome: 'learning',
      notes: 'المحاولة الأولى',
    );
    await store.recordMemorizationSession(
      surah: 2,
      startAyah: 1,
      endAyah: 5,
      outcome: 'needs_revision',
      notes: 'مراجعة إضافية',
    );

    final summary = await store.activityPointsSummary();
    expect(summary['points'], 5);
    expect(summary['events'], 1);
    expect(summary['memorization_points'], 5);
    expect(summary['memorization_events'], 1);

    // Both practice sessions remain in the user's history; only the
    // activity-points ledger is deduplicated for this range and local day.
    final impact = await store.personalImpactSummary();
    expect(impact['sessions'], 2);
  });

  test(
    'tasmi practice awards one idempotent event per ayah range and local day',
    () async {
      await store.recordTasmiSession(surah: 2, startAyah: 1, endAyah: 5);
      await store.recordTasmiSession(surah: 2, startAyah: 1, endAyah: 5);

      final summary = await store.activityPointsSummary();
      expect(summary['points'], 5);
      expect(summary['events'], 1);
      expect(summary['tasmi_points'], 5);
      expect(summary['tasmi_events'], 1);

      final impact = await store.personalImpactSummary();
      expect(impact['tasmi_sessions'], 1);
      expect(impact['sessions'], 0);
    },
  );

  test('different tasmi ranges remain separate activity events', () async {
    await store.recordTasmiSession(surah: 2, startAyah: 1, endAyah: 5);
    await store.recordTasmiSession(surah: 2, startAyah: 6, endAyah: 10);

    final summary = await store.activityPointsSummary();
    expect(summary['points'], 10);
    expect(summary['events'], 2);
    expect(summary['tasmi_points'], 10);
    expect(summary['tasmi_events'], 2);

    final impact = await store.personalImpactSummary();
    expect(impact['tasmi_sessions'], 2);
    expect(impact['sessions'], 0);
  });

  test('tasmi rejects invalid Quran ranges without awarding points', () async {
    await expectLater(
      store.recordTasmiSession(surah: 2, startAyah: 1, endAyah: 287),
      throwsRangeError,
    );
    await expectLater(
      store.recordTasmiSession(surah: 115, startAyah: 1, endAyah: 1),
      throwsRangeError,
    );
    await expectLater(
      store.recordTasmiSession(surah: 2, startAyah: 0, endAyah: 1),
      throwsArgumentError,
    );
    await expectLater(
      store.recordTasmiSession(surah: 2, startAyah: 6, endAyah: 5),
      throwsArgumentError,
    );

    final summary = await store.activityPointsSummary();
    expect(summary['points'], 0);
    expect(summary['events'], 0);
    expect(summary['tasmi_points'], 0);
    expect(summary['tasmi_events'], 0);
  });

  test('different memorization ranges and reading completion earn separate activity points', () async {
    await store.recordMemorizationSession(
      surah: 2,
      startAyah: 1,
      endAyah: 5,
      outcome: 'learning',
    );
    await store.recordMemorizationSession(
      surah: 2,
      startAyah: 6,
      endAyah: 10,
      outcome: 'learning',
    );
    await store.recordReadingCompletion('2:255');

    final summary = await store.activityPointsSummary();
    expect(summary['points'], 11);
    expect(summary['events'], 3);
    expect(summary['reading_points'], 1);
    expect(summary['reading_events'], 1);
    expect(summary['memorization_points'], 10);
    expect(summary['memorization_events'], 2);
  });
}
