import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum TafsirRightsApproval { approved, reviewRequired, blocked }

/// Metadata for one exact Quranpedia edition approved for offline use.
///
/// [rightsReference] must point to the written permission or exact resource
/// licence review that authorizes this edition's intended offline use.
class TafsirPackDescriptor {
  const TafsirPackDescriptor({
    required this.bookId,
    required this.title,
    required this.author,
    required this.edition,
    required this.dumpVersion,
    required this.downloadUri,
    required this.sha256,
    required this.compressedBytes,
    required this.rightsApproval,
    required this.rightsReference,
  });

  final int bookId;
  final String title;
  final String author;
  final String edition;
  final String dumpVersion;
  final Uri downloadUri;
  final String sha256;
  final int compressedBytes;
  final TafsirRightsApproval rightsApproval;
  final String rightsReference;

  Map<String, Object?> toJson() => {
    'bookId': bookId,
    'title': title,
    'author': author,
    'edition': edition,
    'dumpVersion': dumpVersion,
    'downloadUri': downloadUri.toString(),
    'sha256': sha256.toLowerCase(),
    'compressedBytes': compressedBytes,
    'rightsApproval': rightsApproval.name,
    'rightsReference': rightsReference,
  };

  factory TafsirPackDescriptor.fromJson(Map<String, dynamic> json) {
    final approval = TafsirRightsApproval.values.firstWhere(
      (value) => value.name == json['rightsApproval'],
      orElse: () => TafsirRightsApproval.reviewRequired,
    );
    return TafsirPackDescriptor(
      bookId: _asInt(json['bookId']),
      title: _asString(json['title']),
      author: _asString(json['author']),
      edition: _asString(json['edition']),
      dumpVersion: _asString(json['dumpVersion']),
      downloadUri: Uri.parse(_asString(json['downloadUri'])),
      sha256: _asString(json['sha256']),
      compressedBytes: _asInt(json['compressedBytes']),
      rightsApproval: approval,
      rightsReference: _asString(json['rightsReference']),
    );
  }
}

class InstalledTafsirPack {
  const InstalledTafsirPack({required this.descriptor, required this.file});

  final TafsirPackDescriptor descriptor;
  final File file;
}

/// Private, checksum-verified storage for user-selected Quranpedia tafsir packs.
///
/// This stores source files in app-private support storage. It does not write
/// to Drift or alter Quran text, notes, bookmarks, or reading progress.
class QuranpediaTafsirPackStore {
  QuranpediaTafsirPackStore({
    http.Client? client,
    Future<Directory> Function()? supportDirectory,
    this.requestTimeout = const Duration(seconds: 45),
  }) : _client = client ?? http.Client(),
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory;

  final http.Client _client;
  final Future<Directory> Function() _supportDirectory;
  final Duration requestTimeout;

  static const String _rootName = 'athaar_tafsir_packs';

  /// Exact book IDs listed by Quranpedia as withdrawn on 2026-11-30.
  ///
  /// Refresh this list from the official /v1/changes feed whenever the pinned
  /// Quranpedia dump version changes. The official page currently lists
  /// 34 IDs, despite describing the event as 33 book removals.
  static const Set<int> withdrawnBookIds = {
    206,
    284,
    329,
    347,
    468,
    521,
    655,
    1554,
    1573,
    1574,
    2757,
    2758,
    14504,
    14598,
    14671,
    14724,
    14730,
    14753,
    14781,
    14793,
    15160,
    15173,
    15358,
    15371,
    15372,
    15504,
    15560,
    15712,
    16841,
    18952,
    27777,
    27788,
    27789,
    27807,
  };

  // Standard Hafs/Madinah ayah counts, indexed by surah number - 1.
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

  Future<Directory> _rootDirectory() async {
    final support = await _supportDirectory();
    final root = Directory(
      '${support.path}${Platform.pathSeparator}$_rootName',
    );
    await root.create(recursive: true);
    return root;
  }

  Future<Directory> _bookDirectory(int bookId) async {
    _validateBookId(bookId);
    final root = await _rootDirectory();
    final directory = Directory('${root.path}${Platform.pathSeparator}$bookId');
    await directory.create(recursive: true);
    return directory;
  }

  Future<Directory> _packDirectory(int bookId, String version) async {
    _validateVersion(version);
    final book = await _bookDirectory(bookId);
    return Directory(
      '${book.path}${Platform.pathSeparator}${version.replaceAll('-', '_')}',
    );
  }

  void _validateBookId(int bookId) {
    if (bookId < 1 || bookId > 1000000) {
      throw RangeError.range(bookId, 1, 1000000, 'bookId');
    }
  }

  void _validateVersion(String version) {
    final match = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$')
        .firstMatch(version);
    if (match == null) {
      throw ArgumentError.value(
        version,
        'dumpVersion',
        'Expected a pinned Quranpedia date version (YYYY-MM-DD).',
      );
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final parsed = DateTime.utc(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      throw ArgumentError.value(
        version,
        'dumpVersion',
        'Invalid calendar date.',
      );
    }
  }

  void _validateDescriptor(TafsirPackDescriptor descriptor) {
    _validateBookId(descriptor.bookId);
    _validateVersion(descriptor.dumpVersion);

    if (withdrawnBookIds.contains(descriptor.bookId)) {
      throw StateError(
        'Quranpedia book ${descriptor.bookId} was withdrawn and cannot be installed.',
      );
    }
    if (descriptor.rightsApproval != TafsirRightsApproval.approved) {
      throw StateError(
        'This tafsir edition has not been approved for offline distribution.',
      );
    }
    if (descriptor.title.trim().isEmpty ||
        descriptor.author.trim().isEmpty ||
        descriptor.edition.trim().isEmpty ||
        descriptor.rightsReference.trim().isEmpty) {
      throw ArgumentError(
        'Tafsir title, author, edition, and rights evidence reference are required.',
      );
    }
    if (descriptor.downloadUri.scheme != 'https' ||
        descriptor.downloadUri.host != 'api.quranpedia.net' ||
        descriptor.downloadUri.userInfo.isNotEmpty) {
      throw ArgumentError.value(
        descriptor.downloadUri,
        'downloadUri',
        'Tafsir packs must come from the official Quranpedia HTTPS host.',
      );
    }
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(descriptor.sha256)) {
      throw ArgumentError.value(descriptor.sha256, 'sha256');
    }
    if (descriptor.compressedBytes <= 0 ||
        descriptor.compressedBytes > 256 * 1024 * 1024) {
      throw RangeError.range(
        descriptor.compressedBytes,
        1,
        256 * 1024 * 1024,
        'compressedBytes',
      );
    }
  }

  /// Downloads, verifies and atomically installs one explicitly approved book.
  ///
  /// The exact byte count and SHA-256 must come from the official versioned
  /// Quranpedia manifest, not from a caller-supplied guess.
  Future<InstalledTafsirPack> downloadAndInstall(
    TafsirPackDescriptor descriptor,
  ) async {
    _validateDescriptor(descriptor);

    final finalDirectory = await _packDirectory(
      descriptor.bookId,
      descriptor.dumpVersion,
    );
    if (await finalDirectory.exists()) {
      final existing = await _readInstalledDirectory(finalDirectory);
      if (existing != null &&
          existing.descriptor.sha256.toLowerCase() ==
              descriptor.sha256.toLowerCase()) {
        return existing;
      }
      throw StateError(
        'A different or incomplete tafsir pack already exists for this book/version.',
      );
    }

    final response = await _client
        .get(
          descriptor.downloadUri,
          headers: const {
            'Accept': 'application/gzip, application/octet-stream',
            'User-Agent': 'Athaar/0.3 Quranpedia-tafsir-pack',
          },
        )
        .timeout(requestTimeout);

    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Quranpedia download failed with HTTP ${response.statusCode}.',
        uri: descriptor.downloadUri,
      );
    }
    final finalUri = response.request?.url;
    if (finalUri != null &&
        (finalUri.scheme != 'https' ||
            finalUri.host != 'api.quranpedia.net' ||
            finalUri.userInfo.isNotEmpty)) {
      throw const FormatException(
        'Quranpedia redirected the pack download to an untrusted host.',
      );
    }

    final bytes = response.bodyBytes;
    if (bytes.length != descriptor.compressedBytes) {
      throw FormatException(
        'Tafsir pack byte count mismatch: expected '
        '${descriptor.compressedBytes}, received ${bytes.length}.',
      );
    }

    final actualHash = sha256.convert(bytes).toString();
    if (actualHash.toLowerCase() != descriptor.sha256.toLowerCase()) {
      throw const FormatException('Tafsir pack SHA-256 mismatch.');
    }

    final payload = _decodeAndValidatePayload(
      bytes,
      expectedBookId: descriptor.bookId,
      expectedVersion: descriptor.dumpVersion,
    );

    final parent = await _bookDirectory(descriptor.bookId);
    final staging = await parent.createTemp('.installing-');
    try {
      final contentFile = File(
        '${staging.path}${Platform.pathSeparator}tafsir.json.gz',
      );
      await contentFile.writeAsBytes(bytes, flush: true);

      final manifestFile = File(
        '${staging.path}${Platform.pathSeparator}manifest.json',
      );
      await manifestFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          ...descriptor.toJson(),
          'installedAtUtc': DateTime.now().toUtc().toIso8601String(),
          'contentSegmentCount': payload.contentSegmentCount,
        }),
        flush: true,
      );

      final installedDirectory = await staging.rename(finalDirectory.path);
      return InstalledTafsirPack(
        descriptor: descriptor,
        file: File(
          '${installedDirectory.path}${Platform.pathSeparator}tafsir.json.gz',
        ),
      );
    } catch (_) {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
      rethrow;
    }
  }

  _ValidatedPayload _decodeAndValidatePayload(
    List<int> compressedBytes, {
    required int expectedBookId,
    required String expectedVersion,
  }) {
    final List<int> uncompressed;
    try {
      uncompressed = gzip.decode(compressedBytes);
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('Invalid gzip tafsir payload: $error');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(uncompressed));
    } catch (error) {
      throw FormatException('Invalid JSON tafsir payload: $error');
    }

    final versionRecords = decoded is List ? decoded : [decoded];
    for (final item in versionRecords) {
      final declaredVersion = _readDumpVersion(item);
      if (declaredVersion != expectedVersion) {
        throw FormatException(
          'Dump version mismatch: expected $expectedVersion, got $declaredVersion.',
        );
      }
    }

    var segmentCount = 0;
    if (decoded is Map<String, dynamic>) {
      segmentCount += _validateBookResponse(decoded, expectedBookId);
    } else if (decoded is List) {
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid tafsir record in dump list.');
        }
        segmentCount += _validateBookResponse(item, expectedBookId);
      }
    } else {
      throw const FormatException('Unsupported Quranpedia tafsir dump shape.');
    }

    if (segmentCount == 0) {
      throw const FormatException('Tafsir payload has no content segments.');
    }
    return _ValidatedPayload(contentSegmentCount: segmentCount);
  }

  String? _readDumpVersion(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final license = decoded['license'];
    if (license is Map) {
      final value = license['version'];
      return value is String ? value : null;
    }
    return null;
  }

  int _validateBookResponse(Map<String, dynamic> response, int expectedBookId) {
    final book = response['book'];
    final bookId = book is Map ? _asInt(book['id']) : null;
    if (bookId != expectedBookId) {
      throw FormatException(
        'Tafsir book ID mismatch: expected $expectedBookId, got $bookId.',
      );
    }

    final content = response['content'];
    if (content is! List || content.isEmpty) {
      throw const FormatException('Tafsir response has no content segments.');
    }

    for (final segment in content) {
      if (segment is! Map) {
        throw const FormatException('Invalid tafsir content segment.');
      }
      final text = segment['text'];
      final ayahs = segment['ayahs'];
      if (text is! String || text.trim().isEmpty) {
        throw const FormatException('Tafsir segment has empty text.');
      }
      if (ayahs is! String || !_hasValidAyahReferences(ayahs)) {
        throw const FormatException(
          'Tafsir segment has invalid ayah references.',
        );
      }
    }
    return content.length;
  }

  bool _hasValidAyahReferences(String value) {
    if (value.trim().isEmpty) return false;
    final references = value.split(',');
    if (references.isEmpty) return false;

    for (final rawReference in references) {
      final reference = rawReference.trim();
      if (reference.isEmpty) return false;
      final halves = reference.split('-');
      if (halves.length > 2) return false;
      final start = _parseAyahCoordinate(halves.first);
      if (start == null) return false;
      final end = halves.length == 1
          ? start
          : _parseAyahCoordinate(halves.last, defaultSurah: start.$1);
      if (end == null) return false;
      if (_globalAyahIndex(end.$1, end.$2) <
          _globalAyahIndex(start.$1, start.$2)) {
        return false;
      }
    }
    return true;
  }

  (int, int)? _parseAyahCoordinate(String value, {int? defaultSurah}) {
    final parts = value.split(':');
    late final int surah;
    late final int ayah;
    if (parts.length == 2) {
      surah = int.tryParse(parts[0]) ?? -1;
      ayah = int.tryParse(parts[1]) ?? -1;
    } else if (parts.length == 1 && defaultSurah != null) {
      surah = defaultSurah;
      ayah = int.tryParse(parts[0]) ?? -1;
    } else {
      return null;
    }

    if (surah < 1 ||
        surah > _ayahCounts.length ||
        ayah < 1 ||
        ayah > _ayahCounts[surah - 1]) {
      return null;
    }
    return (surah, ayah);
  }

  int _globalAyahIndex(int surah, int ayah) {
    var index = ayah - 1;
    for (var i = 0; i < surah - 1; i++) {
      index += _ayahCounts[i];
    }
    return index;
  }

  String _entityBaseName(FileSystemEntity entity) {
    final segments = entity.uri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    return segments.isEmpty ? '' : segments.last;
  }

  /// Deletes local copies of Quranpedia books withdrawn from distribution.
  ///
  /// This list must be refreshed when the pinned Quranpedia version changes.
  Future<int> purgeWithdrawnBooks() async {
    final root = await _rootDirectory();
    var removed = 0;
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final bookId = int.tryParse(_entityBaseName(entity));
      if (bookId == null || !withdrawnBookIds.contains(bookId)) continue;
      await entity.delete(recursive: true);
      removed++;
    }
    return removed;
  }

  Future<List<InstalledTafsirPack>> listInstalled() async {
    await purgeWithdrawnBooks();
    final root = await _rootDirectory();
    final result = <InstalledTafsirPack>[];
    await for (final bookEntity in root.list(followLinks: false)) {
      if (bookEntity is! Directory ||
          !RegExp(r'^[0-9]+$').hasMatch(_entityBaseName(bookEntity))) {
        continue;
      }
      await for (final versionEntity in bookEntity.list(followLinks: false)) {
        if (versionEntity is! Directory) continue;
        final pack = await _readInstalledDirectory(versionEntity);
        if (pack != null) result.add(pack);
      }
    }
    result.sort((a, b) {
      final byTitle = a.descriptor.title.compareTo(b.descriptor.title);
      if (byTitle != 0) return byTitle;
      return a.descriptor.dumpVersion.compareTo(b.descriptor.dumpVersion);
    });
    return result;
  }

  Future<InstalledTafsirPack?> getInstalledPack({
    required int bookId,
    required String dumpVersion,
  }) async {
    _validateBookId(bookId);
    _validateVersion(dumpVersion);
    if (withdrawnBookIds.contains(bookId)) return null;
    final directory = await _packDirectory(bookId, dumpVersion);
    return _readInstalledDirectory(directory);
  }

  Future<InstalledTafsirPack?> _readInstalledDirectory(
    Directory directory,
  ) async {
    final manifestFile = File(
      '${directory.path}${Platform.pathSeparator}manifest.json',
    );
    final contentFile = File(
      '${directory.path}${Platform.pathSeparator}tafsir.json.gz',
    );
    if (!await manifestFile.exists() || !await contentFile.exists()) {
      return null;
    }

    try {
      final data = jsonDecode(await manifestFile.readAsString());
      if (data is! Map<String, dynamic>) return null;
      final descriptor = TafsirPackDescriptor.fromJson(data);
      _validateDescriptor(descriptor);
      if (await contentFile.length() != descriptor.compressedBytes) {
        return null;
      }
      final bytes = await contentFile.readAsBytes();
      if (sha256.convert(bytes).toString() != descriptor.sha256.toLowerCase()) {
        return null;
      }
      // Recheck gzip and the manifest-bound book/version before exposing it.
      _decodeAndValidatePayload(
        bytes,
        expectedBookId: descriptor.bookId,
        expectedVersion: descriptor.dumpVersion,
      );
      return InstalledTafsirPack(descriptor: descriptor, file: contentFile);
    } catch (_) {
      return null;
    }
  }

  Future<void> deletePack({
    required int bookId,
    required String dumpVersion,
  }) async {
    _validateBookId(bookId);
    _validateVersion(dumpVersion);
    final directory = await _packDirectory(bookId, dumpVersion);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  void close() => _client.close();
}

class _ValidatedPayload {
  const _ValidatedPayload({required this.contentSegmentCount});

  final int contentSegmentCount;
}

int _asInt(Object? value) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? -1;
}

String _asString(Object? value) => value == null ? '' : value.toString();
