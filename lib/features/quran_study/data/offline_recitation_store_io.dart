import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Cooperative cancellation for a user-initiated recitation download.
/// The partial file and its bitrate metadata are deliberately retained.
class OfflineRecitationDownloadCancellation {
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  void throwIfCancelled() {
    if (isCancelled) throw const OfflineRecitationDownloadCancelled();
  }
}

class OfflineRecitationDownloadCancelled implements Exception {
  const OfflineRecitationDownloadCancelled();

  @override
  String toString() => 'The audio download was cancelled.';
}

/// Private, user-initiated AlQuran Cloud surah downloads.
///
/// Files stay in the app support directory. They are never exported or
/// uploaded. The CDN's documented surah endpoint serves one file per surah,
/// which avoids making thousands of separate ayah download requests.
class OfflineRecitationStore {
  OfflineRecitationStore({
    http.Client? client,
    Future<Directory> Function()? supportDirectory,
  }) : _client = client ?? http.Client(),
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory;

  final http.Client _client;
  final Future<Directory> Function() _supportDirectory;

  bool get isSupported => true;

  static const _bitrates = <int>[128, 64, 48, 40, 32, 192];

  String _validatedEdition(String edition) {
    final value = edition.trim();
    if (value == '.' ||
        value == '..' ||
        value.contains('..') ||
        !RegExp(r'^[a-zA-Z0-9._-]{1,80}$').hasMatch(value)) {
      throw ArgumentError.value(
        edition,
        'edition',
        'Invalid audio edition identifier.',
      );
    }
    return value;
  }

  void _validateSurah(int surah) {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
  }

  Future<Directory> _editionDirectory(String edition) async {
    final safeEdition = _validatedEdition(edition);
    final base = await _supportDirectory();
    final directory = Directory(
      '${base.path}${Platform.pathSeparator}athaar_recitations'
      '${Platform.pathSeparator}$safeEdition',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> _fileFor(String edition, int surah) async {
    _validateSurah(surah);
    final directory = await _editionDirectory(edition);
    final number = surah.toString().padLeft(3, '0');
    return File('${directory.path}${Platform.pathSeparator}surah-$number.mp3');
  }

  Future<String?> localSurahPath({
    required String edition,
    required int surah,
  }) async {
    final file = await _fileFor(edition, surah);
    if (!await file.exists() || await file.length() == 0) return null;
    return file.path;
  }

  Future<bool> isSurahDownloaded({
    required String edition,
    required int surah,
  }) async => (await localSurahPath(edition: edition, surah: surah)) != null;

  Future<Set<int>> downloadedSurahs(String edition) async {
    final directory = await _editionDirectory(edition);
    final result = <int>{};
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final match = RegExp(r'^surah-(\d{3})\.mp3$')
          .firstMatch(entity.uri.pathSegments.last);
      if (match == null) continue;
      final number = int.tryParse(match.group(1)!);
      if (number != null &&
          number >= 1 &&
          number <= 114 &&
          await entity.length() > 0) {
        result.add(number);
      }
    }
    return result;
  }

  Future<int> downloadedBytes(String edition) async {
    final directory = await _editionDirectory(edition);
    var totalBytes = 0;
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith('surah-') || !name.endsWith('.mp3')) continue;
      final digits = name.substring(6, name.length - 4);
      if (digits.length != 3 || int.tryParse(digits) == null) continue;
      final length = await entity.length();
      if (length > 0) totalBytes += length;
    }
    return totalBytes;
  }

  Future<List<String>> downloadedEditions() async {
    final base = await _supportDirectory();
    final root = Directory(
      '${base.path}${Platform.pathSeparator}athaar_recitations',
    );
    if (!await root.exists()) return const <String>[];

    final editions = <String>[];
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final name = entity.uri.pathSegments
          .where((segment) => segment.isNotEmpty)
          .lastOrNull;
      if (name == null) continue;
      try {
        final safe = _validatedEdition(name);
        if ((await downloadedSurahs(safe)).isNotEmpty) {
          editions.add(safe);
        }
      } on ArgumentError {
        // Ignore unexpected directory names.
      }
    }
    editions.sort();
    return editions;
  }

  Future<bool> hasPartialSurah({
    required String edition,
    required int surah,
  }) async {
    final target = await _fileFor(edition, surah);
    final partial = File('${target.path}.part');
    return await partial.exists() && await partial.length() > 0;
  }

  void _validateAudioContentType(Map<String, String> headers) {
    final raw = headers['content-type']?.split(';').first.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return;
    final allowed =
        raw.startsWith('audio/') ||
        raw == 'application/octet-stream' ||
        raw == 'binary/octet-stream';
    if (!allowed) {
      throw FormatException('Unexpected audio content type: $raw.');
    }
  }

  int _validateContentRange({
    required Map<String, String> headers,
    required int existingBytes,
    required int? contentLength,
  }) {
    final raw = headers['content-range']?.trim();
    if (raw == null || raw.isEmpty) {
      throw const FormatException(
        'Missing Content-Range header for 206 Partial Content response.',
      );
    }
    final match = RegExp(
      r'^bytes\s+(\d+)-(\d+)/(\d+|\*)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match == null) {
      throw FormatException('Invalid Content-Range header: $raw.');
    }
    final start = int.tryParse(match.group(1)!);
    final end = int.tryParse(match.group(2)!);
    final totalRaw = match.group(3)!;
    if (start == null || end == null || start != existingBytes || end < start) {
      throw FormatException(
        'Mismatched Content-Range ($raw) for offset $existingBytes.',
      );
    }
    final chunkLength = end - start + 1;
    if (contentLength != null && chunkLength != contentLength) {
      throw FormatException(
        'Content-Range length ($chunkLength) does not match Content-Length ($contentLength).',
      );
    }
    if (totalRaw == '*') {
      throw const FormatException(
        'Content-Range must include the complete representation length.',
      );
    }
    final total = int.tryParse(totalRaw);
    if (total == null || total <= end) {
      throw FormatException('Invalid Content-Range total in: $raw.');
    }
    if (end != total - 1) {
      throw FormatException(
        'Resumed Content-Range must reach the final byte ($raw).',
      );
    }
    return total;
  }

  Future<String> downloadSurah({
    required String edition,
    required int surah,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    OfflineRecitationDownloadCancellation? cancellation,
  }) async {
    void reportProgress(int received, int? total) {
      try {
        onProgress?.call(received, total);
      } catch (_) {
        // A presentation callback must not interrupt a durable file download.
      }
    }

    _validateSurah(surah);
    cancellation?.throwIfCancelled();
    reportProgress(0, null);
    final safeEdition = _validatedEdition(edition);
    final target = await _fileFor(safeEdition, surah);
    if (await target.exists() && await target.length() > 0) return target.path;

    final partial = File('${target.path}.part');
    final partialMetadata = File('${target.path}.part.meta');
    Object? lastError;
    final savedBitrateAtStart = await partialMetadata.exists()
        ? int.tryParse((await partialMetadata.readAsString()).trim())
        : null;
    final orderedBitrates =
        savedBitrateAtStart != null && _bitrates.contains(savedBitrateAtStart)
        ? <int>[
            savedBitrateAtStart,
            ..._bitrates.where((bitrate) => bitrate != savedBitrateAtStart),
          ]
        : _bitrates;

    for (final bitrate in orderedBitrates) {
      final uri = Uri.https(
        'cdn.islamic.network',
        '/quran/audio-surah/$bitrate/$safeEdition/$surah.mp3',
      );

      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          // A partial file is resumable only against the same bitrate URL.
          // Legacy partials without metadata are discarded to prevent mixed encodings.
          final savedBitrate = await partialMetadata.exists()
              ? int.tryParse((await partialMetadata.readAsString()).trim())
              : null;
          if (await partial.exists() && savedBitrate != bitrate) {
            await partial.delete();
          }
          if (await partialMetadata.exists() && savedBitrate != bitrate) {
            await partialMetadata.delete();
          }
          if (!await partial.exists()) {
            await partialMetadata.writeAsString(
              bitrate.toString(),
              flush: true,
            );
          }
          final existingBytes = await partial.exists()
              ? await partial.length()
              : 0;
          final http.BaseRequest request;
          if (cancellation == null) {
            request = http.Request('GET', uri);
          } else {
            request = http.AbortableRequest(
              'GET',
              uri,
              abortTrigger: cancellation.whenCancelled,
            );
          }
          request.headers['Accept'] = 'audio/mpeg';
          request.headers['User-Agent'] = 'Athaar/0.3 offline-recitation';
          if (existingBytes > 0) {
            request.headers['Range'] = 'bytes=$existingBytes-';
          }

          final response = await _client
              .send(request)
              .timeout(const Duration(seconds: 30));

          if (response.statusCode == 404) {
            await response.stream.drain<void>();
            if (await partial.exists()) await partial.delete();
            if (await partialMetadata.exists()) await partialMetadata.delete();
            break;
          }
          if (response.statusCode == 416 && existingBytes > 0) {
            await response.stream.drain<void>();
            if (await partial.exists()) await partial.delete();
            continue;
          }
          if (response.statusCode < 200 || response.statusCode >= 300) {
            await response.stream.drain<void>();
            throw HttpException(
              'Audio download failed with HTTP ${response.statusCode}.',
              uri: uri,
            );
          }

          _validateAudioContentType(response.headers);

          final isResumed = response.statusCode == 206;
          final contentLength = response.contentLength;
          int? expectedTotalBytes;
          if (isResumed) {
            if (existingBytes <= 0) {
              await response.stream.drain<void>();
              throw const FormatException(
                'Unexpected 206 Partial Content response without a partial file.',
              );
            }
            try {
              final rangeTotal = _validateContentRange(
                headers: response.headers,
                existingBytes: existingBytes,
                contentLength: contentLength,
              );
              expectedTotalBytes = rangeTotal;
            } catch (_) {
              await response.stream.drain<void>();
              rethrow;
            }
          } else {
            expectedTotalBytes = contentLength != null && contentLength > 0
                ? contentLength
                : null;
          }

          if (!isResumed && await partial.exists()) {
            await partial.delete();
          }

          var receivedBytes = isResumed ? existingBytes : 0;
          reportProgress(receivedBytes, expectedTotalBytes);
          final sink = partial.openWrite(
            mode: isResumed ? FileMode.append : FileMode.write,
          );
          try {
            await for (final chunk in response.stream.timeout(
              const Duration(seconds: 30),
            )) {
              sink.add(chunk);
              receivedBytes += chunk.length;
              reportProgress(receivedBytes, expectedTotalBytes);
            }
            await sink.flush();
          } catch (_) {
            await sink.close();
            rethrow;
          }
          await sink.close();

          cancellation?.throwIfCancelled();
          final totalLength = await partial.exists()
              ? await partial.length()
              : 0;
          if (totalLength == 0) {
            if (await partial.exists()) await partial.delete();
            throw const FormatException(
              'The audio provider returned an empty file.',
            );
          }
          if (expectedTotalBytes != null && totalLength != expectedTotalBytes) {
            if (await partial.exists()) await partial.delete();
            throw FormatException(
              'The audio download was incomplete ($totalLength of $expectedTotalBytes bytes).',
            );
          }

          if (await target.exists()) await target.delete();
          final saved = await partial.rename(target.path);
          if (await partialMetadata.exists()) await partialMetadata.delete();
          reportProgress(totalLength, expectedTotalBytes ?? totalLength);
          return saved.path;
        } catch (error) {
          if (cancellation?.isCancelled ?? false) {
            throw const OfflineRecitationDownloadCancelled();
          }
          lastError = error;
          if (error is FormatException ||
              error is FileSystemException ||
              error is HttpException) {
            if (await partial.exists()) await partial.delete();
            if (await partialMetadata.exists()) await partialMetadata.delete();
          }
          if (error is HttpException && error.message.contains('HTTP 404')) {
            break;
          }
          rethrow;
        }
      }
    }

    throw HttpException(
      'No supported audio bitrate was found for $safeEdition, surah $surah. '
      'Last error: ${lastError ?? 'not available'}.',
    );
  }

  /// Persists the publisher's reciter catalogue in app-private storage.
  /// The temporary file is atomically renamed only after all bytes are written.
  Future<void> saveEditionCatalogue(List<int> bytes) async {
    final base = await _supportDirectory();
    final root = Directory(
      '${base.path}${Platform.pathSeparator}athaar_recitations',
    );
    await root.create(recursive: true);
    final target = File(
      '${root.path}${Platform.pathSeparator}edition-catalogue.json',
    );
    final partial = File('${target.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    if (await target.exists()) await target.delete();
    await partial.rename(target.path);
  }

  /// Returns the last successfully saved catalogue, or null when absent.
  Future<List<int>?> readEditionCatalogue() async {
    final base = await _supportDirectory();
    final file = File(
      '${base.path}${Platform.pathSeparator}athaar_recitations'
      '${Platform.pathSeparator}edition-catalogue.json',
    );
    if (!await file.exists() || await file.length() == 0) return null;
    return file.readAsBytes();
  }

  Future<void> deleteSurah({
    required String edition,
    required int surah,
  }) async {
    final file = await _fileFor(edition, surah);
    if (await file.exists()) await file.delete();
    final partial = File('${file.path}.part');
    if (await partial.exists()) await partial.delete();
    final partialMetadata = File('${file.path}.part.meta');
    if (await partialMetadata.exists()) await partialMetadata.delete();
  }

  Future<void> deleteAllForEdition(String edition) async {
    final directory = await _editionDirectory(edition);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  void close() => _client.close();
}
