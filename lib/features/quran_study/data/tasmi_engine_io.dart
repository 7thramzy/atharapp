import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'tasmi_live_recognizer_io.dart';
import 'tasmi_model_store.dart';

typedef TasmiDownloadProgress = void Function(int received, int? total);

/// Offline Quran-recitation ASR.
///
/// The model and vocabulary are downloaded once, verified by SHA-256, and
/// retained in application-support storage. Recognition itself is local:
/// audio is never sent to a server.
class TasmiEngine {
  TasmiEngine({http.Client? client}) : _client = client ?? http.Client();

  static const modelRevision = '0c2744b9d70aaf45ba574c30c5d318c575258e66';
  static const _modelSha256 =
      '88f9df290d57b8890275d79187b77515aeeb12626a42bc76cbd0f8bfcaff00f0';
  static const _tokensSha256 =
      '75b53814499cee84a07c7b7a318524d30bcaf84273c0f8b28a04176023e8c74f';
  static const _baseUrl =
      'https://huggingface.co/Abdou/quran-asr-small/resolve/$modelRevision';

  final http.Client _client;
  TasmiLiveRecognizer? _liveRecognizer;
  Future<TasmiLiveRecognizer>? _liveTask;
  Future<void>? _modelTask;
  Future<void>? _initializeTask;
  Map<String, File>? _modelFiles;
  bool _closed = false;

  Future<TasmiModelStore> _createModelStore() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}athaar_tasmi'
      '${Platform.pathSeparator}$modelRevision',
    );
    return TasmiModelStore(
      directory: directory,
      baseUrl: _baseUrl,
      client: _client,
      assets: const [
        TasmiModelAsset(name: 'model.int8.onnx', sha256: _modelSha256),
        TasmiModelAsset(name: 'tokens.txt', sha256: _tokensSha256),
      ],
    );
  }

  Future<bool> isModelAvailable() async =>
      (await _createModelStore()).isAvailable();

  Future<void> deleteModel() async {
    if (_modelTask != null || _initializeTask != null) {
      throw StateError('ألغِ تجهيز المحرك قبل حذفه.');
    }
    await stopLiveRecognition();
    _modelFiles = null;
    await (await _createModelStore()).deleteAll();
  }

  Future<void> ensureModel({
    TasmiDownloadProgress? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (_closed) throw StateError('Tasmi engine is closed.');
    if (_modelFiles != null) return;
    final pending = _modelTask;
    if (pending != null) {
      await pending;
      return;
    }

    final task = _ensureModelFiles(onProgress, isCancelled);
    _modelTask = task;
    try {
      await task;
    } finally {
      if (identical(_modelTask, task)) _modelTask = null;
    }
  }

  Future<void> _ensureModelFiles(
    TasmiDownloadProgress? onProgress,
    bool Function()? isCancelled,
  ) async {
    final store = await _createModelStore();
    _modelFiles = await store.ensureAvailable(
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  Future<void> initialize({TasmiDownloadProgress? onProgress}) async {
    if (_closed) throw StateError('Tasmi engine is closed.');
    if (_liveRecognizer != null) return;
    final pending = _initializeTask;
    if (pending != null) {
      await pending;
      return;
    }

    final task = _initializeRecognizer(onProgress);
    _initializeTask = task;
    try {
      await task;
    } finally {
      if (identical(_initializeTask, task)) _initializeTask = null;
    }
  }

  Future<void> _initializeRecognizer(TasmiDownloadProgress? onProgress) async {
    await ensureModel(onProgress: onProgress);
    if (_closed) throw StateError('Tasmi engine is closed.');
    await startLiveRecognition();
  }

  Future<void> startLiveRecognition() async {
    if (_closed) throw StateError('Tasmi engine is closed.');
    await ensureModel();
    if (_liveRecognizer != null) return;
    final pending = _liveTask;
    if (pending != null) {
      _liveRecognizer = await pending;
      return;
    }
    final files = _modelFiles!;
    final task = TasmiLiveRecognizer.start(
      modelPath: files['model.int8.onnx']!.path,
      tokensPath: files['tokens.txt']!.path,
    );
    _liveTask = task;
    try {
      _liveRecognizer = await task;
    } finally {
      if (identical(_liveTask, task)) _liveTask = null;
    }
  }

  Future<String> transcribeLiveWindow(Float32List samples) async {
    await startLiveRecognition();
    return _liveRecognizer!.transcribe(samples);
  }

  Future<void> stopLiveRecognition() async {
    final pending = _liveTask;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    final worker = _liveRecognizer;
    _liveRecognizer = null;
    await worker?.close();
  }

  Future<String> transcribeWav(String wavPath) async {
    if (_closed) throw StateError('Tasmi engine is closed.');
    await startLiveRecognition();
    final transcript = await _liveRecognizer!.transcribeFile(wavPath);
    if (transcript.isEmpty) {
      throw const FormatException(
        'لم يتمكن المحرك من تمييز التلاوة بوضوح. حاول التسجيل مرة أخرى.',
      );
    }
    return transcript;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    unawaited(stopLiveRecognition());
    _client.close();
  }
}
