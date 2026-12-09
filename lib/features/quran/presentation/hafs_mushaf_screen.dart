import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran/data/quran_lexicon_entry.dart';
import 'package:athaar/features/quran/data/quran_lexicon_store.dart';
import 'package:athaar/features/quran/data/quran_reader_routes.dart';
import 'package:athaar/features/quran/data/tanzil_hafs_renderer_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class HafsMushafScreen extends ConsumerStatefulWidget {
  const HafsMushafScreen({
    this.initialSurahNumber,
    this.initialAyahNumber,
    super.key,
  });

  final int? initialSurahNumber;
  final int? initialAyahNumber;

  @override
  ConsumerState<HafsMushafScreen> createState() => _HafsMushafScreenState();
}

class _HafsMushafScreenState extends ConsumerState<HafsMushafScreen> {
  static const _totalPages = 604;

  PageController? _pageController;
  int _currentPage = 1;
  int _loadGeneration = 0;
  bool _initializing = true;
  bool _loadingPage = false;
  String? _error;
  _SelectedAyah? _selectedAyah;
  late final QuranLexiconStore _lexiconStore;

  @override
  void initState() {
    super.initState();
    _lexiconStore = QuranLexiconStore();
    unawaited(_initialize());
  }

  @override
  void dispose() {
    _pageController?.dispose();
    _lexiconStore.close();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final adapter = ref.read(hafsRendererAdapterProvider);
      await adapter.initialize();
      final store = ref.read(athaarFeatureStoreProvider);
      final savedPosition = await store.getReadingPosition();
      await store.db.saveMetadata(key: 'quran_display_mode', value: 'mushaf');
      final requestedSurah = widget.initialSurahNumber;
      final requestedAyah = widget.initialAyahNumber ?? 1;
      final requestedPage = requestedSurah == null
          ? null
          : adapter.pageForAyah(requestedSurah, requestedAyah);
      final savedPage = savedPosition == null
          ? null
          : adapter.pageForAyah(
              savedPosition.surahNumber,
              savedPosition.ayahNumber,
            );
      final restoredPage = requestedPage ?? savedPage ?? 1;
      final restoredPosition = requestedPage != null
          ? _SelectedAyah(
              surahNumber: requestedSurah!,
              ayahNumber: requestedAyah,
            )
          : savedPosition != null && savedPage != null
              ? _SelectedAyah(
                  surahNumber: savedPosition.surahNumber,
                  ayahNumber: savedPosition.ayahNumber,
                )
              : null;
      final start = adapter.pageStart(restoredPage);
      final position = restoredPosition ??
          _SelectedAyah(
            surahNumber: start?.surahNumber ?? 1,
            ayahNumber: start?.ayahNumber ?? 1,
          );
      await adapter.ensurePageFonts(restoredPage);
      if (!mounted) return;
      await store.saveReadingPosition(
        position.surahNumber,
        position.ayahNumber,
        readingMode: 'hafs_mushaf',
      );
      if (!mounted) return;
      _currentPage = restoredPage;
      _selectedAyah = restoredPosition;
      _pageController = PageController(initialPage: restoredPage - 1);
      setState(() => _initializing = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = error.toString();
      });
    }
  }

  void _onPageChanged(int pageNumber) {
    if (pageNumber < 1 || pageNumber > _totalPages) return;
    if (pageNumber == _currentPage && !_loadingPage) return;
    unawaited(_loadPage(pageNumber));
  }

  Future<void> _loadPage(int pageNumber) async {
    final generation = ++_loadGeneration;
    setState(() {
      _currentPage = pageNumber;
      _selectedAyah = null;
      _loadingPage = true;
      _error = null;
    });
    try {
      final adapter = ref.read(hafsRendererAdapterProvider);
      await adapter.ensurePageFonts(pageNumber);
      if (!mounted || generation != _loadGeneration) return;
      final start = adapter.pageStart(pageNumber);
      if (start != null) {
        await ref.read(athaarFeatureStoreProvider).saveReadingPosition(
          start.surahNumber,
          start.ayahNumber,
          readingMode: 'hafs_mushaf',
        );
      }
    } catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() => _loadingPage = false);
      }
    }
  }

  void _onWordTap(
    int surahNumber,
    int ayahNumber,
    int wordIndex,
    String rawWord,
  ) {
    setState(() {
      _selectedAyah = _SelectedAyah(
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        wordIndex: wordIndex,
        word: rawWord,
      );
    });
    unawaited(ref.read(athaarFeatureStoreProvider).saveReadingPosition(
      surahNumber,
      ayahNumber,
      readingMode: 'hafs_mushaf',
    ));
  }

  void _onVerseTap(int surahNumber, int ayahNumber) {
    setState(() {
      _selectedAyah = _SelectedAyah(
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      );
    });
    unawaited(ref.read(athaarFeatureStoreProvider).saveReadingPosition(
      surahNumber,
      ayahNumber,
      readingMode: 'hafs_mushaf',
    ));
  }

  void _clearSelection() => setState(() => _selectedAyah = null);

  Future<void> _openDownloadedText() async {
    final adapter = ref.read(hafsRendererAdapterProvider);
    final saved = await ref.read(athaarFeatureStoreProvider).getReadingPosition();
    final pageStart = adapter.pageStart(_currentPage);
    final surahNumber = _selectedAyah?.surahNumber ??
        saved?.surahNumber ?? pageStart?.surahNumber ?? 1;
    final ayahNumber = _selectedAyah?.ayahNumber ??
        saved?.ayahNumber ?? pageStart?.ayahNumber ?? 1;
    await ref.read(athaarFeatureStoreProvider).saveReadingPosition(
      surahNumber,
      ayahNumber,
      readingMode: 'hafs_mushaf',
    );
    if (!mounted) return;
    await context.push<void>(QuranReaderRoutes.downloadedText(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
    ));
  }

  Future<void> _lookupSelectedWord() async {
    final word = _selectedAyah?.word;
    if (word == null) return;
    final lookup = _lexiconStore.lookup(word);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _LexiconLookupSheet(word: word, lookup: lookup),
    );
  }

  Future<void> _bookmarkSelectedAyah() async {
    final selected = _selectedAyah;
    if (selected == null) return;
    await ref.read(athaarFeatureStoreProvider).addBookmark(
      selected.surahNumber,
      selected.ayahNumber,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ علامة الآية في أثَر')),
    );
  }

  Future<void> _askForPage() async {
    final controller = TextEditingController(text: '$_currentPage');
    final requestedPage = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('الانتقال إلى صفحة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'رقم الصفحة من 1 إلى 604',
          ),
          onSubmitted: (value) =>
              Navigator.of(dialogContext).pop(int.tryParse(value)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(int.tryParse(controller.text)),
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || requestedPage == null) return;
    if (requestedPage < 1 || requestedPage > _totalPages) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الصفحة خارج النطاق')),
      );
      return;
    }
    await _pageController?.animateToPage(
      requestedPage - 1,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _movePage(int direction) async {
    final targetIndex = (_currentPage - 1 + direction)
        .clamp(0, _totalPages - 1)
        .toInt();
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    await controller.animateToPage(
      targetIndex,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final adapter = ref.watch(hafsRendererAdapterProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: const Text('المصحف المعتمد — حفص عن عاصم'),
        actions: [
          IconButton(
            tooltip: 'القراءة النصية المحلية — تنزيل',
            onPressed: _initializing || _error != null ? null : _openDownloadedText,
            icon: const Icon(Icons.article_outlined),
          ),
          IconButton(
            tooltip: 'الانتقال إلى صفحة',
            onPressed: _initializing || _error != null ? null : _askForPage,
            icon: const Icon(Icons.find_in_page_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: _initializing
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('جاري تجهيز نص المصحف والخط المحلي...'),
                  ],
                ),
              )
            : _error != null
                ? _ErrorState(message: _error!)
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Chip(
                              avatar: Icon(Icons.verified_outlined, size: 18),
                              label: Text('حفص عن عاصم · Tanzil Uthmani 1.1'),
                            ),
                            const Chip(
                              avatar: Icon(Icons.text_fields_rounded, size: 18),
                              label: Text('عرض نصي مرن'),
                            ),
                            Chip(
                              avatar: const Icon(Icons.auto_stories_outlined, size: 18),
                              label: Text('صفحة $_currentPage / $_totalPages'),
                            ),
                          ],
                        ),
                      ),
                      if (_selectedAyah != null)
                        _SelectedAyahPanel(
                          selection: _selectedAyah!,
                          onBookmark: _bookmarkSelectedAyah,
                          onDictionary: _lookupSelectedWord,
                          onShare: () => context.push<void>(
                            '/share-ayah/${_selectedAyah!.surahNumber}/${_selectedAyah!.ayahNumber}',
                          ),
                          onStudy: () => context.push<void>(
                            '/quran/study/${_selectedAyah!.surahNumber}/${_selectedAyah!.ayahNumber}',
                          ),
                          onClear: _clearSelection,
                        ),
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Directionality(
                                textDirection: TextDirection.rtl,
                                child: PageView.builder(
                                  controller: _pageController!,
                                  itemCount: _totalPages,
                                  onPageChanged: (index) => _onPageChanged(index + 1),
                                  itemBuilder: (context, index) => _TanzilTextPage(
                                    adapter: adapter,
                                    ayahs: adapter.ayahsForPage(index + 1),
                                    selectedAyah: _selectedAyah,
                                    isDark: isDark,
                                    onVerseTap: _onVerseTap,
                                    onWordTap: _onWordTap,
                                  ),
                                ),
                              ),
                            ),
                            if (_loadingPage)
                              const Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: LinearProgressIndicator(minHeight: 2),
                              ),
                          ],
                        ),
                      ),
                      _PageNavigation(
                        currentPage: _currentPage,
                        onPrevious: () => _movePage(-1),
                        onNext: () => _movePage(1),
                        onSelectPage: _askForPage,
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _TanzilTextPage extends StatelessWidget {
  const _TanzilTextPage({
    required this.adapter,
    required this.ayahs,
    required this.selectedAyah,
    required this.isDark,
    required this.onVerseTap,
    required this.onWordTap,
  });

  final HafsRendererAdapter adapter;
  final List<HafsAyah> ayahs;
  final _SelectedAyah? selectedAyah;
  final bool isDark;
  final void Function(int surahNumber, int ayahNumber) onVerseTap;
  final void Function(int surahNumber, int ayahNumber, int wordIndex, String rawWord)
      onWordTap;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      key: ValueKey(ayahs.isEmpty ? 'empty' : ayahs.first.pageNumber),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      itemCount: ayahs.length,
      itemBuilder: (context, index) {
        final ayah = ayahs[index];
        final surah = adapter.surahByNumber(ayah.surahNumber);
        final isSelected = selectedAyah?.surahNumber == ayah.surahNumber &&
            selectedAyah?.ayahNumber == ayah.ayahNumber;
        final words = ayah.textUthmani.trim().split(RegExp(r'\s+'));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ayah.ayahNumber == 1 && surah != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12, top: 8),
                child: Center(
                  child: Text(
                    surah.nameArabic,
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFamily: 'AmiriQuran',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            Material(
              color: isSelected
                  ? Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.55)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onVerseTap(ayah.surahNumber, ayah.ayahNumber),
                onLongPress: () => onVerseTap(ayah.surahNumber, ayah.ayahNumber),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  child: Wrap(
                    textDirection: TextDirection.rtl,
                    alignment: WrapAlignment.start,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 2,
                    runSpacing: 4,
                    children: [
                      for (var wordIndex = 0; wordIndex < words.length; wordIndex++)
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => onWordTap(
                            ayah.surahNumber,
                            ayah.ayahNumber,
                            wordIndex,
                            words[wordIndex],
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                            decoration: BoxDecoration(
                              color: selectedAyah?.surahNumber == ayah.surahNumber &&
                                      selectedAyah?.ayahNumber == ayah.ayahNumber &&
                                      selectedAyah?.wordIndex == wordIndex
                                  ? Theme.of(context).colorScheme.tertiaryContainer
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              words[wordIndex],
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: 27,
                                height: 1.85,
                                color: isDark
                                    ? const Color(0xFFF1EBDD)
                                    : const Color(0xFF29251F),
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 5),
                        child: Text(
                          '۞ ${ayah.ayahNumber}',
                          textDirection: TextDirection.rtl,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 8),
          ],
        );
      },
    );
  }
}

class _SelectedAyahPanel extends StatelessWidget {
  const _SelectedAyahPanel({
    required this.selection,
    required this.onBookmark,
    required this.onDictionary,
    required this.onShare,
    required this.onStudy,
    required this.onClear,
  });

  final _SelectedAyah selection;
  final VoidCallback onBookmark;
  final VoidCallback onDictionary;
  final VoidCallback onShare;
  final VoidCallback onStudy;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final subtitle = selection.wordIndex == null
        ? 'السورة ${selection.surahNumber} · الآية ${selection.ayahNumber}'
        : 'السورة ${selection.surahNumber} · الآية ${selection.ayahNumber} · الكلمة ${selection.wordIndex! + 1}';

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selection.word != null)
                    Text(
                      selection.word!,
                      textDirection: TextDirection.rtl,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'التفسير والترجمة والتلاوة',
              onPressed: onStudy,
              icon: const Icon(Icons.menu_book_outlined),
            ),
            if (selection.word != null)
              IconButton.filledTonal(
                tooltip: 'البحث عن معنى الكلمة',
                onPressed: onDictionary,
                icon: const Icon(Icons.translate_rounded),
              ),
            IconButton.filledTonal(
              tooltip: 'مشاركة الآية',
              onPressed: onShare,
              icon: const Icon(Icons.image_outlined),
            ),
            IconButton.filledTonal(
              tooltip: 'حفظ علامة للآية',
              onPressed: onBookmark,
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
            IconButton(
              tooltip: 'إغلاق التحديد',
              onPressed: onClear,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageNavigation extends StatelessWidget {
  const _PageNavigation({
    required this.currentPage,
    required this.onPrevious,
    required this.onNext,
    required this.onSelectPage,
  });

  final int currentPage;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSelectPage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Row(
        children: [
          IconButton(
            tooltip: 'الصفحة السابقة',
            onPressed: currentPage > 1 ? onPrevious : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          Expanded(
            child: Center(
              child: TextButton(
                onPressed: onSelectPage,
                child: Text('صفحة $currentPage من 604'),
              ),
            ),
          ),
          IconButton(
            tooltip: 'الصفحة التالية',
            onPressed: currentPage < 604 ? onNext : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 36),
            const SizedBox(height: 12),
            const Text(
              'تعذّر تهيئة قارئ حفص',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SelectableText(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('العودة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LexiconLookupSheet extends StatelessWidget {
  const _LexiconLookupSheet({required this.word, required this.lookup});

  final String word;
  final Future<QuranLexiconEntry> lookup;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: FutureBuilder<QuranLexiconEntry>(
            future: lookup,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'لم يتوفر مدخل لهذه الكلمة حالياً. إذا سبق تنزيله فسيظهر دون اتصال.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              final entry = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    entry.term,
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: SelectableText(
                        entry.text,
                        textDirection: TextDirection.rtl,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(height: 1.8),
                      ),
                    ),
                  ),
                  const Divider(),
                  Text(
                    'المصدر: ${QuranLexiconEntry.sourceName}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    '${QuranLexiconEntry.licenseName} — ${QuranLexiconEntry.licenseUrl}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (entry.revisionId != null)
                    Text(
                      'مراجعة المصدر #${entry.revisionId}'
                      '${entry.revisionTimestamp == null ? '' : ' · ${entry.revisionTimestamp}'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse(entry.sourceUrl)),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('فتح صفحة المصدر'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'هذا مدخل معجمي مجتمعي وليس تفسيراً للآية أو حكماً شرعياً. يُحفظ بعد أول جلب لاستخدامه دون اتصال.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SelectedAyah {
  const _SelectedAyah({
    required this.surahNumber,
    required this.ayahNumber,
    this.wordIndex,
    this.word,
  });

  final int surahNumber;
  final int ayahNumber;
  final int? wordIndex;
  final String? word;
}
