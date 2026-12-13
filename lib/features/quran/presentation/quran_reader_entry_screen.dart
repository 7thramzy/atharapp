import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/quran/presentation/downloaded_text_reader_screen.dart';
import 'package:athaar/features/quran/presentation/hafs_mushaf_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Restores the last reader mode from the local Drift reading-position row.
class QuranReaderEntryScreen extends ConsumerStatefulWidget {
  const QuranReaderEntryScreen({super.key});

  @override
  ConsumerState<QuranReaderEntryScreen> createState() =>
      _QuranReaderEntryScreenState();
}

class _QuranReaderEntryScreenState
    extends ConsumerState<QuranReaderEntryScreen> {
  late final Future<ReadingPosition?> _savedPosition;

  @override
  void initState() {
    super.initState();
    _savedPosition = ref.read(athaarFeatureStoreProvider).getReadingPosition();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ReadingPosition?>(
      future: _savedPosition,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final saved = snapshot.data;
        if (saved?.readingMode == 'downloaded_text') {
          return DownloadedTextReaderScreen(
            initialSurahNumber: saved!.surahNumber,
            initialAyahNumber: saved.ayahNumber,
          );
        }
        return HafsMushafScreen(
          initialSurahNumber: saved?.surahNumber,
          initialAyahNumber: saved?.ayahNumber,
        );
      },
    );
  }
}
