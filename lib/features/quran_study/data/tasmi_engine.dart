import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

typedef TasmiDownloadProgress = void Function(int received, int? total);

/// Fully on-device Quran-recitation transcription.
/// Recordings are never uploaded; only pinned public model files are downloaded.
class TasmiEngine {
  TasmiEngine({http.Client? client}) : _client = client ?? http.Client();

  static const modelRevision =
      '0c2744b9d70aaf45ba574c30c5d318c575258e66';
  static const _modelSha256 =
      '88f9df290d57b8890275d79187b77515aeeb12626a42bc76cbd0f8bfcaff00f0';
  static const _tokensSha256 =
      '75b53814499cee84a07c7b7a318524d30bcaf84273c0f8b28a04176023e8c74f';
  static const _baseUrl =
      'https://huggingface.co/Abdou/quran-asr-small/resolve/$modelRevision';

  final http.Client _client;
  sherpa.OfflineRecognizer? _recognizer;
  bool _closed = false;

  Future<Directory> _modelDirectory() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      '\${root.path}\${Platform.pathSeparator}athaar_tasmi'
      '\${Platform.pathSeparator}$modelRevision',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<void> ensureModel({TasmiDownloadProgress? onProgress}) async {
    if (_closed) throw StateError('Tasmi engine is closed.');
    final directory = await _modelDirectory();
    await _ensureFile(
      directory: directory,
      name: 'model.int8.onnx',
      sha256Hex: _modelSha256,
      onProgress: onProgress,
    );
    await _ensureFile(
      directory: directory,
      name: 'tokens.txt',
      sha256Hex: _tokensSha256,
    );
  }

  Future<File> _ensureFile({
    required Directory directory,
    required String name,
    required String sha256Hex,
    TasmiDownloadProgress? onProgress,
  }) async {
    final target = File(
      '\${directory.path}\${Platform.pathSeparator}$name',
    );
    if (await target.exists()) {
      final digest = await sha256.bind(target.openRead()).first;
      if (digest.toString() == sha256Hex) return target;
      await target.delete();
    }

    final partial = File('\${target.path}.part');
    if (await partial.exists()) await partial.delete();
    final uri = Uri.parse('$_baseUrl/$name?download=true');
    final request = http.Request('GET', uri)
      ..headers['Accept'] = 'application/octet-stream';
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      await response.stream.drain<void>();
      throw HttpException(
        'تعذر تنزيل ملف محرك التسميع (HTTP \${response.statusCode}).',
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
    if (digest.toString() != sha256Hex) {
      await partial.delete();
      throw const FormatException(
        'فشل التحقق من سلامة ملف محرك التسميع؛ أُوقف التثبيت.',
      );
    }
    return partial.rename(target.path);
  }

  Future<void> initialize({TasmiDownloadProgress? onProgress}) async {
    if (_recognizer != null) return;
    await ensureModel(onProgress: onProgress);
    await sherpa.initBindingsAsync();
    final directory = await _modelDirectory();
    final modelPath =
        '\${directory.path}\${Platform.pathSeparator}model.int8.onnx';
    final tokensPath =
        '\${directory.path}\${Platform.pathSeparator}tokens.txt';

    _recognizer = await sherpa.OfflineRecognizer.createAsync(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          zipformerCtc: sherpa.OfflineZipformerCtcModelConfig(
            model: modelPath,
          ),
          tokens: tokensPath,
          numThreads: 2,
          debug: false,
          provider: 'cpu',
        ),
      ),
    );
  }

  Future<String> transcribeWav(String wavPath) async {
    if (_closed) throw StateError('Tasmi engine is closed.');
    await initialize();
    final wave = sherpa.readWave(wavPath);
    if (wave.samples.isEmpty) {
      throw const FormatException('التسجيل فارغ أو بصيغة صوت غير مدعومة.');
    }
    if (wave.sampleRate != 16000) {
      throw FormatException(
        'معدل تسجيل الصوت غير مدعوم: \${wave.sampleRate}Hz؛ المطلوب 16000Hz.',
      );
    }
    final recognizer = _recognizer!;
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(samples: wave.samples, sampleRate: wave.sampleRate);
      recognizer.decode(stream);
      final transcript = recognizer.getResult(stream).text.trim();
      if (transcript.isEmpty) {
        throw const FormatException(
          'لم يتمكن المحرك من تمييز التلاوة بوضوح. حاول التسجيل مرة أخرى.',
        );
      }
      return transcript;
    } finally {
      stream.free();
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _recognizer?.free();
    _recognizer = null;
    _client.close();
  }
}
