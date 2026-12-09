import 'dart:convert';
import 'dart:io';

import 'package:athaar/features/quran/data/quran_lexicon_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _word = 'كتاب';

String get _cacheKey => sha256.convert(utf8.encode(_word)).toString();

List<int> _payloadBytes() => utf8.encode(
  jsonEncode({
    'query': {
      'pages': [
        {
          'pageid': 123,
          'title': _word,
          'extract': 'كتاب: اسم، ما يُكتب فيه.',
          'revisions': [
            {'revid': 456, 'timestamp': '2026-12-01T12:00:00Z'},
          ],
        },
      ],
    },
  }),
);

Future<Directory> _createSupportDirectory() async {
  final directory = await Directory.systemTemp.createTemp(
    'athaar_lexicon_test_',
  );
  return directory;
}

Directory _lexiconDirectory(Directory support) => Directory(
  '${support.path}${Platform.pathSeparator}athaar_lexicon'
  '${Platform.pathSeparator}wiktionary_ar',
);

File _cacheFile(Directory support) => File(
  '${_lexiconDirectory(support).path}'
  '${Platform.pathSeparator}$_cacheKey.json',
);

Future<void> _expectNoTemporaryFiles(Directory support) async {
  final directory = _lexiconDirectory(support);
  if (!await directory.exists()) return;
  final files = await directory.list().toList();
  expect(
    files.where(
      (entity) =>
          entity.path.endsWith('.part') ||
          entity.path.contains('.part.') ||
          entity.path.endsWith('.backup') ||
          entity.path.contains('.backup.'),
    ),
    isEmpty,
  );
}

void main() {
  group('QuranLexiconStore', () {
    test('persists entries across store instances for offline reuse', () async {
      final support = await _createSupportDirectory();
      var requests = 0;
      final payload = _payloadBytes();
      final online = QuranLexiconStore(
        client: MockClient((request) async {
          requests++;
          expect(request.url.host, 'ar.wiktionary.org');
          expect(request.url.queryParameters['titles'], _word);
          expect(request.headers['User-Agent'], contains('Athaar/0.3'));
          return http.Response.bytes(
            payload,
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
        supportDirectory: () async => support,
      );

      try {
        final first = await online.lookup('كِتَابٌ');
        expect(first.term, _word);
        expect(first.text, contains('ما يُكتب فيه'));
        expect(first.revisionId, 456);
        online.close();

        final offline = QuranLexiconStore(
          client: MockClient((request) async {
            fail('A persisted dictionary entry must not trigger a request.');
          }),
          supportDirectory: () async => support,
        );
        try {
          final second = await offline.lookup(_word);
          expect(second.text, first.text);
          expect(second.sourceUrl, contains('ar.wiktionary.org/wiki'));
          expect(requests, 1);
        } finally {
          offline.close();
        }
      } finally {
        online.close();
        await support.delete(recursive: true);
      }
    });

    test(
      'deletes corrupt JSON and fetches a fresh dictionary response',
      () async {
        final support = await _createSupportDirectory();
        final file = _cacheFile(support);
        await file.parent.create(recursive: true);
        await file.writeAsString('{not valid json');
        var requests = 0;
        final payload = _payloadBytes();
        final store = QuranLexiconStore(
          client: MockClient((request) async {
            requests++;
            return http.Response.bytes(
              payload,
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }),
          supportDirectory: () async => support,
        );

        try {
          final entry = await store.lookup(_word);
          expect(entry.text, contains('ما يُكتب فيه'));
          expect(requests, 1);
          expect(await file.readAsBytes(), payload);
          await _expectNoTemporaryFiles(support);
        } finally {
          store.close();
          await support.delete(recursive: true);
        }
      },
    );

    test(
      'removes corrupt cache and preserves network error when offline',
      () async {
        final support = await _createSupportDirectory();
        final file = _cacheFile(support);
        await file.parent.create(recursive: true);
        await file.writeAsString('{broken cache');
        final store = QuranLexiconStore(
          client: MockClient((request) async {
            throw const SocketException('offline');
          }),
          supportDirectory: () async => support,
        );

        try {
          await expectLater(
            store.lookup(_word),
            throwsA(isA<SocketException>()),
          );
          expect(await file.exists(), isFalse);
        } finally {
          store.close();
          await support.delete(recursive: true);
        }
      },
    );

    test('leaves no part or backup files after a successful write', () async {
      final support = await _createSupportDirectory();
      final store = QuranLexiconStore(
        client: MockClient(
          (request) async => http.Response.bytes(
            _payloadBytes(),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
        supportDirectory: () async => support,
      );

      try {
        await store.lookup(_word);
        await _expectNoTemporaryFiles(support);
      } finally {
        store.close();
        await support.delete(recursive: true);
      }
    });

    test('does not cache empty or missing dictionary pages', () async {
      final support = await _createSupportDirectory();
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
        supportDirectory: () async => support,
      );

      try {
        await expectLater(store.lookup('غيرموجود'), throwsStateError);
        final directory = _lexiconDirectory(support);
        expect(
          await directory.exists()
              ? await directory.list().toList()
              : <FileSystemEntity>[],
          isEmpty,
        );
      } finally {
        store.close();
        await support.delete(recursive: true);
      }
    });
  });
}
