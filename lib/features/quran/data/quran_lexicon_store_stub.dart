import 'package:http/http.dart' as http;

import 'quran_lexicon_entry.dart';

typedef QuranLexiconCacheRead = Future<List<int>?> Function(String key);
typedef QuranLexiconCacheWrite = Future<void> Function(
  String key,
  List<int> bytes,
);
typedef QuranLexiconCacheDelete = Future<void> Function(String key);

/// Web fallback: lookup is available only on native platforms in this release.
class QuranLexiconStore {
  QuranLexiconStore({
    http.Client? client,
    QuranLexiconCacheRead? readCache,
    QuranLexiconCacheWrite? writeCache,
    QuranLexiconCacheDelete? deleteCache,
    Future<Object> Function()? supportDirectory,
  }) : _client = client ?? http.Client();

  final http.Client _client;

  bool get isSupported => false;

  Future<QuranLexiconEntry> lookup(String word) async {
    throw UnsupportedError(
      'Offline Arabic lexicon caching is available in the Android and iOS app.',
    );
  }

  void close() => _client.close();
}
