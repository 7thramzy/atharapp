class QuranLexiconEntry {
  const QuranLexiconEntry({
    required this.term,
    required this.text,
    required this.sourceUrl,
    required this.revisionId,
    required this.revisionTimestamp,
  });

  final String term;
  final String text;
  final String sourceUrl;
  final int? revisionId;
  final String? revisionTimestamp;

  static const licenseName = 'Creative Commons Attribution-ShareAlike 4.0';
  static const licenseUrl = 'https://creativecommons.org/licenses/by-sa/4.0/';
  static const sourceName = 'Wiktionary Arabic contributors';
}
