import 'dart:convert';
import 'dart:io';

import 'package:athaar/features/quran_study/data/tasmi_model_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _MemoryClient extends http.BaseClient {
  _MemoryClient(this.payload, {this.statusCode = 200});

  final List<int> payload;
  final int statusCode;
  int requests = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests++;
    return http.StreamedResponse(
      Stream<List<int>>.value(payload),
      statusCode,
      contentLength: payload.length,
      request: request,
    );
  }
}

void main() {
  late Directory root;
  final invalidDigest = List.filled(64, '0').join();

  setUp(() async {
    root = await Directory.systemTemp.createTemp('athaar-tasmi-model-test-');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('downloads once and reuses the verified offline copy', () async {
    final bytes = utf8.encode('pinned-model-weights');
    final client = _MemoryClient(bytes);
    final store = TasmiModelStore(
      directory: root,
      baseUrl: 'https://models.example.test/revision',
      client: client,
      assets: [
        TasmiModelAsset(
          name: 'model.int8.onnx',
          sha256: sha256.convert(bytes).toString(),
        ),
      ],
    );

    final first = await store.ensureAvailable();
    final secondClient = _MemoryClient(bytes);
    final secondStore = TasmiModelStore(
      directory: root,
      baseUrl: 'https://models.example.test/revision',
      client: secondClient,
      assets: [
        TasmiModelAsset(
          name: 'model.int8.onnx',
          sha256: sha256.convert(bytes).toString(),
        ),
      ],
    );
    final second = await secondStore.ensureAvailable();

    expect(client.requests, 1);
    expect(secondClient.requests, 0);
    expect(await first['model.int8.onnx']!.readAsBytes(), bytes);
    expect(second['model.int8.onnx']!.path, first['model.int8.onnx']!.path);
    expect(await File('${root.path}/model.int8.onnx.part').exists(), isFalse);
  });

  test('replaces a corrupted cached model before using it', () async {
    final bytes = utf8.encode('trusted-model');
    final client = _MemoryClient(bytes);
    final cached = File('${root.path}/model.int8.onnx');
    await cached.writeAsString('corrupted');
    final store = TasmiModelStore(
      directory: root,
      baseUrl: 'https://models.example.test/revision',
      client: client,
      assets: [
        TasmiModelAsset(
          name: 'model.int8.onnx',
          sha256: sha256.convert(bytes).toString(),
        ),
      ],
    );

    await store.ensureAvailable();

    expect(client.requests, 1);
    expect(await cached.readAsBytes(), bytes);
  });

  test('rejects a digest mismatch and removes the partial download', () async {
    final client = _MemoryClient(utf8.encode('untrusted'));
    final store = TasmiModelStore(
      directory: root,
      baseUrl: 'https://models.example.test/revision',
      client: client,
      assets: [
        TasmiModelAsset(name: 'model.int8.onnx', sha256: invalidDigest),
      ],
    );

    await expectLater(
      store.ensureAvailable(),
      throwsA(isA<FormatException>()),
    );

    expect(await File('${root.path}/model.int8.onnx').exists(), isFalse);
    expect(await File('${root.path}/model.int8.onnx.part').exists(), isFalse);
  });

  test('does not save a model when the server responds unsuccessfully', () async {
    final client = _MemoryClient(utf8.encode('not found'), statusCode: 404);
    final store = TasmiModelStore(
      directory: root,
      baseUrl: 'https://models.example.test/revision',
      client: client,
      assets: [
        TasmiModelAsset(name: 'tokens.txt', sha256: invalidDigest),
      ],
    );

    await expectLater(
      store.ensureAvailable(),
      throwsA(isA<HttpException>()),
    );

    expect(await File('${root.path}/tokens.txt').exists(), isFalse);
    expect(await File('${root.path}/tokens.txt.part').exists(), isFalse);
  });
}
