import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Sherpa's native recognizer is created, used, and freed in this isolate.
class TasmiLiveRecognizer {
  TasmiLiveRecognizer._(this._isolate, this._commands, this._responses);

  final Isolate _isolate;
  final SendPort _commands;
  final ReceivePort _responses;
  final Map<int, Completer<String>> _pending = {};
  int _nextId = 0;
  bool _closed = false;
  final Completer<void> _shutdown = Completer<void>();

  static Future<TasmiLiveRecognizer> start({
    required String modelPath,
    required String tokensPath,
  }) async {
    final responses = ReceivePort();
    final handshake = Completer<SendPort>();
    TasmiLiveRecognizer? recognizer;
    responses.listen((message) {
      if (message is SendPort) {
        if (!handshake.isCompleted) handshake.complete(message);
      } else if (message is String) {
        if (!handshake.isCompleted) {
          handshake.completeError(StateError(message));
        }
      } else if (handshake.isCompleted) {
        recognizer?._onResponse(message);
      }
    });

    final isolate = await Isolate.spawn<List<Object?>>(
      _recognizerWorker,
      [responses.sendPort, modelPath, tokensPath],
      debugName: 'athaar-sherpa-tasmi',
      errorsAreFatal: true,
    );
    try {
      final commands = await handshake.future.timeout(
        const Duration(seconds: 30),
      );
      final instance = TasmiLiveRecognizer._(isolate, commands, responses);
      recognizer = instance;
      return instance;
    } catch (_) {
      isolate.kill(priority: Isolate.immediate);
      responses.close();
      rethrow;
    }
  }

  void _onResponse(dynamic message) {
    if (message is List && message.isNotEmpty && message.first == 'closed') {
      if (!_shutdown.isCompleted) _shutdown.complete();
      return;
    }
    if (message is! List || message.length < 3) return;
    final id = message[0] as int;
    final completer = _pending.remove(id);
    if (completer == null || completer.isCompleted) return;
    final error = message[2] as String?;
    if (error != null) {
      completer.completeError(StateError(error));
    } else {
      completer.complete(message[1] as String);
    }
  }

  Future<String> transcribe(Float32List samples) {
    if (_closed) throw StateError('Live recognizer is closed.');
    if (samples.isEmpty) return Future.value('');
    final id = ++_nextId;
    final completer = Completer<String>();
    _pending[id] = completer;
    _commands.send([id, TransferableTypedData.fromList([samples])]);
    return completer.future;
  }

  Future<String> transcribeFile(String wavPath) {
    if (_closed) throw StateError('Live recognizer is closed.');
    final id = ++_nextId;
    final completer = Completer<String>();
    _pending[id] = completer;
    _commands.send(['wav', id, wavPath]);
    return completer.future;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _commands.send(const ['close']);
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Live recognition stopped.'));
      }
    }
    _pending.clear();
    try {
      await _shutdown.future.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      _isolate.kill(priority: Isolate.immediate);
    }
    _responses.close();
  }
}

@pragma('vm:entry-point')
Future<void> _recognizerWorker(List<Object?> args) async {
  final parent = args[0] as SendPort;
  final modelPath = args[1] as String;
  final tokensPath = args[2] as String;
  sherpa.OfflineRecognizer? recognizer;
  try {
    await sherpa.initBindingsAsync();
    recognizer = await sherpa.OfflineRecognizer.createAsync(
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
    final commands = ReceivePort();
    parent.send(commands.sendPort);
    await for (final message in commands) {
      if (message is List && message.isNotEmpty && message.first == 'close') {
        break;
      }
      if (message is! List || message.isEmpty) continue;
      final isFile = message.first == 'wav' && message.length == 3;
      final isSamples =
          message.length == 2 && message[1] is TransferableTypedData;
      if (!isFile && !isSamples) continue;
      final id = (isFile ? message[1] : message[0]) as int;
      try {
        late Float32List samples;
        late int sampleRate;
        if (isFile) {
          final wave = sherpa.readWave(message[2] as String);
          samples = wave.samples;
          sampleRate = wave.sampleRate;
        } else {
          samples = (message[1] as TransferableTypedData)
              .materialize()
              .asFloat32List();
          sampleRate = 16000;
        }
        if (samples.isEmpty || sampleRate != 16000) {
          throw FormatException('Invalid audio window: ${sampleRate}Hz.');
        }
        final stream = recognizer.createStream();
        try {
          stream.acceptWaveform(samples: samples, sampleRate: sampleRate);
          recognizer.decode(stream);
          final text = recognizer.getResult(stream).text.trim();
          parent.send([id, text, null]);
        } finally {
          stream.free();
        }
      } catch (error) {
        parent.send([id, '', error.toString()]);
      }
    }
    commands.close();
  } catch (error) {
    parent.send(error.toString());
  } finally {
    recognizer?.free();
    parent.send(const ['closed']);
  }
}
