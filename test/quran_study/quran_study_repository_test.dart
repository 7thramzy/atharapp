import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:athaar/features/quran_study/data/quran_study_repository.dart';
import 'package:athaar/features/quran_study/data/quranenc_translation_pack_store.dart';
import 'package:athaar/features/tafsir/data/wajiz_tafsir_pack_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('QuranStudyRepository', () {
    test(
      'parses the publisher translation catalogue and version metadata',
      () async {
        final repository = QuranStudyRepository(
          client: MockClient((request) async {
            expect(request.url.host, 'quranenc.com');
            expect(request.url.path, '/api/v1/translations/list/');
            expect(request.url.queryParameters['localization'], 'ar');
            return http.Response(
              jsonEncode({
                'translations': [
                  {
                    'key': 'english_rwwad',
                    'title': 'English Translation - Rowwad',
                    'language_iso_code': 'en',
                    'version': '1.0.21',
                    'description': 'Translated by Rowwad Translation Center',
                    'direction': 'ltr',
                    'last_update': 1772061267,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(repository.close);

        final editions = await repository.getTranslations();

        expect(editions, hasLength(1));
        expect(editions.single.key, 'english_rwwad');
        expect(editions.single.version, '1.0.21');
        expect(editions.single.languageCode, 'en');
        expect(editions.single.direction, 'ltr');
        expect(editions.single.description, contains('Rowwad'));
      },
    );

    test(
      'downloads the selected QuranEnc edition once and reuses it offline',
      () async {
        const translation = 'In the name of Allah.[1]';
        const footnotes = '[1] Publisher footnote.';
        final root = await Directory.systemTemp.createTemp(
          'athaar-quranenc-pack-test-',
        );
        addTearDown(() => root.delete(recursive: true));
        var requestCount = 0;
        final packClient = MockClient((request) async {
          requestCount++;
          expect(request.url.host, 'quranenc.com');
          expect(
            request.url.path,
            startsWith('/api/v1/translation/sura/english_rwwad/'),
          );
          final surah = int.parse(request.url.pathSegments.last);
          final rows = List.generate(
            QuranEncTranslationPackStore.ayahCounts[surah - 1],
            (index) => {
              'sura': '$surah',
              'aya': '${index + 1}',
              'translation': surah == 1 && index == 0
                  ? translation
                  : 'Translation $surah:${index + 1}',
              'footnotes': surah == 1 && index == 0 ? footnotes : '',
            },
          );
          return http.Response(
            jsonEncode({'result': rows}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        final repository = QuranStudyRepository(
          translationPackStore: QuranEncTranslationPackStore(
            client: packClient,
            supportDirectory: () async => root,
          ),
        );
        addTearDown(repository.close);

        await expectLater(
          repository.getTranslation(
            key: 'english_rwwad',
            version: '1.0.21',
            surah: 1,
            ayah: 1,
          ),
          throwsStateError,
        );
        expect(requestCount, 0);

        await repository.downloadTranslationEdition(
          key: 'english_rwwad',
          version: '1.0.21',
        );
        final result = await repository.getTranslation(
          key: 'english_rwwad',
          version: '1.0.21',
          surah: 1,
          ayah: 1,
        );
        final again = await repository.getTranslation(
          key: 'english_rwwad',
          version: '1.0.21',
          surah: 1,
          ayah: 1,
        );

        expect(result.text, translation);
        expect(result.footnotes, footnotes);
        expect(result.surahNumber, 1);
        expect(result.ayahNumber, 1);
        expect(again.text, translation);
        expect(requestCount, 114);
      },
    );

    test(
      'serves a previously downloaded translation edition after restart',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'athaar-quranenc-reopen-test-',
        );
        addTearDown(() => root.delete(recursive: true));
        final firstStore = QuranEncTranslationPackStore(
          client: MockClient((request) async {
            final surah = int.parse(request.url.pathSegments.last);
            final rows = List.generate(
              QuranEncTranslationPackStore.ayahCounts[surah - 1],
              (index) => {
                'sura': '$surah',
                'aya': '${index + 1}',
                'translation': 'Offline text $surah:${index + 1}',
                'footnotes': '',
              },
            );
            return http.Response(jsonEncode({'result': rows}), 200);
          }),
          supportDirectory: () async => root,
        );
        await firstStore.downloadEdition(
          key: 'english_rwwad',
          version: '1.0.21',
        );
        await firstStore.getAyah(
          key: 'english_rwwad',
          version: '1.0.21',
          surah: 1,
          ayah: 1,
        );
        firstStore.close();

        final offlineStore = QuranEncTranslationPackStore(
          client: MockClient((request) async {
            fail('No network request is expected for a complete local pack.');
          }),
          supportDirectory: () async => root,
        );
        final result = await offlineStore.getAyah(
          key: 'english_rwwad',
          version: '1.0.21',
          surah: 2,
          ayah: 286,
        );
        offlineStore.close();

        expect(result?['translation'], 'Offline text 2:286');
      },
    );

    test(
      'loads the complete Al-Jami Al-Wajiz pack and retains it offline',
      () async {
        const tafsirText = 'نص التفسير كما ورد من المؤلف دون تعديل.';
        final tafsirBytes = utf8.encode(
          jsonEncode([
            {
              'surah_number': 1,
              'ayah_number': '1',
              'tafsir_text': tafsirText,
              'ayah_text': 'بِسْمِ اللَّهِ',
            },
          ]),
        );
        final surahInfoBytes = utf8.encode(
          jsonEncode([
            {'number': 1, 'name': 'الفاتحة'},
          ]),
        );
        String blobSha1(List<int> bytes) => sha1.convert([
          ...utf8.encode('blob ${bytes.length}\u0000'),
          ...bytes,
        ]).toString();
        final root = await Directory.systemTemp.createTemp(
          'athaar-wajiz-pack-test-',
        );
        addTearDown(() => root.delete(recursive: true));
        var requestCount = 0;
        final store = WajizTafsirPackStore(
          client: MockClient((request) async {
            requestCount++;
            if (request.url.path.endsWith('ayah-test.json')) {
              return http.Response.bytes(tafsirBytes, 200);
            }
            if (request.url.path.endsWith('surah-test.json')) {
              return http.Response.bytes(surahInfoBytes, 200);
            }
            return http.Response('', 404);
          }),
          supportDirectory: () async => root,
          sourceBaseUrl: 'https://content.example.test',
          expectedTafsirRecordCount: 1,
          expectedSurahInfoCount: 1,
          assets: [
            WajizTafsirPackAsset(
              name: 'ayah-test.json',
              bytes: tafsirBytes.length,
              gitBlobSha1: blobSha1(tafsirBytes),
              firstSurah: 1,
              lastSurah: 114,
            ),
            WajizTafsirPackAsset(
              name: 'surah-test.json',
              bytes: surahInfoBytes.length,
              gitBlobSha1: blobSha1(surahInfoBytes),
              firstSurah: 1,
              lastSurah: 114,
              isSurahInfo: true,
            ),
          ],
        );
        final repository = QuranStudyRepository(tafsirPackStore: store);
        addTearDown(repository.close);

        await expectLater(
          repository.getTafsir(surah: 1, ayah: 1),
          throwsStateError,
        );
        expect(requestCount, 0);
        await repository.downloadTafsirPack();
        final result = await repository.getTafsir(surah: 1, ayah: 1);
        final again = await repository.getTafsir(surah: 1, ayah: 1);

        expect(result.text, tafsirText);
        expect(result.surahNumber, 1);
        expect(result.ayahNumber, 1);
        expect(again.text, tafsirText);
        expect(requestCount, 2);

        final installedTafsir = File(
          '${root.path}/athaar_content/jami_wajiz_${WajizTafsirPackStore.sourceRevision}/ayah-test.json',
        );
        final lastKnownGood = await installedTafsir.readAsBytes();
        final failingReplacement = WajizTafsirPackStore(
          client: MockClient((request) async => http.Response('[]', 200)),
          supportDirectory: () async => root,
          sourceBaseUrl: 'https://content.example.test',
          expectedTafsirRecordCount: 1,
          expectedSurahInfoCount: 1,
          assets: [
            WajizTafsirPackAsset(
              name: 'ayah-test.json',
              bytes: 2,
              gitBlobSha1: '0000000000000000000000000000000000000000',
              firstSurah: 1,
              lastSurah: 114,
            ),
            WajizTafsirPackAsset(
              name: 'surah-test.json',
              bytes: surahInfoBytes.length,
              gitBlobSha1: blobSha1(surahInfoBytes),
              firstSurah: 1,
              lastSurah: 114,
              isSurahInfo: true,
            ),
          ],
        );
        await expectLater(failingReplacement.download(), throwsFormatException);
        failingReplacement.close();
        expect(await installedTafsir.readAsBytes(), lastKnownGood);
      },
    );

    test('parses verse-by-verse Arabic reciter editions', () async {
      final repository = QuranStudyRepository(
        client: MockClient((request) async {
          expect(request.url.host, 'api.alquran.cloud');
          expect(request.url.path, '/v1/edition');
          expect(request.url.queryParameters['format'], 'audio');
          expect(request.url.queryParameters['language'], 'ar');
          expect(request.url.queryParameters['type'], 'versebyverse');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'code': 200,
                'status': 'OK',
                'data': [
                  {
                    'identifier': 'ar.husary',
                    'name': 'محمود خليل الحصري',
                    'englishName': 'Husary',
                    'format': 'audio',
                    'type': 'versebyverse',
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(repository.close);

      final editions = await repository.getAudioEditions();

      expect(editions, hasLength(1));
      expect(editions.single.identifier, 'ar.husary');
      expect(editions.single.displayName, 'محمود خليل الحصري');
    });

    test(
      'reuses the saved reciter catalogue after restart without network',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'athaar-reciter-catalogue-test-',
        );
        addTearDown(() => root.delete(recursive: true));
        final payload = jsonEncode({
          'code': 200,
          'status': 'OK',
          'data': [
            {
              'identifier': 'ar.husary',
              'name': 'محمود خليل الحصري',
              'englishName': 'Husary',
              'format': 'audio',
              'type': 'versebyverse',
            },
          ],
        });
        final catalogueFile = File('${root.path}/edition-catalogue.json');
        Future<void> saveCatalogue(List<int> bytes) async {
          await catalogueFile.writeAsBytes(bytes, flush: true);
        }

        Future<List<int>?> readCatalogue() async {
          if (!await catalogueFile.exists()) return null;
          return catalogueFile.readAsBytes();
        }

        final firstRepository = QuranStudyRepository(
          client: MockClient(
            (request) async => http.Response.bytes(
              utf8.encode(payload),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            ),
          ),
          saveReciterCatalogue: saveCatalogue,
          readReciterCatalogue: readCatalogue,
        );
        await firstRepository.getAudioEditions();
        firstRepository.close();

        final offlineRepository = QuranStudyRepository(
          client: MockClient((request) async {
            fail('A saved reciter catalogue must be served without network.');
          }),
          readReciterCatalogue: readCatalogue,
        );
        addTearDown(offlineRepository.close);

        final editions = await offlineRepository.getAudioEditions();
        expect(editions, hasLength(1));
        expect(editions.single.identifier, 'ar.husary');
        expect(editions.single.displayName, 'محمود خليل الحصري');
      },
    );

    test('accepts only HTTPS audio URLs returned by the provider', () async {
      final repository = QuranStudyRepository(
        client: MockClient((request) async {
          expect(request.url.path, '/v1/ayah/1:1/ar.husary');
          return http.Response(
            jsonEncode({
              'code': 200,
              'status': 'OK',
              'data': {
                'audio': 'https://cdn.islamic.network/quran/audio/128/ar.husary/1.mp3',
              },
            }),
            200,
          );
        }),
      );
      addTearDown(repository.close);

      final uri = await repository.getAyahAudioUri(
        surah: 1,
        ayah: 1,
        edition: 'ar.husary',
      );

      expect(uri.scheme, 'https');
      expect(uri.host, 'cdn.islamic.network');
    });

    test('accepts the Hafs final ayahs for surahs 76 to 78', () async {
      final requested = <String>[];
      final repository = QuranStudyRepository(
        client: MockClient((request) async {
          requested.add(request.url.path);
          return http.Response(
            jsonEncode({
              'data': {
                'audio': 'https://cdn.islamic.network/quran/audio/128/ar.husary/1.mp3',
              },
            }),
            200,
          );
        }),
      );
      addTearDown(repository.close);

      for (final reference in [
        (surah: 76, ayah: 31),
        (surah: 77, ayah: 50),
        (surah: 78, ayah: 40),
      ]) {
        await repository.getAyahAudioUri(
          surah: reference.surah,
          ayah: reference.ayah,
          edition: 'ar.husary',
        );
      }

      expect(requested, hasLength(3));
      await expectLater(
        repository.getAyahAudioUri(surah: 76, ayah: 32, edition: 'ar.husary'),
        throwsRangeError,
      );
      await expectLater(
        repository.getAyahAudioUri(surah: 77, ayah: 51, edition: 'ar.husary'),
        throwsRangeError,
      );
      await expectLater(
        repository.getAyahAudioUri(surah: 78, ayah: 41, edition: 'ar.husary'),
        throwsRangeError,
      );
      expect(requested, hasLength(3));
    });

    test('rejects invalid Quran references before sending a request', () async {
      final repository = QuranStudyRepository(
        client: MockClient((request) async {
          fail('No request should be sent for an invalid reference.');
        }),
      );
      addTearDown(repository.close);

      for (final reference in [
        (surah: 0, ayah: 1),
        (surah: 115, ayah: 1),
        (surah: 1, ayah: 8),
        (surah: 2, ayah: 287),
        (surah: 13, ayah: 44),
        (surah: 114, ayah: 7),
      ]) {
        await expectLater(
          repository.getTranslation(
            key: 'english_rwwad',
            version: '1.0.21',
            surah: reference.surah,
            ayah: reference.ayah,
          ),
          throwsRangeError,
          reason: 'Surah ${reference.surah} has no ayah ${reference.ayah}.',
        );
      }
    });

    test('rejects an untrusted audio host', () async {
      final repository = QuranStudyRepository(
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'data': {'audio': 'https://example.com/audio.mp3'},
            }),
            200,
          );
        }),
      );
      addTearDown(repository.close);

      await expectLater(
        repository.getAyahAudioUri(surah: 1, ayah: 1, edition: 'ar.husary'),
        throwsFormatException,
      );
    });

    test(
      'rejects unsafe reciter identifiers before sending a request',
      () async {
        final repository = QuranStudyRepository(
          client: MockClient((request) async {
            fail(
              'No request should be sent for an invalid edition identifier.',
            );
          }),
        );
        addTearDown(repository.close);

        await expectLater(
          repository.getAyahAudioUri(
            surah: 1,
            ayah: 1,
            edition: '../unexpected',
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
