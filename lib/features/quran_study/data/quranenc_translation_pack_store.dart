import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

typedef QuranTranslationPackProgress = void Function(
  int completedSurahs,
  int totalSurahs,
  int downloadedBytes,
);

class QuranTranslationDownloadCancellation {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

class QuranTranslationDownloadCancelled implements Exception {
  const QuranTranslationDownloadCancelled();
}

/// Downloads one selected QuranEnc translation edition as 114 local surah
/// files. Completed files survive interruption and are reused on retry.
class QuranEncTranslationPackStore {
  QuranEncTranslationPackStore({
    http.Client? client,
    Future<Directory> Function()? supportDirectory,
    this.maxConcurrentDownloads = 4,
    this.requestTimeout = const Duration(seconds: 45),
  }) : _client = client ?? http.Client(),
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory;

  final http.Client _client;
  final Future<Directory> Function() _supportDirectory;
  final int maxConcurrentDownloads;
  final Duration requestTimeout;

  static const List<int> ayahCounts = [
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

  bool _closed = false;
  final Map<String, Future<void>> _editionTasks = {};
  final Set<String> _readyEditions = {};

  void close() {
    _closed = true;
    _client.close();
  }

  Future<Directory> _rootDirectory() async {
    final support = await _supportDirectory();
    final root = Directory(
      '${support.path}${Platform.pathSeparator}athaar_content'
      '${Platform.pathSeparator}quranenc_translations',
    );
    await root.create(recursive: true);
    return root;
  }

  String _safePart(String value, String label) {
    final safe = value.trim();
    if (!RegExp(r'^[A-Za-z0-9._-]{1,100}$').hasMatch(safe) ||
        safe == '.' ||
        safe == '..') {
      throw ArgumentError.value(value, label, 'Invalid edition metadata.');
    }
    return safe;
  }

  Future<Directory> _editionDirectory({
    required String key,
    required String version,
  }) async {
    final safeKey = _safePart(key, 'key');
    final safeVersion = _safePart(version, 'version');
    final root = await _rootDirectory();
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}$safeKey'
      '${Platform.pathSeparator}$safeVersion',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<void> saveCatalogue({
    required String localization,
    required List<int> bytes,
  }) async {
    final root = await _rootDirectory();
    final file = File(
      '${root.path}${Platform.pathSeparator}catalogue_$localization.json',
    );
    final partial = File('${file.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    // Keep the previous catalogue until the staged replacement is committed.
    final backup = File('${file.path}.backup');
    if (await backup.exists()) await backup.delete();
    final hadFile = await file.exists();
    if (hadFile) await file.rename(backup.path);
    try {
      await partial.rename(file.path);
    } catch (_) {
      if (hadFile && await backup.exists() && !await file.exists()) {
        await backup.rename(file.path);
      }
      rethrow;
    }
    if (await backup.exists()) await backup.delete();
  }

  Future<List<int>?> readCatalogue(String localization) async {
    final root = await _rootDirectory();
    final file = File(
      '${root.path}${Platform.pathSeparator}catalogue_$localization.json',
    );
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<bool> isEditionAvailable({
    required String key,
    required String version,
  }) async {
    final directory = await _editionDirectory(key: key, version: version);
    for (var surah = 1; surah <= 114; surah++) {
      final file = await _surahFile(directory, surah);
      if (!await _isValidSurahFile(file, surah)) return false;
    }
    return true;
  }

  Future<int> downloadedEditionBytes({
    required String key,
    required String version,
  }) async {
    final directory = await _editionDirectory(key: key, version: version);
    var total = 0;
    for (var surah = 1; surah <= 114; surah++) {
      final file = await _surahFile(directory, surah);
      if (await file.exists() && await _isValidSurahFile(file, surah)) {
        total += await file.length();
      }
    }
    return total;
  }

  /// Removes only the selected translation edition, preserving the catalogue.
  Future<void> deleteEdition({
    required String key,
    required String version,
  }) async {
    final taskKey = '${_safePart(key, 'key')}@${_safePart(version, 'version')}';
    if (_editionTasks.containsKey(taskKey)) {
      throw StateError('ألغِ تنزيل الترجمة قبل حذفها.');
    }
    final directory = await _editionDirectory(key: key, version: version);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    _readyEditions.remove(taskKey);
  }

  /// Installs the selected edition only after an explicit user action.
  Future<void> downloadEdition({
    required String key,
    required String version,
    QuranTranslationPackProgress? onProgress,
    QuranTranslationDownloadCancellation? cancellation,
  }) async {
    if (_closed) throw StateError('Translation pack store is closed.');
    final safeKey = _safePart(key, 'key');
    final safeVersion = _safePart(version, 'version');
    final taskKey = '$safeKey@$safeVersion';
    if (_readyEditions.contains(taskKey)) return;
    final pending = _editionTasks[taskKey];
    if (pending != null) {
      await pending;
      return;
    }

    final task = _downloadEdition(
      key: safeKey,
      version: safeVersion,
      onProgress: onProgress,
      cancellation: cancellation,
    );
    _editionTasks[taskKey] = task;
    try {
      await task;
    } finally {
      if (identical(_editionTasks[taskKey], task)) {
        unawaited(_editionTasks.remove(taskKey));
      }
    }
  }

  Future<void> _downloadEdition({
    required String key,
    required String version,
    QuranTranslationPackProgress? onProgress,
    QuranTranslationDownloadCancellation? cancellation,
  }) async {
    final directory = await _editionDirectory(key: key, version: version);
    var completed = 0;
    var completedBytes = 0;
    for (var start = 1; start <= 114; start += maxConcurrentDownloads) {
      if (_closed) throw StateError('Translation pack store is closed.');
      if (cancellation?.isCancelled == true) {
        throw const QuranTranslationDownloadCancelled();
      }
      final end = (start + maxConcurrentDownloads - 1).clamp(1, 114).toInt();
      final batchBytes = await Future.wait<int>([
        for (var surah = start; surah <= end; surah++)
          _ensureSurah(
            directory: directory,
            key: key,
            surah: surah,
            cancellation: cancellation,
          ).then((bytes) {
            completed++;
            return bytes;
          }),
      ]);
      completedBytes += batchBytes.fold(0, (sum, bytes) => sum + bytes);
      try {
        onProgress?.call(completed, 114, completedBytes);
      } catch (_) {
        // Presentation callbacks must not interrupt durable downloads.
      }
    }
    _readyEditions.add('$key@$version');
  }

  Future<File> _surahFile(Directory directory, int surah) async {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
    return File(
      '${directory.path}${Platform.pathSeparator}'
      'surah-${surah.toString().padLeft(3, '0')}.json',
    );
  }

  Future<int> _ensureSurah({
    required Directory directory,
    required String key,
    required int surah,
    QuranTranslationDownloadCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled == true) {
      throw const QuranTranslationDownloadCancelled();
    }
    final file = await _surahFile(directory, surah);
    final backup = File('${file.path}.backup');
    // Recover a verified backup if the app stopped between the two renames.
    if (await backup.exists()) {
      if (await _isValidSurahFile(backup, surah)) {
        if (await file.exists()) await file.delete();
        await backup.rename(file.path);
      } else {
        await backup.delete();
      }
    }
    if (await _isValidSurahFile(file, surah)) return file.length();
    final uri = Uri.https(
      'quranenc.com',
      '/api/v1/translation/sura/$key/$surah',
    );
    final request = http.Request('GET', uri)
      ..headers['Accept'] = 'application/json';
    final response = await _client.send(request).timeout(requestTimeout);
    if (response.statusCode != 200) {
      await response.stream.drain<void>();
      throw HttpException(
        'تعذر تنزيل ترجمة السورة $surah (HTTP ${response.statusCode}).',
        uri: uri,
      );
    }

    final partial = File('${file.path}.part');
    if (await partial.exists()) await partial.delete();
    final sink = partial.openWrite();
    try {
      await for (final chunk in response.stream.timeout(requestTimeout)) {
        if (cancellation?.isCancelled == true) {
          throw const QuranTranslationDownloadCancelled();
        }
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();
    } catch (_) {
      await sink.close();
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    if (!await _isValidSurahFile(partial, surah)) {
      await partial.delete();
      throw FormatException('بيانات ترجمة السورة $surah غير مكتملة.');
    }
    // Reuse the verified backup path declared during recovery.
    if (await backup.exists()) await backup.delete();
    final hadFile = await file.exists();
    if (hadFile) await file.rename(backup.path);
    try {
      await partial.rename(file.path);
    } catch (_) {
      if (hadFile && await backup.exists() && !await file.exists()) {
        await backup.rename(file.path);
      }
      rethrow;
    }
    if (await backup.exists()) await backup.delete();
    return file.length();
  }

  void _validateSurahPayload(List<int> bytes, int surah) {
    final decoded = jsonDecode(utf8.decode(bytes));
    final result = decoded is Map ? decoded['result'] : null;
    if (result is! List || result.length != ayahCounts[surah - 1]) {
      throw FormatException(
        'The translation source returned incomplete surah $surah.',
      );
    }
    for (var index = 0; index < result.length; index++) {
      final row = result[index];
      if (row is! Map ||
          int.tryParse(row['sura']?.toString() ?? '') != surah ||
          int.tryParse(row['aya']?.toString() ?? '') != index + 1 ||
          row['translation'] is! String ||
          (row['translation'] as String).isEmpty) {
        throw FormatException(
          'Invalid translation coordinate or text at $surah:${index + 1}.',
        );
      }
    }
  }

  Future<bool> _isValidSurahFile(File file, int surah) async {
    if (!await file.exists() || await file.length() == 0) return false;
    try {
      _validateSurahPayload(await file.readAsBytes(), surah);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> getAyah({
    required String key,
    required String version,
    required int surah,
    required int ayah,
    QuranTranslationPackProgress? onProgress,
  }) async {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
    if (ayah < 1 || ayah > ayahCounts[surah - 1]) {
      throw RangeError.range(ayah, 1, ayahCounts[surah - 1], 'ayah');
    }

    final directory = await _editionDirectory(key: key, version: version);
    final localFile = await _surahFile(directory, surah);
    if (!await _isValidSurahFile(localFile, surah)) {
      throw StateError(
        'Translation edition is not installed. Download it first.',
      );
    }
    final file = await _surahFile(directory, surah);
    final decoded =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final result = decoded['result'] as List<dynamic>;
    final row = result[ayah - 1] as Map<dynamic, dynamic>;
    return Map<String, dynamic>.from(row);
  }
}
