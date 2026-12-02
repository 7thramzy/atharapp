import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:athaar/features/tafsir/data/quranpedia_tafsir_pack_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('QuranpediaTafsirPackStore', () {
    late Directory sandbox;

    setUp(() async {
      sandbox = await Directory.systemTemp.createTemp('athaar-tafsir-test-');
    });

    tearDown(() async {
      if (await sandbox.exists()) {
        await sandbox.delete(recursive: true);
      }
    });

    List<int> compressedPayload({
      int bookId = 272,
      String dumpVersion = '2026-11-30',
    }) {
      final json = jsonEncode({
        'license': {'version': dumpVersion},
        'book': {'id': bookId, 'name': 'تفسير تجريبي'},
        'content': [
          {'text': 'نص تفسير تجريبي', 'part': 1, 'page': 1, 'ayahs': '1:1-1:7'},
        ],
      });
      return gzip.encode(utf8.encode(json));
    }

    TafsirPackDescriptor descriptor(
      List<int> bytes, {
      int bookId = 272,
      String dumpVersion = '2026-11-30',
      TafsirRightsApproval approval = TafsirRightsApproval.approved,
      Uri? uri,
      String? hash,
      int? compressedBytes,
    }) {
      return TafsirPackDescriptor(
        bookId: bookId,
        title: 'تفسير تجريبي',
        author: 'مؤلف تجريبي',
        edition: 'طبعة الاختبار',
        dumpVersion: dumpVersion,
        downloadUri:
            uri ??
            Uri.https(
              'api.quranpedia.net',
              '/dumps/tafsir-book-$bookId.json.gz',
            ),
        sha256: hash ?? sha256.convert(bytes).toString(),
        compressedBytes: compressedBytes ?? bytes.length,
        rightsApproval: approval,
        rightsReference: 'test-fixture:approved-edition',
      );
    }

    test(
      'installs a valid approved pack atomically and lists it offline',
      () async {
        final bytes = compressedPayload();
        var requests = 0;
        final store = QuranpediaTafsirPackStore(
          client: MockClient((request) async {
            requests++;
            expect(request.url.host, 'api.quranpedia.net');
            return http.Response.bytes(bytes, 200);
          }),
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        final installed = await store.downloadAndInstall(descriptor(bytes));

        expect(requests, 1);
        expect(await installed.file.exists(), isTrue);
        expect(await installed.file.readAsBytes(), bytes);
        expect(await store.listInstalled(), hasLength(1));
        expect(
          (await store.getInstalledPack(
            bookId: 272,
            dumpVersion: '2026-11-30',
          ))?.file.path,
          installed.file.path,
        );

        final reopened = QuranpediaTafsirPackStore(
          client: MockClient((request) async {
            fail('Installed pack lookup must not use the network.');
          }),
          supportDirectory: () async => sandbox,
        );
        addTearDown(reopened.close);
        expect(await reopened.listInstalled(), hasLength(1));

        await reopened.deletePack(bookId: 272, dumpVersion: '2026-11-30');
        expect(await reopened.listInstalled(), isEmpty);
      },
    );

    test(
      'refuses rights-uncleared and withdrawn books before networking',
      () async {
        final bytes = compressedPayload();
        var requests = 0;
        final store = QuranpediaTafsirPackStore(
          client: MockClient((request) async {
            requests++;
            return http.Response.bytes(bytes, 200);
          }),
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadAndInstall(
            descriptor(bytes, approval: TafsirRightsApproval.reviewRequired),
          ),
          throwsStateError,
        );
        await expectLater(
          store.downloadAndInstall(descriptor(bytes, bookId: 206)),
          throwsStateError,
        );
        expect(requests, 0);
      },
    );

    test(
      'rejects non-official hosts and invalid version/hash metadata',
      () async {
        final bytes = compressedPayload();
        final store = QuranpediaTafsirPackStore(
          client: MockClient(
            (request) async => http.Response.bytes(bytes, 200),
          ),
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadAndInstall(
            descriptor(bytes, uri: Uri.https('example.com', '/tafsir.json.gz')),
          ),
          throwsArgumentError,
        );
        await expectLater(
          store.downloadAndInstall(descriptor(bytes, dumpVersion: 'latest')),
          throwsArgumentError,
        );
        await expectLater(
          store.downloadAndInstall(descriptor(bytes, hash: 'not-a-sha256')),
          throwsArgumentError,
        );
        await expectLater(
          store.downloadAndInstall(
            TafsirPackDescriptor(
              bookId: 272,
              title: 'تفسير تجريبي',
              author: 'مؤلف تجريبي',
              edition: 'طبعة الاختبار',
              dumpVersion: '2026-11-30',
              downloadUri: Uri.https(
                'api.quranpedia.net',
                '/dumps/tafsir-book-272.json.gz',
              ),
              sha256: sha256.convert(bytes).toString(),
              compressedBytes: bytes.length,
              rightsApproval: TafsirRightsApproval.approved,
              rightsReference: '',
            ),
          ),
          throwsArgumentError,
        );
      },
    );

    test(
      'rejects byte count and SHA-256 mismatches without installation',
      () async {
        final bytes = compressedPayload();
        final store = QuranpediaTafsirPackStore(
          client: MockClient(
            (request) async => http.Response.bytes(bytes, 200),
          ),
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadAndInstall(
            descriptor(bytes, compressedBytes: bytes.length + 1),
          ),
          throwsFormatException,
        );
        await expectLater(
          store.downloadAndInstall(
            descriptor(bytes, hash: List<String>.filled(64, '0').join()),
          ),
          throwsFormatException,
        );
        expect(await store.listInstalled(), isEmpty);
      },
    );

    test(
      'rejects corrupt gzip, wrong book ID, wrong version, and empty text',
      () async {
        final valid = compressedPayload();
        final invalidCases = [
          <int>[1, 2, 3, 4],
          compressedPayload(bookId: 2012),
          compressedPayload(dumpVersion: '2026-11-29'),
          gzip.encode(
            utf8.encode(
              jsonEncode({
                'license': {'version': '2026-11-30'},
                'book': {'id': 272},
                'content': [
                  {'text': '  ', 'ayahs': '1:1'},
                ],
              }),
            ),
          ),
          gzip.encode(
            utf8.encode(
              jsonEncode({
                'license': {'version': '2026-11-30'},
                'book': {'id': 272},
                'content': [
                  {'text': 'نص تجريبي', 'ayahs': 'not-an-ayah-reference'},
                ],
              }),
            ),
          ),
        ];

        var requestIndex = 0;
        final store = QuranpediaTafsirPackStore(
          client: MockClient((request) async {
            final bytes = invalidCases[requestIndex++];
            return http.Response.bytes(bytes, 200);
          }),
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        for (final bytes in invalidCases) {
          final descriptorForCase = descriptor(
            valid,
            bookId: 272,
            hash: sha256.convert(bytes).toString(),
            compressedBytes: bytes.length,
          );
          await expectLater(
            store.downloadAndInstall(descriptorForCase),
            throwsFormatException,
          );
        }
        expect(await store.listInstalled(), isEmpty);
      },
    );

    test('cancels a partial download and resumes it with a validated Range response', () async {
      final bytes = compressedPayload();
      final split = bytes.length ~/ 2;
      final firstHalf = bytes.take(split).toList();
      final secondHalf = bytes.skip(split).toList();
      final cancellation = TafsirPackDownloadCancellation();
      final requestStarted = Completer<void>();
      final firstHalfWritten = Completer<void>();
      final streamController = StreamController<List<int>>();
      var requestCount = 0;

      cancellation.whenCancelled.then((_) async {
        if (!streamController.isClosed) await streamController.close();
      });

      final client = MockClient.streaming((request, bodyStream) async {
        requestCount++;
        if (requestCount == 1) {
          requestStarted.complete();
          return http.StreamedResponse(
            streamController.stream,
            200,
            contentLength: bytes.length,
            request: request,
          );
        }

        expect(request.headers['Range'], 'bytes=' + split.toString() + '-');
        return http.StreamedResponse(
          Stream<List<int>>.value(secondHalf),
          206,
          contentLength: secondHalf.length,
          headers: {
            'content-range':
                'bytes ' + split.toString() + '-' +
                (bytes.length - 1).toString() + '/' + bytes.length.toString(),
          },
          request: request,
        );
      });
      final store = QuranpediaTafsirPackStore(
        client: client,
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      final pending = store.downloadAndInstall(
        descriptor(bytes),
        cancellation: cancellation,
        onProgress: (received, total) {
          if (received >= split && !firstHalfWritten.isCompleted) {
            firstHalfWritten.complete();
          }
        },
      );
      await requestStarted.future;
      streamController.add(firstHalf);
      await firstHalfWritten.future;
      cancellation.cancel();

      await expectLater(
        pending,
        throwsA(isA<TafsirPackDownloadCancelled>()),
      );

      final versionDirectory = Directory(
        sandbox.path + Platform.pathSeparator + 'athaar_tafsir_packs' +
            Platform.pathSeparator + '272',
      );
      final partial = File(
        versionDirectory.path + Platform.pathSeparator + '2026_11_30.part',
      );
      final metadata = File(partial.path + '.meta');
      expect(await partial.exists(), isTrue);
      expect(await partial.length(), split);
      expect(await metadata.exists(), isTrue);
      expect(await store.listInstalled(), isEmpty);

      final installed = await store.downloadAndInstall(descriptor(bytes));
      expect(requestCount, 2);
      expect(await installed.file.readAsBytes(), bytes);
      expect(await store.listInstalled(), hasLength(1));
      expect(await partial.exists(), isFalse);
      expect(await metadata.exists(), isFalse);
    });

    test('deletes an incomplete partial pack and sidecar without networking', () async {
      final bookDirectory = Directory(
        sandbox.path + Platform.pathSeparator + 'athaar_tafsir_packs' +
            Platform.pathSeparator + '272',
      );
      await bookDirectory.create(recursive: true);
      final partial = File(
        bookDirectory.path + Platform.pathSeparator + '2026_11_30.part',
      );
      final metadata = File(partial.path + '.meta');
      await partial.writeAsBytes([1, 2, 3]);
      await metadata.writeAsString('{}');

      final store = QuranpediaTafsirPackStore(
        client: MockClient((request) async {
          fail('Deleting a local partial pack must not use the network.');
        }),
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      await store.deletePack(bookId: 272, dumpVersion: '2026-11-30');
      expect(await partial.exists(), isFalse);
      expect(await metadata.exists(), isFalse);
    });

    test('purges locally stored books withdrawn by Quranpedia', () async {
      final withdrawnDirectory = Directory(
        '${sandbox.path}${Platform.pathSeparator}athaar_tafsir_packs'
        '${Platform.pathSeparator}206${Platform.pathSeparator}2026_12_01',
      );
      await withdrawnDirectory.create(recursive: true);
      await File(
        '${withdrawnDirectory.path}${Platform.pathSeparator}tafsir.json.gz',
      ).writeAsBytes([1, 2, 3]);

      final store = QuranpediaTafsirPackStore(
        client: MockClient((request) async {
          fail('Purging withdrawn content must not use the network.');
        }),
        supportDirectory: () async => sandbox,
      );
      addTearDown(store.close);

      expect(await store.purgeWithdrawnBooks(), 1);
      expect(await withdrawnDirectory.exists(), isFalse);
      expect(await store.purgeWithdrawnBooks(), 0);
    });

    test(
      'rejects HTTP failures and leaves no installed partial pack',
      () async {
        final bytes = compressedPayload();
        final store = QuranpediaTafsirPackStore(
          client: MockClient(
            (request) async => http.Response('unavailable', 503),
          ),
          supportDirectory: () async => sandbox,
        );
        addTearDown(store.close);

        await expectLater(
          store.downloadAndInstall(descriptor(bytes)),
          throwsA(isA<HttpException>()),
        );
        expect(await store.listInstalled(), isEmpty);
      },
    );
  });
}
