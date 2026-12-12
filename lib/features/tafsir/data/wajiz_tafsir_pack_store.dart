import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

typedef TafsirPackProgress = void Function(
  String fileName,
  int receivedBytes,
  int totalBytes,
);

class TafsirPackDownloadCancellation {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

class TafsirPackDownloadCancelled implements Exception {
  const TafsirPackDownloadCancelled();
}

/// First-use offline pack for the complete Al-Jami' Al-Wajiz ayah corpus.
///
/// The source revision is immutable. Each file is checked against its Git blob
/// SHA-1 and exact byte length before it is atomically made available.
class WajizTafsirPackStore {
  WajizTafsirPackStore({
    http.Client? client,
    Future<Directory> Function()? supportDirectory,
    this.requestTimeout = const Duration(minutes: 4),
    String? sourceBaseUrl,
    List<WajizTafsirPackAsset>? assets,
    this.expectedTafsirRecordCount = 6228,
    this.expectedSurahInfoCount = 114,
  }) : _client = client ?? http.Client(),
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory,
       _sourceBaseUrl = sourceBaseUrl ?? _baseUrl,
       _assets = assets ?? defaultAssets;

  final http.Client _client;
  final Future<Directory> Function() _supportDirectory;
  final Duration requestTimeout;
  final int expectedTafsirRecordCount;
  final int expectedSurahInfoCount;

  static const String sourceRevision =
      '9ebcb53f813f538aa0d5ed483d67ac7cc7f67660';
  static const String _baseUrl =
      'https://raw.githubusercontent.com/yamanamr/quran-tafsir-jami-wajiz/$sourceRevision';

  static const List<WajizTafsirPackAsset> defaultAssets = [
    WajizTafsirPackAsset(
      name: 'ayah_tafsir_db_surah_001-020.json',
      bytes: 15308197,
      gitBlobSha1: '91f4aac318a5de88caffe910f00970a126ba4d60',
      firstSurah: 1,
      lastSurah: 20,
    ),
    WajizTafsirPackAsset(
      name: 'ayah_tafsir_db_surah_021-060.json',
      bytes: 9667933,
      gitBlobSha1: '960c8d58a6c1ebe1ef0c76a3d2e4b54c4ad6cf2f',
      firstSurah: 21,
      lastSurah: 60,
    ),
    WajizTafsirPackAsset(
      name: 'ayah_tafsir_db_surah_061-114.json',
      bytes: 2420029,
      gitBlobSha1: 'd6991916a2f55fc217ed2fb1262dca62c8c9e467',
      firstSurah: 61,
      lastSurah: 114,
    ),
    WajizTafsirPackAsset(
      name: 'surah_uloom_db.json',
      bytes: 159869,
      gitBlobSha1: '7a8d296f4d03059f429538cfdb13f1bb746b1295',
      firstSurah: 1,
      lastSurah: 114,
      isSurahInfo: true,
    ),
  ];

  final String _sourceBaseUrl;
  final List<WajizTafsirPackAsset> _assets;
  Future<void>? _downloadTask;
  final Map<String, List<Map<String, dynamic>>> _decodedFiles = {};
  bool _closed = false;
  bool _ready = false;

  void close() {
    _closed = true;
    _client.close();
  }

  Future<Directory> _directory() async {
    final support = await _supportDirectory();
    final directory = Directory(
      '${support.path}${Platform.pathSeparator}athaar_content'
      '${Platform.pathSeparator}jami_wajiz_$sourceRevision',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<bool> isAvailable() async {
    if (_closed) throw StateError('Tafsir pack store is closed.');
    final directory = await _directory();
    for (final asset in _assets) {
      final file = File(
        '${directory.path}${Platform.pathSeparator}${asset.name}',
      );
      if (!await _isValid(file, asset)) return false;
    }
    return true;
  }

  Future<int> downloadedBytes() async {
    final directory = await _directory();
    var total = 0;
    for (final asset in _assets) {
      final file = File(
        '${directory.path}${Platform.pathSeparator}${asset.name}',
      );
      if (await _isValid(file, asset)) total += await file.length();
    }
    return total;
  }

  /// Removes the complete verified Wajiz pack and in-memory decoded cache.
  Future<void> deletePack() async {
    final directory = await _directory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    _decodedFiles.clear();
    _ready = false;
  }

  /// Explicit, user-initiated installation of the pinned offline pack.
  Future<void> download({
    TafsirPackProgress? onProgress,
    TafsirPackDownloadCancellation? cancellation,
  }) async {
    if (_closed) throw StateError('Tafsir pack store is closed.');
    if (_ready) return;
    final pending = _downloadTask;
    if (pending != null) {
      await pending;
      return;
    }
    final task = _downloadAll(onProgress, cancellation);
    _downloadTask = task;
    try {
      await task;
    } finally {
      if (identical(_downloadTask, task)) _downloadTask = null;
    }
  }

  Future<void> _downloadAll(
    TafsirPackProgress? onProgress,
    TafsirPackDownloadCancellation? cancellation,
  ) async {
    final directory = await _directory();
    for (final asset in _assets) {
      if (_closed) throw StateError('Tafsir pack store is closed.');
      if (cancellation?.isCancelled == true) {
        throw const TafsirPackDownloadCancelled();
      }
      final target = File(
        '${directory.path}${Platform.pathSeparator}${asset.name}',
      );
      final backup = File('${target.path}.backup');
      // Recover a valid backup left by a process interruption during commit.
      if (await backup.exists()) {
        if (await _isValid(backup, asset)) {
          if (await target.exists()) await target.delete();
          await backup.rename(target.path);
        } else {
          await backup.delete();
        }
      }
      if (await _isValid(target, asset)) continue;

      final partial = File('${target.path}.part');
      if (await partial.exists()) await partial.delete();

      final uri = Uri.parse('$_sourceBaseUrl/${asset.name}');
      final request = http.Request('GET', uri)
        ..headers['Accept'] = 'application/json';
      final response = await _client.send(request).timeout(requestTimeout);
      if (response.statusCode != 200) {
        await response.stream.drain<void>();
        throw HttpException(
          'تعذر تنزيل حزمة التفسير (HTTP ${response.statusCode}).',
          uri: uri,
        );
      }

      final sink = partial.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream.timeout(requestTimeout)) {
          if (_closed) throw StateError('Tafsir pack store is closed.');
          if (cancellation?.isCancelled == true) {
            throw const TafsirPackDownloadCancelled();
          }
          sink.add(chunk);
          received += chunk.length;
          try {
            onProgress?.call(asset.name, received, asset.bytes);
          } catch (_) {
            // A UI progress callback must not interrupt a content download.
          }
        }
        await sink.flush();
        await sink.close();
      } catch (_) {
        await sink.close();
        if (await partial.exists()) await partial.delete();
        rethrow;
      }

      if (!await _isValid(partial, asset)) {
        await partial.delete();
        throw FormatException(
          'تعذر التحقق من سلامة ملف التفسير: ${asset.name}.',
        );
      }
      // Reuse the verified backup path declared during recovery.
      if (await backup.exists()) await backup.delete();
      final hadTarget = await target.exists();
      if (hadTarget) await target.rename(backup.path);
      try {
        await partial.rename(target.path);
      } catch (_) {
        if (hadTarget && await backup.exists() && !await target.exists()) {
          await backup.rename(target.path);
        }
        rethrow;
      }
      if (await backup.exists()) await backup.delete();
    }
    var tafsirRecordCount = 0;
    final seenAyahs = <String>{};
    for (final asset in _assets.where((item) => !item.isSurahInfo)) {
      final rows = await _readRows(asset);
      tafsirRecordCount += rows.length;
      for (final row in rows) {
        final key = '${row['surah_number']}:${row['ayah_number']}';
        if (!seenAyahs.add(key)) {
          throw FormatException('Duplicate tafsir coordinate: $key.');
        }
      }
    }
    if (tafsirRecordCount != expectedTafsirRecordCount) {
      throw FormatException(
        'The Wajiz pack is incomplete: expected $expectedTafsirRecordCount ayah records, '
        'received $tafsirRecordCount.',
      );
    }
    final surahInfo = await _readRows(
      _assets.firstWhere((asset) => asset.isSurahInfo),
    );
    if (surahInfo.length != expectedSurahInfoCount) {
      throw FormatException(
        'The Wajiz pack must contain $expectedSurahInfoCount surah introductions.',
      );
    }
    _ready = true;
  }

  Future<bool> _isValid(File file, WajizTafsirPackAsset asset) async {
    if (!await file.exists() || await file.length() != asset.bytes) {
      return false;
    }
    final bytes = await file.readAsBytes();
    final header = utf8.encode('blob ${bytes.length}\u0000');
    final digest = sha1.convert([...header, ...bytes]).toString();
    if (digest != asset.gitBlobSha1) return false;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! List) return false;
      if (asset.isSurahInfo) {
        return decoded.length == expectedSurahInfoCount &&
            decoded.every((item) => item is Map && item['number'] is num);
      }
      return decoded.isNotEmpty &&
          decoded.every((item) {
            if (item is! Map) return false;
            final surah = int.tryParse(item['surah_number']?.toString() ?? '');
            final ayah = int.tryParse(item['ayah_number']?.toString() ?? '');
            return surah != null &&
                surah >= asset.firstSurah &&
                surah <= asset.lastSurah &&
                ayah != null &&
                ayah > 0 &&
                item['tafsir_text'] is String;
          });
    } catch (_) {
      return false;
    }
  }

  WajizTafsirPackAsset _assetForSurah(int surah) {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
    return _assets.firstWhere(
      (asset) =>
          !asset.isSurahInfo &&
          surah >= asset.firstSurah &&
          surah <= asset.lastSurah,
    );
  }

  Future<Map<String, dynamic>?> getAyahTafsir({
    required int surah,
    required int ayah,
  }) async {
    final asset = _assetForSurah(surah);
    final rows = await _readRows(asset);
    for (final row in rows) {
      final rowSurah = int.tryParse(row['surah_number']?.toString() ?? '');
      final rowAyah = int.tryParse(row['ayah_number']?.toString() ?? '');
      if (rowSurah == surah && rowAyah == ayah) return row;
    }
    return null;
  }

  Future<Map<String, dynamic>?> getSurahInfo(int surah) async {
    final asset = _assets.last;
    final rows = await _readRows(asset);
    for (final row in rows) {
      if (int.tryParse(row['number']?.toString() ?? '') == surah) return row;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _readRows(
    WajizTafsirPackAsset asset,
  ) async {
    final cached = _decodedFiles[asset.name];
    if (cached != null) return cached;
    final directory = await _directory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}${asset.name}',
    );
    if (!await _isValid(file, asset)) {
      throw StateError('ملفات التفسير غير مكتملة. أعد تنزيل الحزمة.');
    }
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! List) {
      throw const FormatException('صيغة حزمة التفسير غير صحيحة.');
    }
    final rows = decoded
        .whereType<Map<dynamic, dynamic>>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
    _decodedFiles[asset.name] = rows;
    return rows;
  }
}

class WajizTafsirPackAsset {
  const WajizTafsirPackAsset({
    required this.name,
    required this.bytes,
    required this.gitBlobSha1,
    required this.firstSurah,
    required this.lastSurah,
    this.isSurahInfo = false,
  });

  final String name;
  final int bytes;
  final String gitBlobSha1;
  final int firstSurah;
  final int lastSurah;
  final bool isSurahInfo;
}
