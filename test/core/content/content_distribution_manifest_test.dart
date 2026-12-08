import 'package:athaar/core/content/content_distribution_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kAthaarContentResources', () {
    test('contains all nine documented content resources with unique IDs', () {
      expect(kAthaarContentResources, hasLength(9));

      final ids = kAthaarContentResources.map((r) => r.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(
        ids,
        containsAll(<String>[
          'tanzil-uthmani-v1.1',
          'opendua-hisn-al-muslim-v0.0.4',
          'alquran-cloud-islamic-network-recitations',
          'quran-asr-small-tasmi-model',
          'al-jami-al-wajiz-tafsir',
          'quranenc-translations',
          'qcf-mushaf-font-page-assets',
          'arabic-word-by-word-lexical-dataset',
          'cairo-ui-font',
        ]),
      );
    });

    test('passes all mandatory field and distribution policy invariants', () {
      expect(
        validateContentDistributionManifest(kAthaarContentResources),
        isEmpty,
      );

      for (final resource in kAthaarContentResources) {
        expect(resource.id.trim(), isNotEmpty);
        expect(resource.titleAr.trim(), isNotEmpty);
        expect(resource.titleEn.trim(), isNotEmpty);
        expect(resource.sourceName.trim(), isNotEmpty);
        expect(resource.authorOrRightsHolder.trim(), isNotEmpty);
        expect(resource.editionOrVersion.trim(), isNotEmpty);
        expect(resource.licenseIdentifier.trim(), isNotEmpty);
        expect(resource.sourceUrl.trim(), isNotEmpty);
        expect(resource.attribution.trim(), isNotEmpty);
        expect(resource.limitations.trim(), isNotEmpty);
        expect(Uri.tryParse(resource.sourceUrl)?.isAbsolute, isTrue);
      }
    });

    test('never marks blocked resources as offlineAvailableByDefault', () {
      final blocked = kAthaarContentResources
          .where((r) => r.distributionClass == ContentDistributionClass.blocked)
          .toList();

      expect(blocked, hasLength(2));
      for (final resource in blocked) {
        expect(resource.isBlocked, isTrue);
        expect(resource.isAllowedForDistribution, isFalse);
        expect(resource.offlineAvailableByDefault, isFalse);
        expect(resource.userDownloadSupported, isFalse);
      }

      final qcf = findAthaarContentResource('qcf-mushaf-font-page-assets');
      expect(qcf, isNotNull);
      expect(qcf!.licenseIdentifier, contains('MIT'));
      expect(qcf.limitations, contains('KFGQPC'));

      final lexical = findAthaarContentResource(
        'arabic-word-by-word-lexical-dataset',
      );
      expect(lexical, isNotNull);
      expect(lexical!.isBlocked, isTrue);
    });

    test(
      'never classifies userDownloadedOffline resources as bundledOffline',
      () {
        final userDownloaded = kAthaarContentResources
            .where(
              (r) =>
                  r.distributionClass ==
                  ContentDistributionClass.userDownloadedOffline,
            )
            .toList();

        expect(userDownloaded, hasLength(2));
        for (final resource in userDownloaded) {
          expect(resource.isBundledOffline, isFalse);
          expect(resource.isUserDownloadedOffline, isTrue);
          expect(resource.offlineAvailableByDefault, isFalse);
          expect(resource.userDownloadSupported, isTrue);
        }

        final tasmiModel = findAthaarContentResource(
          'quran-asr-small-tasmi-model',
        );
        expect(tasmiModel, isNotNull);
        expect(tasmiModel!.isUserDownloadedOffline, isTrue);
        expect(tasmiModel.licenseIdentifier, contains('MIT'));
        expect(tasmiModel.licenseIdentifier, contains('separate terms'));
        expect(tasmiModel.limitations, contains('training data'));

        final recitations = findAthaarContentResource(
          'alquran-cloud-islamic-network-recitations',
        );
        expect(recitations, isNotNull);
        expect(recitations!.limitations, contains('app-private'));
      },
    );

    test('records verified Tanzil Uthmani v1.1 SHA-256 and bundled status', () {
      final tanzil = findAthaarContentResource('tanzil-uthmani-v1.1');
      expect(tanzil, isNotNull);
      expect(
        tanzil!.distributionClass,
        ContentDistributionClass.bundledOffline,
      );
      expect(tanzil.offlineAvailableByDefault, isTrue);
      expect(tanzil.userDownloadSupported, isFalse);
      expect(
        tanzil.sha256,
        equals(
          '4b91f9e6e8ac645d039e4ed85b3be492e795232a31cd22d668ac58238722e26f',
        ),
      );
      expect(tanzil.sha256, equals(kTanzilUthmaniSha256));
    });

    test(
      'records expected policies for OpenDua, Wajiz, QuranEnc, and Cairo',
      () {
        final openDua = findAthaarContentResource(
          'opendua-hisn-al-muslim-v0.0.4',
        );
        expect(openDua, isNotNull);
        expect(
          openDua!.distributionClass,
          ContentDistributionClass.bundledOffline,
        );
        expect(openDua.licenseIdentifier, contains('CC BY 4.0'));
        expect(openDua.offlineAvailableByDefault, isTrue);

        final wajiz = findAthaarContentResource('al-jami-al-wajiz-tafsir');
        expect(wajiz, isNotNull);
        expect(wajiz!.distributionClass, ContentDistributionClass.onlineOnly);
        expect(wajiz.licenseIdentifier, contains('CC BY-ND 4.0'));
        expect(wajiz.licenseIdentifier, contains('verbatim redistribution'));
        expect(wajiz.limitations, contains('does not persist an offline'));
        expect(wajiz.editionOrVersion, contains('v1.2.3'));
        expect(wajiz.offlineAvailableByDefault, isFalse);
        expect(wajiz.userDownloadSupported, isFalse);

        final quranEnc = findAthaarContentResource('quranenc-translations');
        expect(quranEnc, isNotNull);
        expect(
          quranEnc!.distributionClass,
          ContentDistributionClass.onlineOnly,
        );
        expect(quranEnc.offlineAvailableByDefault, isFalse);

        final cairo = findAthaarContentResource('cairo-ui-font');
        expect(cairo, isNotNull);
        expect(
          cairo!.distributionClass,
          ContentDistributionClass.approvedNotIntegrated,
        );
        expect(cairo.licenseIdentifier, contains('OFL'));
        expect(cairo.limitations, contains('OFL 1.1'));
        expect(cairo.isAllowedForDistribution, isTrue);
        expect(cairo.offlineAvailableByDefault, isFalse);
        expect(cairo.userDownloadSupported, isFalse);
        expect(cairo.offlineAvailableByDefault, isFalse);
      },
    );

    test('findAthaarContentResource returns null for unknown IDs', () {
      expect(findAthaarContentResource('non-existent-resource'), isNull);
    });
  });

  group('validateContentDistributionManifest', () {
    test('detects duplicate IDs, blocked offline flags, and invalid digests', () {
      const invalidManifest = <ContentResourcePolicy>[
        ContentResourcePolicy(
          id: 'dup-id',
          titleAr: 'مورد أول',
          titleEn: 'First',
          distributionClass: ContentDistributionClass.blocked,
          sourceName: 'Source',
          authorOrRightsHolder: 'Holder',
          editionOrVersion: '1.0',
          licenseIdentifier: 'BLOCKED',
          sourceUrl: 'https://example.com',
          sha256: 'not-a-valid-sha256',
          attribution: 'Attribution',
          limitations: 'Blocked',
          offlineAvailableByDefault: true,
          userDownloadSupported: false,
        ),
        ContentResourcePolicy(
          id: 'dup-id',
          titleAr: 'مورد مكرر',
          titleEn: 'Second',
          distributionClass: ContentDistributionClass.userDownloadedOffline,
          sourceName: 'Source',
          authorOrRightsHolder: 'Holder',
          editionOrVersion: '1.0',
          licenseIdentifier: 'Terms',
          sourceUrl: 'https://example.com',
          attribution: 'Attribution',
          limitations: 'Private only',
          offlineAvailableByDefault: true,
          userDownloadSupported: false,
        ),
      ];

      final violations = validateContentDistributionManifest(invalidManifest);
      expect(
        violations,
        containsAll(<Matcher>[
          contains('duplicate resource id'),
          contains('sha256 must be 64 lowercase hex characters'),
          contains('blocked must have offlineAvailableByDefault = false'),
          contains(
            'userDownloadedOffline must have offlineAvailableByDefault = false',
          ),
          contains(
            'userDownloadedOffline must have userDownloadSupported = true',
          ),
        ]),
      );
    });
  });
}
