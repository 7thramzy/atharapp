import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/features/mvp/presentation/mvp_screens.dart';
import 'package:athaar/features/quran/presentation/hafs_mushaf_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Resolves the last locally selected Quran reader. A clean install opens the
/// verified Hafs Mushaf by default; no remote preference or account is used.
class QuranReaderEntryScreen extends ConsumerStatefulWidget {
  const QuranReaderEntryScreen({super.key});

  @override
  ConsumerState<QuranReaderEntryScreen> createState() =>
      _QuranReaderEntryScreenState();
}

class _QuranReaderEntryScreenState
    extends ConsumerState<QuranReaderEntryScreen> {
  String? _mode;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPreference());
  }

  Future<void> _loadPreference() async {
    final store = ref.read(athaarFeatureStoreProvider);
    final mode = await store.db.readMetadata('quran_display_mode');
    if (!mounted) return;
    setState(() => _mode = mode == 'text' ? 'text' : 'mushaf');
  }

  @override
  Widget build(BuildContext context) {
    final mode = _mode;
    if (mode == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return mode == 'text' ? const QuranScreen() : const HafsMushafScreen();
  }
}
