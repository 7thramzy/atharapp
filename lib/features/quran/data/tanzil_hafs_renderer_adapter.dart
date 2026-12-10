import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HafsAyah {
  const HafsAyah({
    required this.surahNumber,
    required this.ayahNumber,
    required this.textUthmani,
    required this.normalizedText,
    required this.juzNumber,
    required this.pageNumber,
  });

  final int surahNumber;
  final int ayahNumber;
  final String textUthmani;
  final String normalizedText;
  final int juzNumber;
  final int pageNumber;

  factory HafsAyah.fromJson(Map<String, dynamic> json) => HafsAyah(
    surahNumber: json['surahNumber'] as int,
    ayahNumber: json['ayahNumber'] as int,
    textUthmani: json['textUthmani'] as String,
    normalizedText: json['normalizedText'] as String,
    juzNumber: json['juzNumber'] as int,
    pageNumber: json['pageNumber'] as int,
  );
}

class HafsSurah {
  const HafsSurah({
    required this.surahNumber,
    required this.nameArabic,
    required this.nameTransliteration,
    required this.ayahCount,
  });

  final int surahNumber;
  final String nameArabic;
  final String nameTransliteration;
  final int ayahCount;

  factory HafsSurah.fromJson(Map<String, dynamic> json) => HafsSurah(
    surahNumber: json['surahNumber'] as int,
    nameArabic: json['nameArabic'] as String,
    nameTransliteration: json['nameTransliteration'] as String,
    ayahCount: json['ayahCount'] as int,
  );
}

class HafsPageStart {
  const HafsPageStart({required this.surahNumber, required this.ayahNumber});

  final int surahNumber;
  final int ayahNumber;
}

abstract interface class HafsRendererAdapter {
  Future<void> initialize();
  Future<void> ensurePageFonts(int pageNumber);
  int firstVisiblePage(int pageNumber, {required bool twoPageLayout});
  HafsPageStart? pageStart(int pageNumber);
  HafsPageStart? pageEnd(int pageNumber);
  int? pageForAyah(int surahNumber, int ayahNumber);
  List<HafsAyah> ayahsForPage(int pageNumber);
  List<HafsAyah> ayahsForSurah(int surahNumber);
  List<HafsSurah> get surahs;
  HafsSurah? surahByNumber(int surahNumber);
}

/// Tanzil page numbers are logical navigation groups in this reflowable
/// renderer. They do not imply line-for-line or glyph-for-glyph Mushaf layout.
class TanzilHafsRendererAdapter implements HafsRendererAdapter {
  TanzilHafsRendererAdapter({
    AssetBundle? bundle,
    this.assetPath = 'assets/content/quran/tanzil-uthmani-v1.1.json',
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String assetPath;
  Future<void>? _initialization;
  List<HafsSurah> _surahs = const [];
  Map<int, List<HafsAyah>> _pages = const {};
  Map<int, List<HafsAyah>> _surahAyahs = const {};
  Map<String, int> _pageByAyah = const {};

  static const int totalPagesCount = 604;
  static const int totalAyahsCount = 6236;
  static const String expectedMetadataSha256 =
      '8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a';

  @override
  Future<void> initialize() => _initialization ??= _load();

  Future<void> _load() async {
    // Avoid AssetBundle.loadString's large-payload compute() path. The canonical
    // Tanzil JSON is larger than the threshold at which Flutter may spawn an
    // isolate to decode it; decoding these bytes directly is deterministic in
    // widget tests and avoids isolate/fake-async hangs.
    final data = await _bundle.load(assetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Tanzil Quran payload.');
    }
    final manifest = decoded['manifest'] as Map<String, dynamic>;
    if (manifest['metadataSha256'] != expectedMetadataSha256) {
      throw const FormatException('Unexpected Tanzil metadata fingerprint.');
    }
    final rawSurahs = decoded['surahs'] as List<dynamic>;
    final rawAyahs = decoded['ayahs'] as List<dynamic>;
    final surahs = rawSurahs
        .map((item) => HafsSurah.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    final ayahs = rawAyahs
        .map((item) => HafsAyah.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (surahs.length != 114 || ayahs.length != totalAyahsCount) {
      throw const FormatException('Tanzil payload coverage is incomplete.');
    }

    final pages = <int, List<HafsAyah>>{};
    final surahAyahs = <int, List<HafsAyah>>{};
    final pageByAyah = <String, int>{};
    var previousPage = 0;
    for (final ayah in ayahs) {
      if (ayah.pageNumber < 1 ||
          ayah.pageNumber > totalPagesCount ||
          ayah.pageNumber < previousPage) {
        throw const FormatException('Tanzil page metadata is not monotonic.');
      }
      previousPage = ayah.pageNumber;
      pages.putIfAbsent(ayah.pageNumber, () => <HafsAyah>[]).add(ayah);
      surahAyahs.putIfAbsent(ayah.surahNumber, () => <HafsAyah>[]).add(ayah);
      pageByAyah['${ayah.surahNumber}:${ayah.ayahNumber}'] = ayah.pageNumber;
    }
    if (pages.length != totalPagesCount ||
        List<int>.generate(
          totalPagesCount,
          (i) => i + 1,
        ).any((page) => !pages.containsKey(page))) {
      throw const FormatException('Tanzil metadata must cover all 604 pages.');
    }

    _surahs = surahs;
    _pages = pages.map((key, value) => MapEntry(key, List.unmodifiable(value)));
    _surahAyahs = surahAyahs.map(
      (key, value) => MapEntry(key, List.unmodifiable(value)),
    );
    _pageByAyah = pageByAyah;
  }

  @override
  Future<void> ensurePageFonts(int pageNumber) async {
    if (pageNumber < 1 || pageNumber > totalPagesCount) {
      throw RangeError.range(pageNumber, 1, totalPagesCount, 'pageNumber');
    }
  }

  @override
  int firstVisiblePage(int pageNumber, {required bool twoPageLayout}) {
    if (pageNumber < 1 || pageNumber > totalPagesCount) {
      throw RangeError.range(pageNumber, 1, totalPagesCount, 'pageNumber');
    }
    return pageNumber;
  }

  @override
  HafsPageStart? pageStart(int pageNumber) {
    final ayahs = _pages[pageNumber];
    if (ayahs == null || ayahs.isEmpty) return null;
    final first = ayahs.first;
    return HafsPageStart(
      surahNumber: first.surahNumber,
      ayahNumber: first.ayahNumber,
    );
  }

  @override
  HafsPageStart? pageEnd(int pageNumber) {
    final ayahs = _pages[pageNumber];
    if (ayahs == null || ayahs.isEmpty) return null;
    final last = ayahs.last;
    return HafsPageStart(
      surahNumber: last.surahNumber,
      ayahNumber: last.ayahNumber,
    );
  }

  @override
  int? pageForAyah(int surahNumber, int ayahNumber) =>
      _pageByAyah['$surahNumber:$ayahNumber'];

  @override
  List<HafsAyah> ayahsForPage(int pageNumber) =>
      _pages[pageNumber] ?? const <HafsAyah>[];

  @override
  List<HafsAyah> ayahsForSurah(int surahNumber) =>
      _surahAyahs[surahNumber] ?? const <HafsAyah>[];

  @override
  List<HafsSurah> get surahs => _surahs;

  @override
  HafsSurah? surahByNumber(int surahNumber) {
    if (surahNumber < 1 || surahNumber > _surahs.length) return null;
    return _surahs[surahNumber - 1];
  }
}

final hafsRendererAdapterProvider = Provider<HafsRendererAdapter>(
  (ref) => TanzilHafsRendererAdapter(),
);
