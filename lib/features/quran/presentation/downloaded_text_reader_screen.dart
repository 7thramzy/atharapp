import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran/presentation/surah_basmala_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A fully local, reflowable Tanzil Uthmani reader backed by Drift.
/// It deliberately reads the imported canonical rows and never rewrites them.
class DownloadedTextReaderScreen extends ConsumerStatefulWidget {
  const DownloadedTextReaderScreen({
    this.initialSurahNumber,
    this.initialAyahNumber,
    super.key,
  });

  final int? initialSurahNumber;
  final int? initialAyahNumber;

  @override
  ConsumerState<DownloadedTextReaderScreen> createState() =>
      _DownloadedTextReaderScreenState();
}

class _DownloadedTextReaderScreenState
    extends ConsumerState<DownloadedTextReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _ayahKeys = <int, GlobalKey>{};
  List<Map<String, Object?>> _surahs = const [];
  List<Map<String, Object?>> _ayahs = const [];
  int _surahNumber = 1;
  int _selectedAyah = 1;
  double _fontSize = 27;
  bool _nightMode = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final store = ref.read(athaarFeatureStoreProvider);
      final saved = await store.getReadingPosition();
      final surahs = await store.listSurahs();
      if (surahs.isEmpty) {
        throw StateError('لم يتم استيراد نص Tanzil المحلي بعد.');
      }
      final requestedSurah =
          widget.initialSurahNumber ?? saved?.surahNumber ?? 1;
      final validSurah = surahs.any((row) => row['number'] == requestedSurah)
          ? requestedSurah
          : 1;
      final requestedAyah =
          widget.initialAyahNumber ?? saved?.ayahNumber ?? 1;
      final ayahs = await store.getSurahAyahs(validSurah);
      final fontValue = await store.db.readMetadata('quran_text_font_size');
      final nightValue = await store.db.readMetadata('quran_text_night_mode');
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _surahNumber = validSurah;
        _ayahs = ayahs;
        _selectedAyah = requestedAyah
            .clamp(1, ayahs.isEmpty ? 1 : ayahs.length)
            .toInt();
        _fontSize = (double.tryParse(fontValue ?? '') ?? 27)
            .clamp(18, 40)
            .toDouble();
        _nightMode = nightValue == 'true';
        _loading = false;
      });
      await store.saveReadingPosition(
        validSurah,
        _selectedAyah,
        readingMode: 'downloaded_text',
      );
      _ensureSelectedAyahVisible();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _selectSurah(int? value) async {
    if (value == null || value == _surahNumber) return;
    final rows = await ref.read(athaarFeatureStoreProvider).getSurahAyahs(value);
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _surahNumber = value;
      _ayahs = rows;
      _selectedAyah = 1;
      _ayahKeys.clear();
    });
    await ref.read(athaarFeatureStoreProvider).saveReadingPosition(
      value,
      1,
      readingMode: 'downloaded_text',
    );
    _ensureSelectedAyahVisible();
  }

  Future<void> _selectAyah(int ayahNumber) async {
    setState(() => _selectedAyah = ayahNumber);
    await ref.read(athaarFeatureStoreProvider).saveReadingPosition(
      _surahNumber,
      ayahNumber,
      readingMode: 'downloaded_text',
    );
  }

  Future<void> _moveSurah(int direction) async {
    final target = _surahNumber + direction;
    if (target < 1 || target > 114) return;
    await _selectSurah(target);
  }

  void _ensureSelectedAyahVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      // ListView.builder creates only visible cards. Estimate the target offset
      // from the actual Uthmani text lengths first, then refine with ensureVisible
      // once the selected ayah has been built by the sliver.
      final availableWidth = MediaQuery.sizeOf(context).width - 60;
      final charsPerLine = (availableWidth / (_fontSize * 0.72))
          .floor()
          .clamp(12, 40);
      var estimatedOffset = 64.0;
      for (var index = 0;
          index < _selectedAyah - 1 && index < _ayahs.length;
          index++) {
        final text = _ayahs[index]['text'] as String;
        final lines = (text.runes.length / charsPerLine).ceil();
        estimatedOffset += lines * _fontSize * 1.9 + 78;
      }
      final maxOffset = _scrollController.position.maxScrollExtent;
      _scrollController.jumpTo(
        estimatedOffset.clamp(0, maxOffset).toDouble(),
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final targetContext = _ayahKeys[_selectedAyah]?.currentContext;
        if (mounted && targetContext != null) {
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 240),
            alignment: 0.18,
          );
        }
      });
    });
  }

  Future<void> _changeFontSize(double delta) async {
    final next = (_fontSize + delta).clamp(18, 40).toDouble();
    setState(() => _fontSize = next);
    await ref.read(athaarFeatureStoreProvider).db.saveMetadata(
      key: 'quran_text_font_size',
      value: next.toString(),
    );
  }

  Future<void> _toggleNightMode() async {
    final next = !_nightMode;
    setState(() => _nightMode = next);
    await ref.read(athaarFeatureStoreProvider).db.saveMetadata(
      key: 'quran_text_night_mode',
      value: next.toString(),
    );
  }

  Future<void> _switchToMushaf() async {
    await ref.read(athaarFeatureStoreProvider).saveReadingPosition(
      _surahNumber,
      _selectedAyah,
      readingMode: 'hafs_mushaf',
    );
    if (!mounted) return;
    context.go('/quran/mushaf?surah=$_surahNumber&ayah=$_selectedAyah');
  }

  @override
  Widget build(BuildContext context) {
    final background = _nightMode
        ? const Color(0xFF171A1D)
        : const Color(0xFFF8F5EE);
    final foreground = _nightMode
        ? const Color(0xFFF1EBDD)
        : const Color(0xFF29251F);
    final selectedColor = _nightMode
        ? const Color(0xFF303A43)
        : const Color(0xFFE8E1D4);
    final selectedSurah = _surahs.where(
      (row) => row['number'] == _surahNumber,
    );
    final surahName = selectedSurah.isEmpty
        ? 'سورة $_surahNumber'
        : selectedSurah.first['name'] as String;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: const Text('النص المحلي — Tanzil Uthmani 1.1'),
        actions: [
          IconButton(
            tooltip: 'تصغير النص',
            onPressed: _loading ? null : () => _changeFontSize(-2),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'تكبير النص',
            onPressed: _loading ? null : () => _changeFontSize(2),
            icon: const Icon(Icons.text_increase_rounded),
          ),
          IconButton(
            tooltip: _nightMode ? 'الوضع النهاري' : 'الوضع الليلي',
            onPressed: _loading ? null : _toggleNightMode,
            icon: Icon(
              _nightMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: 'الانتقال إلى المصحف',
            onPressed: _loading ? null : _switchToMushaf,
            icon: const Icon(Icons.menu_book_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 36),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: foreground),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'يعتمد هذا القارئ على حزمة Tanzil المحفوظة محلياً، ولا يجلب نصاً من الشبكة.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButton<int>(
                              isExpanded: true,
                              value: _surahNumber,
                              dropdownColor: background,
                              style: TextStyle(color: foreground),
                              items: _surahs
                                  .map(
                                    (row) => DropdownMenuItem<int>(
                                      value: row['number'] as int,
                                      child: Text(
                                        '${row['number']}. ${row['name']}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _selectSurah,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Chip(
                            avatar: Icon(Icons.offline_pin, size: 18),
                            label: Text('محلي دون اتصال'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                          itemCount: _ayahs.length + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                child: Center(
                                  child: Text(
                                    surahName,
                                    style: TextStyle(
                                      color: foreground,
                                      fontFamily: 'AmiriQuran',
                                      fontSize: 25,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              );
                            }
                            final row = _ayahs[index - 1];
                            final number = row['number'] as int;
                            final rawText = row['text'] as String;
                            final displayText = SurahBasmalaHeader.displayAyahText(
                              surahNumber: _surahNumber,
                              ayahNumber: number,
                              text: rawText,
                            );
                            final selected = number == _selectedAyah;
                            return Card(
                              key: _ayahKeys.putIfAbsent(
                                number,
                                () => GlobalKey(),
                              ),
                              color: selected ? selectedColor : background,
                              elevation: 0,
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              shape: RoundedRectangleBorder(
                                side: BorderSide(
                                  color: selected
                                      ? Theme.of(context).colorScheme.primary
                                      : foreground.withValues(alpha: 0.10),
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _selectAyah(number),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      if (number == 1 &&
                                          SurahBasmalaHeader.shouldDisplay(
                                            _surahNumber,
                                          ))
                                        const Padding(
                                          padding: EdgeInsets.only(bottom: 8),
                                          child: SurahBasmalaHeader(),
                                        ),
                                      Text(
                                        displayText,
                                        textAlign: TextAlign.justify,
                                        style: TextStyle(
                                          color: foreground,
                                          fontFamily: 'AmiriQuran',
                                          fontSize: _fontSize,
                                          height: 1.9,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: AlignmentDirectional.centerStart,
                                        child: Text(
                                          '۞ $number',
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'السورة السابقة',
                              onPressed: _surahNumber > 1
                                  ? () => _moveSurah(-1)
                                  : null,
                              icon: const Icon(Icons.chevron_right_rounded),
                            ),
                            Expanded(
                              child: Text(
                                '$surahName · الآية $_selectedAyah من ${_ayahs.length}',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: foreground),
                              ),
                            ),
                            IconButton(
                              tooltip: 'السورة التالية',
                              onPressed: _surahNumber < 114
                                  ? () => _moveSurah(1)
                                  : null,
                              icon: const Icon(Icons.chevron_left_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
