import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// One immutable model asset pinned to a content digest.
class TasmiModelAsset {
  const TasmiModelAsset({required this.name, required this.sha256});

  final String name;
  final String sha256;
}

/// Downloads each pinned asset once and keeps the verified copy on-device.
///
/// A cached file is reused only when its SHA-256 matches the pinned digest.
/// Interrupted downloads are written to a temporary .part file and discarded.
class TasmiModelStore {
  TasmiModelStore({
    required this.directory,
    required this.baseUrl,
    required this.assets,
    required http.Client client,
  }) : _client = client;

  final Directory directory;
  final String baseUrl;
  final List<TasmiModelAsset> assets;
  final http.Client _client;

  Future<Map<String, File>> ensureAvailable({
    void Function(int received, int? total)? onProgress,
  }) async {
    await directory.create(recursive: true);
    final files = <String, File>{};
    for (final asset in assets) {
      files[asset.name] = await _ensureAsset(
        asset,
        onProgress: onProgress,
      );
    }
    return files;
  }

  Future<File> _ensureAsset(
    TasmiModelAsset asset, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final target = File('${directory.path}${Platform.pathSeparator}${asset.name}');
    if (await target.exists()) {
      final digest = await sha256.bind(target.openRead()).first;
      if (digest.toString() == asset.sha256) return target;
      await target.delete();
    }

    final partial = File('${target.path}.part');
    if (await partial.exists()) await partial.delete();
    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}/${asset.name}?download=true');
    final request = http.Request('GET', uri)
      ..headers['Accept'] = 'application/octet-stream';
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      await response.stream.drain<void>();
      throw HttpException(
        'تعذر تنزيل ملف محرك التسميع (HTTP ${response.statusCode}).',
        uri: uri,
      );
    }

    final sink = partial.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, response.contentLength);
      }
      await sink.flush();
      await sink.close();
    } catch (_) {
      await sink.close();
      if (await partial.exists()) await partial.delete();
      rethrow;
    }

    final digest = await sha256.bind(partial.openRead()).first;
    if (digest.toString() != asset.sha256) {
      await partial.delete();
      throw const FormatException(
        'فشل التحقق من سلامة ملف محرك التسميع؛ أُوقف التثبيت.',
      );
    }
    return partial.rename(target.path);
  }
}
