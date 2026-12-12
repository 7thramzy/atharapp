import 'package:athaar/features/downloads/presentation/downloads_screen.dart';
import 'package:athaar/features/quran_study/data/offline_recitation_store.dart';
import 'package:athaar/features/quran_study/data/quran_audio_player_provider.dart';
import 'package:athaar/features/quran_study/data/quran_study_repository.dart';
import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeStudyRepository extends QuranStudyRepository {
  @override
  Future<bool> isTafsirPackAvailable() async => false;

  @override
  Future<int> downloadedTafsirBytes() async => 0;

  @override
  Future<List<QuranTranslationEdition>> getTranslations({
    String? language,
    String localization = 'ar',
  }) async => const [
    QuranTranslationEdition(
      key: 'sample',
      title: 'ترجمة تجريبية',
      languageCode: 'ar',
      version: '1',
      description: '',
      direction: 'rtl',
    ),
  ];

  @override
  Future<List<QuranAudioEdition>> getAudioEditions() async => const [
    QuranAudioEdition(
      identifier: 'sample-reciter',
      name: 'قارئ تجريبي',
      englishName: 'Sample reciter',
    ),
  ];

  @override
  Future<bool> isTranslationEditionAvailable({
    required String key,
    required String version,
  }) async => false;

  @override
  Future<int> downloadedTranslationBytes({
    required String key,
    required String version,
  }) async => 0;
}

class _FakeOfflineRecitationStore extends OfflineRecitationStore {
  @override
  Future<Set<int>> downloadedSurahs(String edition) async => <int>{};

  @override
  Future<int> downloadedBytes(String edition) async => 0;
}

class _FakeTasmiEngine extends TasmiEngine {
  @override
  Future<bool> isModelAvailable() async => false;

  @override
  Future<void> ensureModel({
    TasmiDownloadProgress? onProgress,
    bool Function()? isCancelled,
  }) async {}

  @override
  Future<void> deleteModel() async {}

  @override
  void close() {}
}

void main() {
  testWidgets(
    'unified downloads hub shows actual optional packs and offline core',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            quranStudyRepositoryProvider.overrideWith(
              (ref) => _FakeStudyRepository(),
            ),
            offlineRecitationStoreProvider.overrideWith(
              (ref) => _FakeOfflineRecitationStore(),
            ),
            tasmiEngineProvider.overrideWith((ref) => _FakeTasmiEngine()),
          ],
          child: const MaterialApp(home: DownloadsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('القرآن الكريم'), findsOneWidget);
      expect(find.textContaining('مدمج ويعمل أوفلاين'), findsOneWidget);
      expect(find.text('الأذكار'), findsOneWidget);
      expect(find.textContaining('مدمجة وتعمل أوفلاين'), findsOneWidget);
      expect(find.text('تفسير الوجيز'), findsOneWidget);
      expect(find.text('ترجمات QuranEnc'), findsOneWidget);
      expect(find.text('التلاوات الصوتية'), findsOneWidget);
      expect(find.text('محرك التسميع Sherpa-ONNX'), findsOneWidget);
      expect(find.text('تنزيل القرآن'), findsNothing);
      expect(find.text('تنزيل / إعادة المحاولة'), findsNWidgets(4));
    },
  );
}
