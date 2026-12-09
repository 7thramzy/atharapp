import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'quran_lexicon_entry.dart';

typedef QuranLexiconCacheRead = Future<List<int>?> Function(String key);
typedef QuranLexiconCacheWrite = Future<void> Function(
  String key,
  List<int> bytes,
);
typedef QuranLexiconCacheDelete = Future<void> Function(String key);

/// On-demand Arabic Wiktionary lookup cache.
///
/// The exact API response is saved unchanged in app-private storage. Each
/// looked-up word is downloaded once, then remains available offline.
class QuranLexiconStore {
  QuranLexiconStore({
    http.Client? client,
    this._readCache,
    this._writeCache,
    this._deleteCache,
    Future<Directory> Function()? supportDirectory,
    this.requestTimeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory;

  final http.Client _client;
  final QuranLexiconCacheRead? _readCache;
  final QuranLexiconCacheWrite? _writeCache;
  final QuranLexiconCacheDelete? _deleteCache;
  final Future<Directory> Function() _supportDirectory;
  final Duration requestTimeout;
  final Map<String, Future<QuranLexiconEntry>> _pending = {};
  static int _temporaryFileSequence = 0;
  bool _closed = false;

  bool get isSupported => true;

  void close() {
    _closed = true;
    _client.close();
  }

  String _normalizedTerm(String raw) {
    final term = raw
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
        .trim();
    if (term.isEmpty ||
        term.length > 100 ||
        term.contains(RegExp(r'[\\/\u0000-\u001F]'))) {
      throw ArgumentError.value(raw, 'word', 'Invalid Arabic dictionary term.');
    }
    return term;
  }

  String _cacheKey(String term) => sha256.convert(utf8.encode(term)).toString();

  Future<Directory> _cacheDirectory() async {
    final support = await _supportDirectory();
    return Directory(
      '${support.path}${Platform.pathSeparator}athaar_lexicon'
      '${Platform.pathSeparator}wiktionary_ar',
    );
  }

  File _cacheFile(Directory directory, String key) =>
      File('${directory.path}${Platform.pathSeparator}$key.json');

  Future<List<int>?> _read(String key) async {
    final injected = _readCache;
    if (injected != null) return injected(key);

    final directory = await _cacheDirectory();
    final file = _cacheFile(directory, key);
    if (!await file.exists() || await file.length() == 0) return null;
    return file.readAsBytes();
  }

  Future<void> _delete(String key) async {
    final injected = _deleteCache;
    if (injected != null) {
      await injected(key);
      return;
    }
    // Injected caches own their storage lifecycle. Without an explicit delete
    // callback there is no safe way for this store to mutate that cache.
    if (_readCache != null || _writeCache != null) return;

    final directory = await _cacheDirectory();
    final file = _cacheFile(directory, key);
    if (await file.exists()) await file.delete();
  }

  String _uniqueSibling(File target, String suffix) {
    final sequence = _temporaryFileSequence++;
    final unique = '${pid}.${DateTime.now().microsecondsSinceEpoch}.$sequence';
    return '${target.path}.$suffix.$unique';
  }

  Future<void> _replaceFile(File partial, File target) async {
    try {
      // On file systems that support replacement by rename, this is the
      // shortest and safest path: readers see either the old or new file.
      await partial.rename(target.path);
      return;
    } on FileSystemException {
      if (!await target.exists()) rethrow;
    }

    // Some platforms do not allow rename-over-existing. Keep a recoverable
    // backup until the new file has been promoted successfully.
    final backup = File(_uniqueSibling(target, 'backup'));
    var movedOldFile = false;
    try {
      await target.rename(backup.path);
      movedOldFile = true;
      await partial.rename(target.path);
      await backup.delete();
    } catch (error, stackTrace) {
      if (movedOldFile) {
        try {
          if (await target.exists()) await target.delete();
          await backup.rename(target.path);
        } catch (_) {
          // Preserve the replacement error; the backup remains recoverable
          // if the file system also prevents rollback.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> _write(String key, List<int> bytes) async {
    final injected = _writeCache;
    if (injected != null) {
      await injected(key, bytes);
      return;
    }

    final directory = await _cacheDirectory();
    await directory.create(recursive: true);
    final target = _cacheFile(directory, key);
    final partial = File(_uniqueSibling(target, 'part'));
    try {
      await partial.writeAsBytes(bytes, flush: true);
      await _replaceFile(partial, target);
    } finally {
      if (await partial.exists()) {
        try {
          await partial.delete();
        } on FileSystemException {
          // A failed cleanup must not hide the original cache-write result.
        }
      }
    }
  }

  Future<QuranLexiconEntry> lookup(String rawWord) async {
    if (_closed) throw StateError('Quran lexicon store is closed.');
    final term = _normalizedTerm(rawWord);
    final key = _cacheKey(term);
    final pending = _pending[key];
    if (pending != null) return pending;

    final task = _lookup(term, key);
    _pending[key] = task;
    try {
      return await task;
    } finally {
      if (identical(_pending[key], task)) unawaited(_pending.remove(key));
    }
  }

  Future<QuranLexiconEntry> _lookup(String term, String key) async {
    List<int>? cached;
    try {
      cached = await _read(key);
    } catch (_) {
      // Storage trouble must not prevent a live lookup.
    }
    if (cached != null) {
      try {
        return _decodeEntry(cached, term);
      } catch (_) {
        // A corrupt cache entry is disposable; try the live source instead.
        try {
          await _delete(key);
        } catch (_) {
          // Preserve lookup behaviour even if cleanup is unavailable.
        }
      }
    }

    try {
      final uri = Uri.https('ar.wiktionary.org', '/w/api.php', {
        'action': 'query',
        'prop': 'extracts|revisions',
        'explaintext': '1',
        'exsectionformat': 'plain',
        'rvprop': 'ids|timestamp',
        'rvlimit': '1',
        'titles': term,
        'redirects': '1',
        'format': 'json',
        'formatversion': '2',
      });
      final response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'Athaar/0.3 (offline Arabic lexicon; https://github.com/7thramzy/atharapp)',
            },
          )
          .timeout(requestTimeout);
      if (response.statusCode != 200) {
        throw HttpException(
          'تعذر جلب مدخل المعجم (HTTP ${response.statusCode}).',
          uri: uri,
        );
      }
      final entry = _decodeEntry(response.bodyBytes, term);
      try {
        await _write(key, response.bodyBytes);
      } catch (_) {
        // A cache write failure must not discard a valid live dictionary entry.
      }
      return entry;
    } catch (error, stackTrace) {
      List<int>? fallback;
      try {
        fallback = await _read(key);
        if (fallback != null) return _decodeEntry(fallback, term);
      } catch (_) {
        // Preserve the original request error if fallback cache is corrupt or
        // local storage is unavailable.
      }
      if (fallback != null) {
        try {
          await _delete(key);
        } catch (_) {
          // Preserve the original request error.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  QuranLexiconEntry _decodeEntry(List<int> bytes, String requestedTerm) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map || decoded['query'] is! Map) {
      throw const FormatException('Invalid Wiktionary response.');
    }
    final query = decoded['query'] as Map;
    final pages = query['pages'];
    if (pages is! List || pages.isEmpty || pages.first is! Map) {
      throw const FormatException('No Wiktionary page was returned.');
    }
    final page = pages.first as Map;
    final extract = page['extract'];
    if (page['missing'] == true ||
        extract is! String ||
        extract.trim().isEmpty) {
      throw StateError('لا يوجد مدخل معجمي متاح لهذه الكلمة.');
    }
    final revisions = page['revisions'];
    final revision =
        revisions is List && revisions.isNotEmpty && revisions.first is Map
        ? revisions.first as Map
        : const <String, Object?>{};
    final title = page['title'] is String
        ? page['title'] as String
        : requestedTerm;
    return QuranLexiconEntry(
      term: title,
      text: extract,
      sourceUrl: 'https://ar.wiktionary.org/wiki/${Uri.encodeComponent(title)}',
      revisionId: revision['revid'] is int ? revision['revid'] as int : null,
      revisionTimestamp: revision['timestamp'] is String
          ? revision['timestamp'] as String
          : null,
    );
  }
}
