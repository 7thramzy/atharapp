import 'dart:async';
import 'dart:collection';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran/data/quran_lexicon_entry.dart';
import 'package:athaar/features/quran/data/quran_lexicon_store.dart';
import 'package:athaar/features/quran/data/tanzil_hafs_renderer_adapter.dart';
import 'package:athaar/features/quran/presentation/surah_basmala_header.dart';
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
  bool _initializing = true;
  String? _error;
  bool _userInteracted = false;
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
      final requestedSurah = widget.initialSurahNumber;
      final requestedAyah = widget.initialAyahNumber ?? 1;
      final requestedPage = requestedSurah == null
          ? null
          : adapter.pageForAyah(requestedSurah, requestedAyah);
      _currentPage = requestedPage ?? 1;
      _pageController = PageController(initialPage: _currentPage - 1);
      if (!mounted) return;
      setState(() {
        _initializing = false;
        if (requestedSurah != null) {
          _selectedAyah = _SelectedAyah(
            surahNumber: requestedSurah,
            ayahNumber: requestedAyah,
          );
        }
      });

      if (requestedPage != null) {
        unawaited(
          ref
              .read(athaarFeatureStoreProvider)
              .saveReadingPosition(
                requestedSurah!,
                requestedAyah,
                readingMode: 'hafs_mushaf',
              ),
        );
      } else {
        unawaited(_restoreSavedPosition(adapter));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _restoreSavedPosition(HafsRendererAdapter adapter) async {
    try {
      final saved = await ref
          .read(athaarFeatureStoreProvider)
          .getReadingPosition();
      if (!mounted || saved == null || _userInteracted) return;
      final page = adapter.pageForAyah(saved.surahNumber, saved.ayahNumber);
      if (page == null) return;
      setState(() {
        _currentPage = page;
        _selectedAyah = _SelectedAyah(
          surahNumber: saved.surahNumber,
          ayahNumber: saved.ayahNumber,
        );
      });
      if (page != 1) _pageController?.jumpToPage(page - 1);
    } catch (_) {
      // Restoring a previous position is best-effort; the reader remains usable.
    }
  }

  void _onPageChanged(int pageNumber) {
    if (pageNumber < 1 || pageNumber > _totalPages) return;
    if (pageNumber == _currentPage) return;
    _userInteracted = true;
    final start = ref.read(hafsRendererAdapterProvider).pageStart(pageNumber);
    setState(() {
      _currentPage = pageNumber;
      _selectedAyah = null;
    });
    if (start != null) {
      unawaited(
        ref
            .read(athaarFeatureStoreProvider)
            .saveReadingPosition(
              start.surahNumber,
              start.ayahNumber,
              readingMode: 'hafs_mushaf',
            ),
      );
    }
  }

  void _onWordTap(
    int surahNumber,
    int ayahNumber,
    int wordIndex,
    String rawWord,
  ) {
    _userInteracted = true;
    setState(() {
      _selectedAyah = _SelectedAyah(
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        wordIndex: wordIndex,
        word: rawWord,
      );
    });
    unawaited(
      ref
          .read(athaarFeatureStoreProvider)
          .saveReadingPosition(
            surahNumber,
            ayahNumber,
            readingMode: 'hafs_mushaf',
          ),
    );
  }

  void _onVerseTap(int surahNumber, int ayahNumber) {
    _userInteracted = true;
    setState(() {
      _selectedAyah = _SelectedAyah(
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      );
    });
    unawaited(
      ref
          .read(athaarFeatureStoreProvider)
          .saveReadingPosition(
            surahNumber,
            ayahNumber,
            readingMode: 'hafs_mushaf',
          ),
    );
  }

  void _clearSelection() => setState(() => _selectedAyah = null);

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

  Future<void> _addNoteToSelectedAyah() async {
    final selection = _selectedAyah;
    if (selection == null) return;
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ملاحظة خاصة للآية'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'اكتب ملاحظتك واحفظها محلياً',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || note.trim().isEmpty) return;
    await ref
        .read(athaarFeatureStoreProvider)
        .saveNote(selection.surahNumber, selection.ayahNumber, note.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم حفظ الملاحظة محلياً')));
  }

  void _openTasmiForSelectedAyah() {
    final selection = _selectedAyah;
    if (selection == null) return;
    unawaited(
      context.push<void>(
        '/tasmi?surah=${selection.surahNumber}&ayah=${selection.ayahNumber}',
      ),
    );
  }

  Future<void> _bookmarkSelectedAyah() async {
    final selected = _selectedAyah;
    if (selected == null) return;
    await ref
        .read(athaarFeatureStoreProvider)
        .addBookmark(selected.surahNumber, selected.ayahNumber);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('تم حفظ علامة الآية في أثَر')));
  }

  Future<void> _openDownloadedTextReader() async {
    final adapter = ref.read(hafsRendererAdapterProvider);
    final location = _selectedAyah == null
        ? adapter.pageStart(_currentPage)
        : HafsPageStart(
            surahNumber: _selectedAyah!.surahNumber,
            ayahNumber: _selectedAyah!.ayahNumber,
          );
    if (location == null) return;
    await ref
        .read(athaarFeatureStoreProvider)
        .saveReadingPosition(
          location.surahNumber,
          location.ayahNumber,
          readingMode: 'downloaded_text',
        );
    if (!mounted) return;
    context.go(
      '/quran/text?surah=${location.surahNumber}&ayah=${location.ayahNumber}',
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('رقم الصفحة خارج النطاق')));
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
            tooltip: 'علاماتي المحفوظة',
            onPressed: () => context.push<void>('/quran/bookmarks'),
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          IconButton(
            tooltip: 'فهرس السور والبحث',
            onPressed: () => context.push<void>('/quran/index'),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'فتح القارئ النصي المحلي',
            onPressed: _initializing || _error != null
                ? null
                : _openDownloadedTextReader,
            icon: const Icon(Icons.subject_rounded),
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
                          avatar: const Icon(
                            Icons.auto_stories_outlined,
                            size: 18,
                          ),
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
                      onNote: _addNoteToSelectedAyah,
                      onTasmi: _openTasmiForSelectedAyah,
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
                              onPageChanged: (index) =>
                                  _onPageChanged(index + 1),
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
  final void Function(
    int surahNumber,
    int ayahNumber,
    int wordIndex,
    String rawWord,
  )
  onWordTap;

  static String _arabicIndicNumber(int value) => value
      .toString()
      .split('')
      .map((digit) => '٠١٢٣٤٥٦٧٨٩'[int.parse(digit)])
      .join();

  static final LinkedHashMap<int, List<_CachedAyahLayout>> _pageLayoutCache =
      LinkedHashMap<int, List<_CachedAyahLayout>>();

  static List<_CachedAyahLayout> _layoutForPage(
    int pageNumber,
    List<HafsAyah> ayahs,
    HafsRendererAdapter adapter,
  ) {
    final cacheKey = Object.hash(identityHashCode(adapter), pageNumber);
    final cached = _pageLayoutCache.remove(cacheKey);
    if (cached != null) {
      _pageLayoutCache[pageNumber] = cached;
      return cached;
    }
    final layout = List<_CachedAyahLayout>.unmodifiable(
      ayahs.map((ayah) {
        final displayText = SurahBasmalaHeader.displayAyahText(
          surahNumber: ayah.surahNumber,
          ayahNumber: ayah.ayahNumber,
          text: ayah.textUthmani,
        );
        return _CachedAyahLayout(
          ayah: ayah,
          surahName: adapter.surahByNumber(ayah.surahNumber)?.nameArabic,
          words: List<String>.unmodifiable(
            displayText.trim().split(RegExp(r'\s+')),
          ),
        );
      }),
    );
    _pageLayoutCache[cacheKey] = layout;
    if (_pageLayoutCache.length > 12) {
      _pageLayoutCache.remove(_pageLayoutCache.keys.first);
    }
    return layout;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textScaler = MediaQuery.textScalerOf(context);
    final markerFontSize = textScaler.scale(13);
    final markerScale = (markerFontSize / 13).clamp(1.0, 2.5).toDouble();
    final ink = isDark ? const Color(0xFFF1EBDD) : const Color(0xFF29251F);
    final spans = <InlineSpan>[];
    final pageNumber = ayahs.isEmpty ? 0 : ayahs.first.pageNumber;
    final pageLayout = _layoutForPage(pageNumber, ayahs, adapter);

    for (final layout in pageLayout) {
      final ayah = layout.ayah;
      final words = layout.words;

      if (ayah.ayahNumber == 1 && layout.surahName != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 8),
                child: Center(
                  child: Text(
                    layout.surahName!,
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFamily: 'AmiriQuran',
                      fontWeight: FontWeight.w700,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      if (ayah.ayahNumber == 1 &&
          SurahBasmalaHeader.shouldDisplay(ayah.surahNumber)) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: const SurahBasmalaHeader(),
              ),
            ),
          ),
        );
      }

      for (var wordIndex = 0; wordIndex < words.length; wordIndex++) {
        final isWordSelected =
            selectedAyah?.surahNumber == ayah.surahNumber &&
            selectedAyah?.ayahNumber == ayah.ayahNumber &&
            selectedAyah?.wordIndex == wordIndex;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Semantics(
              button: true,
              label:
                  'سورة ${ayah.surahNumber}، آية ${ayah.ayahNumber}، ${words[wordIndex]}',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onWordTap(
                  ayah.surahNumber,
                  ayah.ayahNumber,
                  wordIndex,
                  words[wordIndex],
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isWordSelected
                        ? colorScheme.tertiaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    words[wordIndex],
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 27,
                      height: 1.9,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        spans.add(const TextSpan(text: ' '));
      }

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Semantics(
            button: true,
            label: 'تحديد الآية ${ayah.ayahNumber}',
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => onVerseTap(ayah.surahNumber, ayah.ayahNumber),
              child: Container(
                constraints: BoxConstraints(
                  minWidth: 42 * markerScale,
                  minHeight: 42 * markerScale,
                ),
                alignment: Alignment.center,
                margin: EdgeInsetsDirectional.only(
                  start: 5 * markerScale,
                  end: 3 * markerScale,
                ),
                padding: EdgeInsets.symmetric(horizontal: 7 * markerScale),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: const Color(0xFFC5A46D),
                    width: 1.2,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '﴿${_arabicIndicNumber(ayah.ayahNumber)}﴾',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: markerFontSize,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      spans.add(const TextSpan(text: '  '));
    }

    return ColoredBox(
      color: isDark ? const Color(0xFF171F1A) : const Color(0xFFFAF8F2),
      child: SingleChildScrollView(
        key: ValueKey(ayahs.isEmpty ? 'empty' : ayahs.first.pageNumber),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: RichText(
            textScaler: MediaQuery.textScalerOf(context),
            textAlign: TextAlign.justify,
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'AmiriQuran',
                fontSize: 27,
                height: 2.05,
                color: ink,
              ),
              children: spans,
            ),
          ),
        ),
      ),
    );
  }
}

class _CachedAyahLayout {
  const _CachedAyahLayout({
    required this.ayah,
    required this.surahName,
    required this.words,
  });

  final HafsAyah ayah;
  final String? surahName;
  final List<String> words;
}

class _SelectedAyahPanel extends StatelessWidget {
  const _SelectedAyahPanel({
    required this.selection,
    required this.onBookmark,
    required this.onDictionary,
    required this.onShare,
    required this.onStudy,
    required this.onNote,
    required this.onTasmi,
    required this.onClear,
  });

  final _SelectedAyah selection;
  final VoidCallback onBookmark;
  final VoidCallback onDictionary;
  final VoidCallback onShare;
  final VoidCallback onStudy;
  final VoidCallback onNote;
  final VoidCallback onTasmi;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final subtitle = selection.wordIndex == null
        ? 'السورة ${selection.surahNumber} · الآية ${selection.ayahNumber}'
        : 'السورة ${selection.surahNumber} · الآية ${selection.ayahNumber} · الكلمة ${selection.wordIndex! + 1}';

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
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
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق التحديد',
                  onPressed: onClear,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 6,
              runSpacing: 4,
              children: [
                _AyahAction(
                  tooltip: 'التفسير والترجمة والتلاوة',
                  icon: Icons.menu_book_outlined,
                  onPressed: onStudy,
                ),
                _AyahAction(
                  tooltip: 'التسميع الآلي',
                  icon: Icons.mic_none_rounded,
                  onPressed: onTasmi,
                ),
                _AyahAction(
                  tooltip: 'حفظ علامة للآية',
                  icon: Icons.bookmark_add_outlined,
                  onPressed: onBookmark,
                ),
                PopupMenuButton<String>(
                  tooltip: 'إجراءات إضافية',
                  icon: const Icon(Icons.more_horiz_rounded),
                  onSelected: (action) {
                    switch (action) {
                      case 'dictionary':
                        onDictionary();
                        break;
                      case 'note':
                        onNote();
                        break;
                      case 'share':
                        onShare();
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    if (selection.word != null)
                      const PopupMenuItem(
                        value: 'dictionary',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.translate_rounded),
                          title: Text('معنى الكلمة'),
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'note',
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.note_add_outlined),
                        title: Text('إضافة ملاحظة'),
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'share',
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.image_outlined),
                        title: Text('مشاركة الآية'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AyahAction extends StatelessWidget {
  const _AyahAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon),
  );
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
