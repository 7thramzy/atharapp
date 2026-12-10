import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:athaar/features/tafsir/data/wajiz_tafsir_pack_store.dart';
import 'package:athaar/features/quran_study/data/quranenc_translation_pack_store.dart';
import 'package:athaar/features/quran_study/data/offline_recitation_store.dart';

final quranStudyRepositoryProvider = Provider<QuranStudyRepository>((ref) {
  final repository = QuranStudyRepository();
  ref.onDispose(repository.close);
  return repository;
});

class QuranStudyRepository {
  QuranStudyRepository({
    http.Client? client,
    WajizTafsirPackStore? tafsirPackStore,
    QuranEncTranslationPackStore? translationPackStore,
    this._saveReciterCatalogue,
    this._readReciterCatalogue,
  }) : _client = client ?? http.Client(),
       _tafsirPackStore = tafsirPackStore ?? WajizTafsirPackStore(),
       _translationPackStore =
           translationPackStore ?? QuranEncTranslationPackStore(),
       _recitationStore = OfflineRecitationStore();

  final http.Client _client;
  final WajizTafsirPackStore _tafsirPackStore;
  final QuranEncTranslationPackStore _translationPackStore;
  final OfflineRecitationStore _recitationStore;
  final Future<void> Function(List<int> bytes)? _saveReciterCatalogue;
  final Future<List<int>?> Function()? _readReciterCatalogue;

  static const _quranEncHost = 'quranenc.com';
  static const _audioHost = 'api.alquran.cloud';
  static const _requestTimeout = Duration(seconds: 15);

  void close() {
    _client.close();
    _tafsirPackStore.close();
    _translationPackStore.close();
    _recitationStore.close();
  }

  Future<List<QuranTranslationEdition>> getTranslations({
    String? language,
    String localization = 'ar',
  }) async {
    final path = language == null
        ? '/api/v1/translations/list/'
        : '/api/v1/translations/list/$language/';
    List<int> bytes;
    try {
      final response = await _client
          .get(
            Uri.https(_quranEncHost, path, {'localization': localization}),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw QuranStudyException(
          'translation catalogue request failed (HTTP ${response.statusCode}).',
        );
      }
      bytes = response.bodyBytes;
      try {
        await _translationPackStore.saveCatalogue(
          localization: localization,
          bytes: bytes,
        );
      } catch (_) {
        // A cache write failure must not block the live catalogue response.
      }
    } catch (error, stackTrace) {
      List<int>? cached;
      try {
        cached = await _translationPackStore.readCatalogue(localization);
      } catch (_) {
        // The network error remains the actionable failure.
      }
      if (cached == null) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      bytes = cached;
    }

    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const FormatException(
        'QuranEnc returned an invalid translation catalogue.',
      );
    }
    final rows = decoded['translations'];
    if (rows is! List) {
      throw const FormatException(
        'QuranEnc returned an invalid translation catalogue.',
      );
    }
    return rows
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (row) =>
              QuranTranslationEdition.fromJson(Map<String, dynamic>.from(row)),
        )
        .where((edition) => edition.key.isNotEmpty)
        .toList(growable: false);
  }

  Future<bool> isTranslationEditionAvailable({
    required String key,
    required String version,
  }) => _translationPackStore.isEditionAvailable(key: key, version: version);

  Future<int> downloadedTranslationBytes({
    required String key,
    required String version,
  }) =>
      _translationPackStore.downloadedEditionBytes(key: key, version: version);

  Future<void> downloadTranslationEdition({
    required String key,
    required String version,
    QuranTranslationPackProgress? onProgress,
    QuranTranslationDownloadCancellation? cancellation,
  }) => _translationPackStore.downloadEdition(
    key: key,
    version: version,
    onProgress: onProgress,
    cancellation: cancellation,
  );

  Future<void> deleteTranslationEdition({
    required String key,
    required String version,
  }) => _translationPackStore.deleteEdition(key: key, version: version);

  Future<void> deleteTafsirPack() => _tafsirPackStore.deletePack();

  Future<bool> isTafsirPackAvailable() => _tafsirPackStore.isAvailable();

  Future<int> downloadedTafsirBytes() => _tafsirPackStore.downloadedBytes();

  Future<void> downloadTafsirPack({
    TafsirPackProgress? onProgress,
    TafsirPackDownloadCancellation? cancellation,
  }) => _tafsirPackStore.download(
    onProgress: onProgress,
    cancellation: cancellation,
  );

  Future<QuranTranslationText> getTranslation({
    required String key,
    required String version,
    required int surah,
    required int ayah,
  }) async {
    _validateAyah(surah, ayah);
    if (key.trim().isEmpty || version.trim().isEmpty) {
      throw ArgumentError('A translation key and exact version are required.');
    }
    final result = await _translationPackStore.getAyah(
      key: key,
      version: version,
      surah: surah,
      ayah: ayah,
    );
    if (result == null) {
      throw const FormatException(
        'QuranEnc returned no translation for the requested ayah.',
      );
    }
    return QuranTranslationText.fromJson(result);
  }

  Future<QuranTafsirText> getTafsir({
    required int surah,
    required int ayah,
  }) async {
    _validateAyah(surah, ayah);
    final row = await _tafsirPackStore.getAyahTafsir(surah: surah, ayah: ayah);
    if (row == null) {
      throw const QuranStudyException(
        'لا يتوفر تفسير لهذا الموضع في الحزمة المحفوظة.',
      );
    }
    final tafsir = QuranTafsirText(
      text: _asString(row['tafsir_text']),
      surahNumber: _asInt(row['surah_number']),
      ayahNumber: _asInt(row['ayah_number']),
    );
    if (tafsir.text.isEmpty ||
        tafsir.surahNumber != surah ||
        tafsir.ayahNumber != ayah) {
      throw const FormatException(
        'The offline tafsir pack returned an invalid ayah record.',
      );
    }
    return tafsir;
  }

  Future<List<QuranAudioEdition>> getAudioEditions() async {
    List<int> bytes;
    try {
      final response = await _client
          .get(
            Uri.https(_audioHost, '/v1/edition', {
              'format': 'audio',
              'language': 'ar',
              'type': 'versebyverse',
            }),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_requestTimeout);
      final decoded = _decodeMap(response, 'recitation catalogue');
      if (decoded['data'] is! List) {
        throw const FormatException(
          'AlQuran Cloud returned an invalid recitation catalogue.',
        );
      }
      bytes = response.bodyBytes;
      try {
        final saveCatalogue = _saveReciterCatalogue;
        if (saveCatalogue != null) {
          await saveCatalogue(bytes);
        } else {
          await _recitationStore.saveEditionCatalogue(bytes);
        }
      } catch (_) {
        // A cache write failure must not block the live catalogue response.
      }
    } catch (error, stackTrace) {
      List<int>? cached;
      try {
        final readCatalogue = _readReciterCatalogue;
        cached = readCatalogue != null
            ? await readCatalogue()
            : await _recitationStore.readEditionCatalogue();
      } catch (_) {
        // Preserve the original network/provider error when no cache is usable.
      }
      if (cached == null) Error.throwWithStackTrace(error, stackTrace);
      bytes = cached;
    }

    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map || decoded['data'] is! List) {
      throw const FormatException(
        'AlQuran Cloud returned an invalid recitation catalogue.',
      );
    }
    return (decoded['data'] as List)
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (row) => QuranAudioEdition.fromJson(Map<String, dynamic>.from(row)),
        )
        .where((edition) => edition.identifier.isNotEmpty)
        .toList(growable: false);
  }

  Future<Uri> getAyahAudioUri({
    required int surah,
    required int ayah,
    required String edition,
  }) async {
    _validateAyah(surah, ayah);
    if (!RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(edition)) {
      throw ArgumentError.value(edition, 'edition');
    }
    final reference = '$surah:$ayah';
    final response = await _client
        .get(
          Uri.https(_audioHost, '/v1/ayah/$reference/$edition'),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(_requestTimeout);
    final decoded = _decodeMap(response, 'recitation audio');
    final data = decoded['data'];
    if (data is! Map) {
      throw const FormatException(
        'AlQuran Cloud returned an invalid audio response.',
      );
    }
    final audio = data['audio'] ?? data['url'];
    if (audio is! String || audio.isEmpty) {
      throw const FormatException(
        'No audio is available for this ayah and reciter.',
      );
    }
    final uri = Uri.tryParse(audio);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'cdn.islamic.network' ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException(
        'The recitation source returned an untrusted audio URL.',
      );
    }
    return uri;
  }

  Map<String, dynamic> _decodeMap(http.Response response, String label) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw QuranStudyException(
        '$label request failed (HTTP ${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw FormatException('Invalid $label response.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  // Standard Hafs/Madinah ayah counts, indexed by surah number - 1.
  // Validate the actual surah boundary instead of accepting any ayah <= 286.
  static const List<int> _ayahCounts = [
    7,
    286,
    200,
    176,
    120,
    165,
    206,
    75,
    129,
    109,
    123,
    111,
    43,
    52,
    99,
    128,
    111,
    110,
    98,
    135,
    112,
    78,
    118,
    64,
    77,
    227,
    93,
    88,
    69,
    60,
    34,
    30,
    73,
    54,
    45,
    83,
    182,
    88,
    75,
    85,
    54,
    53,
    89,
    59,
    37,
    35,
    38,
    29,
    18,
    45,
    60,
    49,
    62,
    55,
    78,
    96,
    29,
    22,
    24,
    13,
    14,
    11,
    11,
    18,
    12,
    12,
    30,
    52,
    52,
    44,
    28,
    28,
    20,
    56,
    40,
    31,
    50,
    40,
    46,
    42,
    29,
    19,
    36,
    25,
    22,
    17,
    19,
    26,
    30,
    20,
    15,
    21,
    11,
    8,
    8,
    19,
    5,
    8,
    8,
    11,
    11,
    8,
    3,
    9,
    5,
    4,
    7,
    3,
    6,
    3,
    5,
    4,
    5,
    6,
  ];

  static void _validateAyah(int surah, int ayah) {
    if (surah < 1 ||
        surah > _ayahCounts.length ||
        ayah < 1 ||
        ayah > _ayahCounts[surah - 1]) {
      throw RangeError('Invalid Quran reference $surah:$ayah.');
    }
  }
}

class QuranTranslationEdition {
  const QuranTranslationEdition({
    required this.key,
    required this.title,
    required this.languageCode,
    required this.version,
    required this.description,
    required this.direction,
    this.lastUpdated,
  });

  final String key;
  final String title;
  final String languageCode;
  final String version;
  final String description;
  final String direction;
  final int? lastUpdated;

  factory QuranTranslationEdition.fromJson(Map<String, dynamic> json) {
    return QuranTranslationEdition(
      key: _asString(json['key']),
      title: _asString(json['title']),
      languageCode: _asString(json['language_iso_code']),
      version: _asString(json['version']),
      description: _asString(json['description']),
      direction: _asString(json['direction']).isEmpty
          ? 'ltr'
          : _asString(json['direction']),
      lastUpdated: _asInt(json['last_update']),
    );
  }
}

class QuranTranslationText {
  const QuranTranslationText({
    required this.text,
    required this.footnotes,
    required this.surahNumber,
    required this.ayahNumber,
  });

  final String text;
  final String footnotes;
  final int? surahNumber;
  final int? ayahNumber;

  factory QuranTranslationText.fromJson(Map<String, dynamic> json) {
    return QuranTranslationText(
      text: _asString(json['translation']),
      footnotes: _asString(json['footnotes']),
      surahNumber: _asInt(json['sura']),
      ayahNumber: _asInt(json['aya']),
    );
  }
}

class QuranTafsirText {
  const QuranTafsirText({
    required this.text,
    required this.surahNumber,
    required this.ayahNumber,
  });

  final String text;
  final int? surahNumber;
  final int? ayahNumber;

  factory QuranTafsirText.fromJson(Map<String, dynamic> json) {
    return QuranTafsirText(
      text: _asString(json['text']),
      surahNumber: _asInt(json['surah']),
      ayahNumber: _asInt(json['ayah']),
    );
  }
}

class QuranAudioEdition {
  const QuranAudioEdition({
    required this.identifier,
    required this.name,
    required this.englishName,
  });

  final String identifier;
  final String name;
  final String englishName;

  factory QuranAudioEdition.fromJson(Map<String, dynamic> json) {
    return QuranAudioEdition(
      identifier: _asString(json['identifier']),
      name: _asString(json['name']),
      englishName: _asString(json['englishName']),
    );
  }

  String get displayName => name.isNotEmpty ? name : englishName;
}

class QuranStudyException implements Exception {
  const QuranStudyException(this.message);

  final String message;

  @override
  String toString() => message;
}

String _asString(Object? value) => value == null ? '' : value.toString();

int? _asInt(Object? value) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '');
}
