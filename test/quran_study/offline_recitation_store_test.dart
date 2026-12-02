import 'dart:async';
import 'dart:io';

import 'package:athaar/features/quran_study/data/offline_recitation_store_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('OfflineRecitationStore', () {
    late Directory sandbox;

    setUp(() async {
      sandbox = await Directory.systemTemp.createTemp('athaar-audio-test-');
    });

    tearDown(() async {
      if (await sandbox.exists()) {
        await sandbox.delete(recursive: true);
      }
    });

    test(
      'downloads one surah privately and falls back to an available bitrate',
      () async {
        final requested = <Uri>[];
        final client = MockClient((request) async {
          requested.add(request.url);
          if (request.url.path.contains('/128/')) {
            return http.Response('not found', 404);
          }
          return http.Response.bytes(
            <int>[0x49, 0x44, 0x33, 0x04, 0x05],
            200,
            headers: const {'content-type': 'audio/mpeg'},
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        final progress = <(int, int?)>[];
        final path = await store.downloadSurah(
          edition: 'ar.husary',
          surah: 1,
          onProgress: (received, total) => progress.add((received, total)),
        );
        final file = File(path);

        expect(await file.exists(), isTrue);
        expect(await file.length(), 5);
        expect(requested.map((uri) => uri.path), [
          '/quran/audio-surah/128/ar.husary/1.mp3',
          '/quran/audio-surah/64/ar.husary/1.mp3',
        ]);
        expect(
          await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
          isTrue,
        );
        expect(await store.downloadedSurahs('ar.husary'), {1});
        expect(await store.downloadedBytes('ar.husary'), 5);
        expect(progress.last.$1, 5);
        expect(progress.last.$2, 5);
      },
    );

    test('does not replace a downloaded file with an empty response', () async {
      final client = MockClient((request) async {
        return http.Response.bytes(const <int>[], 200);
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await expectLater(
        store.downloadSurah(edition: 'ar.husary', surah: 1),
        throwsFormatException,
      );
      expect(
        await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
        isFalse,
      );
    });

    test('validates edition identifiers and surah numbers', () async {
      final store = OfflineRecitationStore(
        client: MockClient((request) async => http.Response('unused', 200)),
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await expectLater(
        store.downloadSurah(edition: '../outside', surah: 1),
        throwsArgumentError,
      );
      await expectLater(
        store.downloadSurah(edition: '.', surah: 1),
        throwsArgumentError,
      );
      await expectLater(
        store.downloadSurah(edition: '..', surah: 1),
        throwsArgumentError,
      );
      await expectLater(
        store.downloadSurah(edition: 'ar.husary', surah: 115),
        throwsRangeError,
      );
    });

    test('keeps downloaded surahs isolated per reciter and across app-store reopen', () async {
      final client = MockClient(
        (request) async => http.Response.bytes([1, 2, 3, 4], 200),
      );
      final firstStore = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );

      for (final edition in ['ar.husary', 'ar.alafasy', 'ar.minshawi']) {
        await firstStore.downloadSurah(edition: edition, surah: 1);
      }
      expect(await firstStore.downloadedSurahs('ar.husary'), {1});
      expect(await firstStore.downloadedSurahs('ar.alafasy'), {1});
      expect(await firstStore.downloadedSurahs('ar.minshawi'), {1});
      firstStore.close();

      final reopenedStore = OfflineRecitationStore(
        client: MockClient((request) async {
          fail('Offline lookup must not make a network request.');
        }),
        supportDirectory: () async => sandbox,
      );
      addTearDown(reopenedStore.close);

      for (final edition in ['ar.husary', 'ar.alafasy', 'ar.minshawi']) {
        final path = await reopenedStore.localSurahPath(
          edition: edition,
          surah: 1,
        );
        expect(path, isNotNull);
        expect(await File(path!).exists(), isTrue);
        expect(await reopenedStore.downloadedSurahs(edition), {1});
      }
    });

    test('deletes one surah and all files for an edition', () async {
      final client = MockClient(
        (request) async => http.Response.bytes([1, 2, 3], 200),
      );
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await store.downloadSurah(edition: 'ar.husary', surah: 1);
      await store.downloadSurah(edition: 'ar.husary', surah: 2);
      await store.deleteSurah(edition: 'ar.husary', surah: 1);
      expect(await store.downloadedSurahs('ar.husary'), {2});

      await store.deleteAllForEdition('ar.husary');
      expect(await store.downloadedSurahs('ar.husary'), isEmpty);
    });

    test('rejects non-audio content types such as HTML error pages', () async {
      final client = MockClient((request) async {
        return http.Response(
          '<html><body>Error</body></html>',
          200,
          headers: const {'content-type': 'text/html; charset=utf-8'},
        );
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await expectLater(
        store.downloadSurah(edition: 'ar.husary', surah: 1),
        throwsFormatException,
      );
      expect(
        await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
        isFalse,
      );
      expect(
        await store.hasPartialSurah(edition: 'ar.husary', surah: 1),
        isFalse,
      );
    });

    test(
      'rejects truncated downloads when content-length does not match',
      () async {
        final client = MockClient.streaming((request, bodyStream) async {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable([
              [1, 2, 3],
            ]),
            200,
            contentLength: 10,
            headers: const {'content-type': 'audio/mpeg'},
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadSurah(edition: 'ar.husary', surah: 1),
          throwsFormatException,
        );
        expect(
          await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
          isFalse,
        );
      },
    );

    test('resumes partial download via HTTP Range 206 and cleans partial on completion', () async {
      final editionDir = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
        '${Platform.pathSeparator}ar.husary',
      );
      await editionDir.create(recursive: true);
      final partial = File(
        '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
      );
      await partial.writeAsBytes([1, 2, 3]);

      await File('${partial.path}.meta').writeAsString('128');

      String? sentRange;
      final client = MockClient.streaming((request, bodyStream) async {
        sentRange = request.headers['Range'];
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            [4, 5],
          ]),
          206,
          contentLength: 2,
          headers: const {
            'content-type': 'audio/mpeg',
            'content-range': 'bytes 3-4/5',
          },
        );
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      expect(
        await store.hasPartialSurah(edition: 'ar.husary', surah: 1),
        isTrue,
      );
      final path = await store.downloadSurah(edition: 'ar.husary', surah: 1);
      expect(sentRange, 'bytes=3-');
      expect(await File(path).readAsBytes(), [1, 2, 3, 4, 5]);
      expect(
        await store.hasPartialSurah(edition: 'ar.husary', surah: 1),
        isFalse,
      );
    });

    test('rejects 206 response with missing Content-Range header', () async {
      final editionDir = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
        '${Platform.pathSeparator}ar.husary',
      );
      await editionDir.create(recursive: true);
      final partial = File(
        '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
      );
      await partial.writeAsBytes([1, 2, 3]);

      await File('${partial.path}.meta').writeAsString('128');

      final client = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            [4, 5],
          ]),
          206,
          contentLength: 2,
          headers: const {'content-type': 'audio/mpeg'},
        );
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await expectLater(
        store.downloadSurah(edition: 'ar.husary', surah: 1),
        throwsFormatException,
      );
      expect(await partial.exists(), isFalse);
      expect(
        await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
        isFalse,
      );
    });

    test('rejects 206 response with mismatched Content-Range offset', () async {
      final editionDir = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
        '${Platform.pathSeparator}ar.husary',
      );
      await editionDir.create(recursive: true);
      final partial = File(
        '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
      );
      await partial.writeAsBytes([1, 2, 3]);

      await File('${partial.path}.meta').writeAsString('128');

      final client = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            [4, 5],
          ]),
          206,
          contentLength: 2,
          headers: const {
            'content-type': 'audio/mpeg',
            'content-range': 'bytes 0-1/5',
          },
        );
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await expectLater(
        store.downloadSurah(edition: 'ar.husary', surah: 1),
        throwsFormatException,
      );
      expect(await partial.exists(), isFalse);
      expect(
        await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
        isFalse,
      );
    });

    test('rejects 206 response with invalid Content-Range total', () async {
      final editionDir = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
        '${Platform.pathSeparator}ar.husary',
      );
      await editionDir.create(recursive: true);
      final partial = File(
        '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
      );
      await partial.writeAsBytes([1, 2, 3]);

      await File('${partial.path}.meta').writeAsString('128');

      final client = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            [4, 5],
          ]),
          206,
          contentLength: 2,
          headers: const {
            'content-type': 'audio/mpeg',
            'content-range': 'bytes 3-4/4',
          },
        );
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await expectLater(
        store.downloadSurah(edition: 'ar.husary', surah: 1),
        throwsFormatException,
      );
      expect(await partial.exists(), isFalse);
      expect(
        await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
        isFalse,
      );
    });

    test(
      'overwrites partial file when server responds with 200 OK instead of 206',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        await partial.writeAsBytes([9, 9, 9]);

        await File('${partial.path}.meta').writeAsString('128');

        final client = MockClient((request) async {
          expect(request.headers['Range'], 'bytes=3-');
          return http.Response.bytes(
            [1, 2, 3, 4],
            200,
            headers: const {'content-type': 'audio/mpeg'},
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        final path = await store.downloadSurah(edition: 'ar.husary', surah: 1);
        expect(await File(path).readAsBytes(), [1, 2, 3, 4]);
        expect(await partial.exists(), isFalse);
      },
    );

    test(
      'resets partial download when server returns 416 Range Not Satisfiable',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        await partial.writeAsBytes([9, 9, 9, 9]);

        await File('${partial.path}.meta').writeAsString('128');

        var calls = 0;
        final client = MockClient((request) async {
          calls++;
          if (calls == 1) {
            expect(request.headers['Range'], 'bytes=4-');
            return http.Response('range not satisfiable', 416);
          }
          expect(request.headers.containsKey('Range'), isFalse);
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: const {'content-type': 'audio/mpeg'},
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        final path = await store.downloadSurah(edition: 'ar.husary', surah: 1);
        expect(calls, 2);
        expect(await File(path).readAsBytes(), [1, 2, 3]);
      },
    );

    test('discovers downloaded editions offline and ignores empty or partial-only dirs', () async {
      final client = MockClient(
        (request) async => http.Response.bytes([1, 2, 3], 200),
      );
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await store.downloadSurah(edition: 'ar.minshawi', surah: 2);
      await store.downloadSurah(edition: 'ar.alafasy', surah: 1);

      final partialOnlyDir = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
        '${Platform.pathSeparator}ar.husary',
      );
      await partialOnlyDir.create(recursive: true);
      await File(
        '${partialOnlyDir.path}${Platform.pathSeparator}surah-001.mp3.part',
      ).writeAsBytes([1, 2]);

      expect(await store.downloadedEditions(), ['ar.alafasy', 'ar.minshawi']);
      expect(await store.downloadedBytes('ar.minshawi'), 3);
      expect(await store.downloadedBytes('ar.husary'), 0);
    });

    test(
      'discards a legacy partial file that has no bitrate metadata',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        await partial.writeAsBytes([9, 9, 9]);

        String? rangeHeader;
        final client = MockClient((request) async {
          expect(request.url.path, contains('/128/ar.husary/1.mp3'));
          rangeHeader = request.headers['Range'];
          return http.Response.bytes(
            [1, 2, 3, 4],
            200,
            headers: const {'content-type': 'audio/mpeg'},
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        final path = await store.downloadSurah(edition: 'ar.husary', surah: 1);

        expect(rangeHeader, isNull);
        expect(await File(path).readAsBytes(), [1, 2, 3, 4]);
        expect(await partial.exists(), isFalse);
      },
    );

    test(
      'rejects resumed 206 responses when Content-Range total is unknown',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        await partial.writeAsBytes([1, 2, 3]);
        await File('${partial.path}.meta').writeAsString('128');

        final client = MockClient.streaming((request, bodyStream) async {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable([
              [4, 5],
            ]),
            206,
            contentLength: 2,
            headers: const {
              'content-type': 'audio/mpeg',
              'content-range': 'bytes 3-4/*',
            },
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadSurah(edition: 'ar.husary', surah: 1),
          throwsFormatException,
        );

        expect(await partial.exists(), isFalse);
        expect(
          await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
          isFalse,
        );
      },
    );

    test(
      'rejects resumed ranges that stop before the representation end',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        await partial.writeAsBytes([1, 2, 3]);
        await File('${partial.path}.meta').writeAsString('128');

        final client = MockClient.streaming((request, bodyStream) async {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable([
              [4],
            ]),
            206,
            contentLength: 1,
            headers: const {
              'content-type': 'audio/mpeg',
              'content-range': 'bytes 3-3/5',
            },
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadSurah(edition: 'ar.husary', surah: 1),
          throwsFormatException,
        );
        expect(await partial.exists(), isFalse);
        expect(
          await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
          isFalse,
        );
      },
    );

    test(
      'cancelled before starting sends no request and preserves resumable data',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        await partial.writeAsBytes([1, 2, 3]);
        final metadata = File('${partial.path}.meta');
        await metadata.writeAsString('64');

        var requests = 0;
        final client = MockClient((request) async {
          requests++;
          return http.Response.bytes([4, 5], 200);
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);
        final cancellation = OfflineRecitationDownloadCancellation()..cancel();

        await expectLater(
          store.downloadSurah(
            edition: 'ar.husary',
            surah: 1,
            cancellation: cancellation,
          ),
          throwsA(isA<OfflineRecitationDownloadCancelled>()),
        );

        expect(requests, 0);
        expect(await partial.readAsBytes(), [1, 2, 3]);
        expect(await metadata.readAsString(), '64');
        expect(
          await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
          isFalse,
        );
      },
    );

    test(
      'cancelling an active request preserves the streamed partial for resume',
      () async {
        final editionDir = Directory(
          '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
          '${Platform.pathSeparator}ar.husary',
        );
        await editionDir.create(recursive: true);
        final partial = File(
          '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
        );
        final metadata = File('${partial.path}.meta');
        final streamController = StreamController<List<int>>();
        final cancellation = OfflineRecitationDownloadCancellation();
        final firstChunkReceived = Completer<void>();
        var abortObserved = false;

        final client = MockClient.streaming((request, _) async {
          expect(request, isA<http.AbortableRequest>());
          final abortTrigger =
              (request as http.AbortableRequest).abortTrigger!;
          unawaited(
            abortTrigger.then((_) {
              abortObserved = true;
              if (!streamController.isClosed) {
                streamController.addError(
                  http.RequestAbortedException(request.url),
                );
                unawaited(streamController.close());
              }
            }),
          );
          return http.StreamedResponse(
            streamController.stream,
            200,
            headers: const {'content-type': 'audio/mpeg'},
          );
        });
        final store = OfflineRecitationStore(
          client: client,
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);
        addTearDown(streamController.close);

        final download = store.downloadSurah(
          edition: 'ar.husary',
          surah: 1,
          cancellation: cancellation,
          onProgress: (received, _) {
            if (received >= 3 && !firstChunkReceived.isCompleted) {
              firstChunkReceived.complete();
            }
          },
        );

        await Future<void>.delayed(Duration.zero);
        streamController.add([1, 2, 3]);
        await firstChunkReceived.future.timeout(const Duration(seconds: 3));
        cancellation.cancel();

        await expectLater(
          download,
          throwsA(isA<OfflineRecitationDownloadCancelled>()),
        );

        expect(abortObserved, isTrue);
        expect(await partial.readAsBytes(), [1, 2, 3]);
        expect(await metadata.readAsString(), '128');
        expect(
          await store.isSurahDownloaded(edition: 'ar.husary', surah: 1),
          isFalse,
        );
      },
    );

    test('resumes the bitrate recorded with an interrupted partial', () async {
      final editionDir = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_recitations'
        '${Platform.pathSeparator}ar.husary',
      );
      await editionDir.create(recursive: true);
      final partial = File(
        '${editionDir.path}${Platform.pathSeparator}surah-001.mp3.part',
      );
      await partial.writeAsBytes([1, 2, 3]);
      await File('${partial.path}.meta').writeAsString('64');

      String? requestedPath;
      String? rangeHeader;
      final client = MockClient.streaming((request, bodyStream) async {
        requestedPath = request.url.path;
        rangeHeader = request.headers['Range'];
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            [4, 5],
          ]),
          206,
          contentLength: 2,
          headers: const {
            'content-type': 'audio/mpeg',
            'content-range': 'bytes 3-4/5',
          },
        );
      });
      final store = OfflineRecitationStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      final path = await store.downloadSurah(edition: 'ar.husary', surah: 1);

      expect(requestedPath, contains('/64/ar.husary/1.mp3'));
      expect(rangeHeader, 'bytes=3-');
      expect(await File(path).readAsBytes(), [1, 2, 3, 4, 5]);
      expect(await File('${partial.path}.meta').exists(), isFalse);
    });
  });
}
