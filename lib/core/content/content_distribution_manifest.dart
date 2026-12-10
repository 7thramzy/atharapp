/// Distribution and licensing policy classification for Athaar content assets.
enum ContentDistributionClass {
  /// Approved and safe to bundle inside the offline application package.
  bundledOffline,

  /// Downloaded only on explicit user request into app-private storage.
  userDownloadedOffline,

  /// Retrieved online per request without persistent local storage.
  onlineOnly,

  /// Retrieved online per request with optional bounded local caching.
  onlineWithLocalCache,

  /// Rights are clear, but the exact asset is not yet integrated into Athaar.
  approvedNotIntegrated,

  /// Blocked from public distribution or offline bundling until rights clear.
  blocked,
}

/// Canonical SHA-256 digest of the verified Tanzil Uthmani v1.1 source text.
const String kTanzilUthmaniSha256 =
    '4b91f9e6e8ac645d039e4ed85b3be492e795232a31cd22d668ac58238722e26f';

/// Machine-readable distribution, provenance, and licensing policy record for a
/// content resource tracked in `docs/CONTENT_SOURCES.md`.
class ContentResourcePolicy {
  const ContentResourcePolicy({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.distributionClass,
    required this.sourceName,
    required this.authorOrRightsHolder,
    required this.editionOrVersion,
    required this.licenseIdentifier,
    required this.sourceUrl,
    this.sha256,
    required this.attribution,
    required this.limitations,
    required this.offlineAvailableByDefault,
    required this.userDownloadSupported,
  });

  final String id;
  final String titleAr;
  final String titleEn;
  final ContentDistributionClass distributionClass;
  final String sourceName;
  final String authorOrRightsHolder;
  final String editionOrVersion;
  final String licenseIdentifier;
  final String sourceUrl;
  final String? sha256;
  final String attribution;
  final String limitations;
  final bool offlineAvailableByDefault;
  final bool userDownloadSupported;

  bool get isBundledOffline =>
      distributionClass == ContentDistributionClass.bundledOffline;

  bool get isUserDownloadedOffline =>
      distributionClass == ContentDistributionClass.userDownloadedOffline;

  bool get isOnlineWithLocalCache =>
      distributionClass == ContentDistributionClass.onlineWithLocalCache;

  bool get isBlocked => distributionClass == ContentDistributionClass.blocked;

  bool get isAllowedForDistribution => !isBlocked;
}

/// Authoritative programmatic registry of Athaar's current content resources,
/// aligned with `docs/CONTENT_SOURCES.md` and `docs/DECISIONS.md`.
const List<ContentResourcePolicy>
kAthaarContentResources = <ContentResourcePolicy>[
  ContentResourcePolicy(
    id: 'tanzil-uthmani-v1.1',
    titleAr: 'نص القرآن الكريم — الرسم العثماني (Tanzil)',
    titleEn: 'Tanzil Quran Text (Uthmani v1.1)',
    distributionClass: ContentDistributionClass.bundledOffline,
    sourceName: 'Tanzil Project',
    authorOrRightsHolder: 'Tanzil Project',
    editionOrVersion: 'Uthmani v1.1',
    licenseIdentifier: 'CC BY 3.0 with Tanzil verbatim text terms',
    sourceUrl: 'https://tanzil.net/docs/Text_License',
    sha256: kTanzilUthmaniSha256,
    attribution:
        'Tanzil Project (https://tanzil.net) — Quran Text Uthmani v1.1 '
        '(CC BY 3.0; verbatim copy with complete copyright notice).',
    limitations:
        'Must remain verbatim without normalization, diacritic stripping, '
        'pause-mark edits, or text modification. Any search normalization '
        'must reside in a separate index. Preserve the complete license '
        'notice and provide a link to tanzil.net.',
    offlineAvailableByDefault: true,
    userDownloadSupported: false,
  ),
  ContentResourcePolicy(
    id: 'opendua-hisn-al-muslim-v0.0.4',
    titleAr: 'الأذكار والأدعية — OpenDua / حصن المسلم',
    titleEn: 'OpenDua / Hisn al-Muslim Adhkar Core',
    distributionClass: ContentDistributionClass.bundledOffline,
    sourceName: 'OpenDua (Ihsan Labs at the Human Development Fund)',
    authorOrRightsHolder:
        "Sa'id ibn Ali ibn Wahf al-Qahtani (underlying Hisn al-Muslim); "
        'Ihsan Labs / Human Development Fund (OpenDua editorial text and structure)',
    editionOrVersion: 'v0.0.4',
    licenseIdentifier: 'CC BY 4.0 (editorial text & dataset structure; no ownership claim over underlying religious texts)',
    sourceUrl: 'https://opendua.org/v0.0.4/catalogue.json',
    attribution:
        'OpenDua dataset v0.0.4 (https://opendua.org), by Ihsan Labs at '
        "the Human Development Fund. Based on Hisn al-Muslim by Sa'id ibn "
        'Ali ibn Wahf al-Qahtani. OpenDua editorial text, dataset structure '
        'and the recitation by Muhammad Jumah are licensed CC BY 4.0. '
        'OpenDua makes no ownership claim over the underlying religious texts.',
    limitations:
        'Bundled offline core only; entries remain unreviewed '
        '(source_verified = false) until independent scholarly review. '
        'Keep instruction and narration blocks distinct from recitation '
        'text. OpenDua audio is neither bundled nor streamed.',
    offlineAvailableByDefault: true,
    userDownloadSupported: false,
  ),
  ContentResourcePolicy(
    id: 'alquran-cloud-islamic-network-recitations',
    titleAr: 'التلاوات الصوتية — AlQuran Cloud / Islamic Network',
    titleEn: 'AlQuran Cloud / Islamic Network Recitations',
    distributionClass: ContentDistributionClass.userDownloadedOffline,
    sourceName: 'AlQuran Cloud / Islamic Network CDN',
    authorOrRightsHolder: 'Respective reciters and copyright holders (via AlQuran Cloud / Islamic Network)',
    editionOrVersion: 'Per-reciter verse & surah catalogue (terms 2026-11-13)',
    licenseIdentifier: 'AlQuran Cloud Terms (Personal and educational listening only; reciter retains copyright)',
    sourceUrl: 'https://alquran.cloud/terms-and-conditions',
    attribution:
        'AlQuran Cloud / Islamic Network — Display reciter name, edition '
        'ID, and source; recordings remain copyrighted by their respective '
        'reciters or rights holders.',
    limitations:
        'User-requested streaming and private on-device downloads in '
        'app-private support storage only. Must not be bundled in the '
        'installer, exported, shared, mirrored, uploaded, or used for '
        'AI/ML training or evaluation. Re-review required before ads or '
        'commercial distribution; remove withdrawn recordings.',
    offlineAvailableByDefault: false,
    userDownloadSupported: true,
  ),
  ContentResourcePolicy(
    id: 'quran-asr-small-tasmi-model',
    titleAr: 'نموذج التسميع الصوتي — Quran ASR Small',
    titleEn: 'Quran ASR Small Tasmi Model',
    distributionClass: ContentDistributionClass.userDownloadedOffline,
    sourceName: 'Abdou/quran-asr-small (Hugging Face)',
    authorOrRightsHolder: 'Model author: Abdou; training-data rights remain with their respective owners',
    editionOrVersion:
        'Pinned revision 0c2744b9b05c9a9f50f9c0eab4f6c7f9e2a1a9d7',
    licenseIdentifier: 'MIT (model weights); upstream training datasets retain separate terms (tlog: CC-BY-4.0)',
    sourceUrl: 'https://huggingface.co/Abdou/quran-asr-small/tree/0c2744b9b05c9a9f50f9c0eab4f6c7f9e2a1a9d7',
    attribution: 'Quran ASR Small by Abdou, Hugging Face revision 0c2744b9b05c9a9f50f9c0eab4f6c7f9e2a1a9d7; model weights licensed MIT.',
    limitations: 'Downloaded only on explicit user request into app-private storage. The MIT license applies to model weights only; it does not relicense upstream training data. Do not redistribute training datasets or imply they are MIT-licensed. Model output is an assistive estimate, not a religious ruling or authoritative tajwid assessment.',
    offlineAvailableByDefault: false,
    userDownloadSupported: true,
  ),
  ContentResourcePolicy(
    id: 'al-jami-al-wajiz-tafsir',
    titleAr: 'تفسير الجامع الوجيز في تفسير آي الكتاب العزيز',
    titleEn: "Al-Jami' Al-Wajiz fi Tafsir Ay al-Kitab al-Aziz",
    distributionClass: ContentDistributionClass.userDownloadedOffline,
    sourceName: 'Author repository yamanamr/quran-tafsir-jami-wajiz; pinned source revision',
    authorOrRightsHolder: 'Sheikh Dr. Ayman Fathih Al-Amer',
    editionOrVersion:
        'Author repository revision 9ebcb53f813f538aa0d5ed483d67ac7cc7f67660',
    licenseIdentifier: 'CC BY-ND 4.0 — verbatim redistribution permitted, including commercial use',
    sourceUrl: 'https://github.com/yamanamr/quran-tafsir-jami-wajiz',
    attribution:
        "Al-Jami' Al-Wajiz fi Tafsir Ay al-Kitab al-Aziz by Sheikh Dr. "
        'Ayman Fathih Al-Amer (CC BY-ND 4.0; author repository revision '
        '9ebcb53f813f538aa0d5ed483d67ac7cc7f67660).',
    limitations:
        'The author license permits redistribution of the original tafsir '
        'verbatim, including commercial use, with attribution and a license '
        'link. The user explicitly starts the download; Athaar fetches the '
        'complete pinned pack from the author repository, verifies immutable '
        'Git blob hashes and exact file sizes, then keeps the original JSON '
        'files in app-private storage for offline reading. The download is '
        '27,556,028 bytes (about 27.6 MB decimal). Staged files are verified '
        'before replacing existing files; backup/rollback preserves the last '
        'valid copy on failure. Preserve author, revision and license '
        'attribution; never paraphrase, normalize, abridge or modify the text. '
        'Other bundled fields such as Quran ayah text retain their own source rights.',
    offlineAvailableByDefault: false,
    userDownloadSupported: true,
  ),
  ContentResourcePolicy(
    id: 'quranenc-translations',
    titleAr: 'ترجمات معاني القرآن الكريم — QuranEnc',
    titleEn: 'QuranEnc Translations of Meanings',
    distributionClass: ContentDistributionClass.userDownloadedOffline,
    sourceName: 'QuranEnc',
    authorOrRightsHolder:
        'Per-edition translators and publishers via QuranEnc.com',
    editionOrVersion: 'Per-edition dynamic catalogue (API v1)',
    licenseIdentifier:
        'QuranEnc Terms of Use (per-edition attribution and terms apply)',
    sourceUrl: 'https://quranenc.com/en/home/about/terms-of-use',
    attribution:
        'QuranEnc.com — Display translation title, language, version, '
        'edition description, direction, and publisher-provided footnotes.',
    limitations:
        'The user must explicitly request installation; selecting an edition or '
        'opening the translation view never starts a corpus download. The '
        'selected edition is downloaded as 114 original surah API responses '
        'and retained in app-private storage with completed-surah progress, '
        'actual downloaded-byte reporting, cancellation and retry. The total '
        'size varies by publisher edition and is measured from received files. '
        'Preserve all translation text and footnotes unchanged, retain '
        'publisher and edition/version metadata, and do not display '
        'inappropriate advertisements. Do not bundle translation data.',
    offlineAvailableByDefault: false,
    userDownloadSupported: true,
  ),
  ContentResourcePolicy(
    id: 'amiri-quran-font',
    titleAr: 'خط المصحف — Amiri Quran',
    titleEn: 'Amiri Quran Typeface',
    distributionClass: ContentDistributionClass.bundledOffline,
    sourceName: 'Amiri Project (upstream release 1.003)',
    authorOrRightsHolder:
        'The Amiri Project Authors and The Amiri Quran Project Authors',
    editionOrVersion: 'Amiri Quran Regular 1.003; upstream tag 1.003',
    licenseIdentifier: 'SIL Open Font License 1.1 (OFL-1.1)',
    sourceUrl: 'https://github.com/aliftype/amiri/tree/1.003',
    sha256: '5594121cfcd33d05ea4635b7908d15c0eced0c91aa06469a95354b3369ca2949',
    attribution:
        'Amiri Quran: Copyright 2010-2022 The Amiri Project Authors and '
        'The Amiri Quran Project Authors (https://github.com/aliftype/amiri); '
        'licensed under SIL Open Font License 1.1. Full OFL notice: '
        'assets/fonts/OFL-AmiriQuran.txt.',
    limitations:
        'Bundled as assets/fonts/AmiriQuran-Regular.ttf. The font binary is '
        'redistributable under OFL 1.1 with the accompanying copyright and '
        'licence notice. It changes typography only; the canonical Tanzil '
        'Uthmani v1.1 text remains verbatim.',
    offlineAvailableByDefault: true,
    userDownloadSupported: false,
  ),
  ContentResourcePolicy(
    id: 'qcf-mushaf-font-page-assets',
    titleAr: 'خطوط وأصول صفحات مصحف QCF (qcf_quran_plus)',
    titleEn: 'QCF Mushaf Font and Page Assets (qcf_quran_plus)',
    distributionClass: ContentDistributionClass.blocked,
    sourceName: 'qcf_quran_plus 0.1.1 (unverified pub.dev publisher)',
    authorOrRightsHolder:
        'King Fahd Glorious Quran Printing Complex (claimed origin); '
        'qcf_quran_plus package author (MIT code only)',
    editionOrVersion: '0.1.1 (604 QCF Tajweed page fonts + 3 TTFs + banner)',
    licenseIdentifier: 'MIT (package code only; embedded font and page assets BLOCKED pending provenance)',
    sourceUrl: 'https://github.com/hussein12347/qcf_quran_plus',
    attribution:
        'qcf_quran_plus 0.1.1 (MIT software license for code only); '
        'official KFGQPC digital rights apply only to verified official '
        'Complex files (https://qurancomplex.gov.sa/mushaf-printing).',
    limitations:
        'BLOCKED and excluded from Athaar distribution; no package assets are '
        'copied into the app. The previous legal gate is closed by removing '
        'the dependency, not by claiming a license for third-party files. '
        'The MIT code license does not license third-party fonts or page data.',
    offlineAvailableByDefault: false,
    userDownloadSupported: false,
  ),
  ContentResourcePolicy(
    id: 'arabic-word-by-word-lexical-dataset',
    titleAr: 'معجم معاني مفردات القرآن كلمة بكلمة (عربي)',
    titleEn: 'Arabic Word-by-Word Lexical Dataset',
    distributionClass: ContentDistributionClass.blocked,
    sourceName:
        'Unassigned (no licensed and reviewed Arabic lexical source yet)',
    authorOrRightsHolder:
        'Pending selection of an approved Arabic lexical rights holder',
    editionOrVersion: 'None approved',
    licenseIdentifier:
        'BLOCKED — no verified Arabic word-by-word dataset license',
    sourceUrl: 'https://api-docs.quran.foundation/',
    attribution:
        'No Arabic word-by-word lexical dataset is approved; invented or '
        'AI-generated Arabic glosses are strictly prohibited.',
    limitations:
        'BLOCKED for bundling or display until a separately licensed, '
        'edition-specific Arabic lexical source is approved by a qualified '
        'Arabic/Quran content reviewer. Do not substitute QAC English '
        'glosses or AI-generated explanations.',
    offlineAvailableByDefault: false,
    userDownloadSupported: false,
  ),
  ContentResourcePolicy(
    id: 'cairo-ui-font',
    titleAr: 'خط الواجهة — Cairo',
    titleEn: 'Cairo UI Font',
    distributionClass: ContentDistributionClass.approvedNotIntegrated,
    sourceName: 'Cairo Font Project (Gue3bara/Cairo)',
    authorOrRightsHolder: 'Mohamed Gaber / The Cairo Project Authors',
    editionOrVersion:
        'SIL OFL 1.1 (font binaries not yet bundled in pubspec.yaml)',
    licenseIdentifier: 'SIL Open Font License 1.1 (OFL-1.1)',
    sourceUrl: 'https://github.com/Gue3bara/Cairo',
    attribution:
        'Cairo font by Mohamed Gaber / The Cairo Project Authors '
        '(https://github.com/Gue3bara/Cairo), licensed under SIL OFL 1.1.',
    limitations:
        'Rights are cleared under SIL OFL 1.1. The exact Cairo font binary '
        'is not yet bundled in Athaar; before integration, pin the upstream '
        'revision and TTF SHA-256 and include OFL.txt and AUTHORS.txt. The '
        'font may be bundled with the app but must not be sold by itself or '
        'used as a substitute for a validated Quran Uthmani script font.',
    offlineAvailableByDefault: false,
    userDownloadSupported: false,
  ),
];

/// Looks up a registered [ContentResourcePolicy] by its stable [id].
ContentResourcePolicy? findAthaarContentResource(String id) {
  for (final resource in kAthaarContentResources) {
    if (resource.id == id) {
      return resource;
    }
  }
  return null;
}

final RegExp _sha256HexPattern = RegExp(r'^[0-9a-f]{64}$');

/// Validates structural and licensing invariants across [resources].
/// Returns an empty list when every policy entry satisfies all constraints.
List<String> validateContentDistributionManifest(
  List<ContentResourcePolicy> resources,
) {
  final violations = <String>[];
  final seenIds = <String>{};

  for (var index = 0; index < resources.length; index++) {
    final item = resources[index];
    final label = item.id.trim().isEmpty ? 'index:$index' : item.id;

    if (item.id.trim().isEmpty) {
      violations.add('$label: id must not be empty');
    } else if (!seenIds.add(item.id)) {
      violations.add('$label: duplicate resource id');
    }

    final requiredFields = <String, String>{
      'titleAr': item.titleAr,
      'titleEn': item.titleEn,
      'sourceName': item.sourceName,
      'authorOrRightsHolder': item.authorOrRightsHolder,
      'editionOrVersion': item.editionOrVersion,
      'licenseIdentifier': item.licenseIdentifier,
      'sourceUrl': item.sourceUrl,
      'attribution': item.attribution,
      'limitations': item.limitations,
    };

    for (final entry in requiredFields.entries) {
      if (entry.value.trim().isEmpty) {
        violations.add('$label: ${entry.key} must not be empty');
      }
    }

    final parsedUri = Uri.tryParse(item.sourceUrl);
    if (parsedUri == null ||
        !parsedUri.hasScheme ||
        (parsedUri.scheme != 'https' && parsedUri.scheme != 'http') ||
        parsedUri.host.isEmpty) {
      violations.add('$label: sourceUrl must be a valid HTTP(S) URL');
    }

    final digest = item.sha256;
    if (digest != null && !_sha256HexPattern.hasMatch(digest)) {
      violations.add('$label: sha256 must be 64 lowercase hex characters');
    }

    switch (item.distributionClass) {
      case ContentDistributionClass.bundledOffline:
        if (!item.offlineAvailableByDefault) {
          violations.add(
            '$label: bundledOffline must have offlineAvailableByDefault = true',
          );
        }
        if (item.userDownloadSupported) {
          violations.add(
            '$label: bundledOffline must not set userDownloadSupported = true',
          );
        }
      case ContentDistributionClass.userDownloadedOffline:
        if (item.offlineAvailableByDefault) {
          violations.add(
            '$label: userDownloadedOffline must have '
            'offlineAvailableByDefault = false',
          );
        }
        if (!item.userDownloadSupported) {
          violations.add(
            '$label: userDownloadedOffline must have '
            'userDownloadSupported = true',
          );
        }
      case ContentDistributionClass.onlineOnly:
        if (item.offlineAvailableByDefault) {
          violations.add(
            '$label: onlineOnly must have offlineAvailableByDefault = false',
          );
        }
        if (item.userDownloadSupported) {
          violations.add(
            '$label: onlineOnly must have userDownloadSupported = false',
          );
        }
      case ContentDistributionClass.onlineWithLocalCache:
        if (item.offlineAvailableByDefault) {
          violations.add(
            '$label: onlineWithLocalCache must have '
            'offlineAvailableByDefault = false',
          );
        }
      case ContentDistributionClass.approvedNotIntegrated:
        if (item.offlineAvailableByDefault) {
          violations.add(
            '$label: approvedNotIntegrated must have '
            'offlineAvailableByDefault = false',
          );
        }
        if (item.userDownloadSupported) {
          violations.add(
            '$label: approvedNotIntegrated must have '
            'userDownloadSupported = false',
          );
        }
      case ContentDistributionClass.blocked:
        if (item.offlineAvailableByDefault) {
          violations.add(
            '$label: blocked must have offlineAvailableByDefault = false',
          );
        }
        if (item.userDownloadSupported) {
          violations.add(
            '$label: blocked must have userDownloadSupported = false',
          );
        }
    }
  }

  return violations;
}
