import 'dart:convert';

import 'package:athaar/features/quran/data/quran_lexicon_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('QuranLexiconStore', () {
    test(
      'downloads a word once and reuses the original response offline',
      () async {
        final cache = <String, List<int>>{};
        var requests = 0;
        final payload = jsonEncode({
          'query': {
            'pages': [
              {
                'pageid': 123,
                'title': 'كتاب',
                'extract': 'كتاب: اسم، ما يُكتب فيه.',
                'revisions': [
                  {'revid': 456, 'timestamp': '2026-12-01T12:00:00Z'},
                ],
              },
            ],
          },
        });
        Future<List<int>?> readCache(String key) async => cache[key];
        Future<void> writeCache(String key, List<int> bytes) async {
          cache[key] = List<int>.from(bytes);
        }

        final online = QuranLexiconStore(
          client: MockClient((request) async {
            requests++;
            expect(request.url.host, 'ar.wiktionary.org');
            expect(request.url.queryParameters['titles'], 'كتاب');
            expect(request.headers['User-Agent'], contains('Athaar/0.3'));
            return http.Response.bytes(
              utf8.encode(payload),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }),
          readCache: readCache,
          writeCache: writeCache,
        );
        final first = await online.lookup('كِتَابٌ');
        expect(first.term, 'كتاب');
        expect(first.text, contains('ما يُكتب فيه'));
        expect(first.revisionId, 456);
        online.close();

        final offline = QuranLexiconStore(
          client: MockClient((request) async {
            fail('Cached dictionary entries must not make another request.');
          }),
          readCache: readCache,
          writeCache: writeCache,
        );
        final second = await offline.lookup('كتاب');
        expect(second.text, first.text);
        expect(requests, 1);
        expect(second.sourceUrl, contains('ar.wiktionary.org/wiki'));
        offline.close();
      },
    );

    test('does not cache empty or missing dictionary pages', () async {
      final cache = <String, List<int>>{};
      final store = QuranLexiconStore(
        client: MockClient(
          (request) async => http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'query': {
                  'pages': [
                    {'pageid': -1, 'title': 'غيرموجود', 'missing': true},
                  ],
                },
              }),
            ),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
        readCache: (key) async => cache[key],
        writeCache: (key, bytes) async {
          cache[key] = List<int>.from(bytes);
        },
      );
      await expectLater(store.lookup('غيرموجود'), throwsStateError);
      expect(cache, isEmpty);
      store.close();
    });
  });
}
