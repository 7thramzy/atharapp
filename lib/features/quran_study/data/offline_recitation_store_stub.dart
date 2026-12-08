import 'dart:async';

/// Cooperative cancellation token shared with the native store API.
class OfflineRecitationDownloadCancellation {
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  void throwIfCancelled() {
    if (isCancelled) throw const OfflineRecitationDownloadCancelled();
  }
}

class OfflineRecitationDownloadCancelled implements Exception {
  const OfflineRecitationDownloadCancelled();

  @override
  String toString() => 'The audio download was cancelled.';
}

/// Web fallback. Offline downloads are available on Android, iOS and desktop.
class OfflineRecitationStore {
  bool get isSupported => false;

  Future<String?> localSurahPath({
    required String edition,
    required int surah,
  }) async => null;

  Future<bool> isSurahDownloaded({
    required String edition,
    required int surah,
  }) async => false;

  Future<Set<int>> downloadedSurahs(String edition) async => <int>{};

  Future<int> downloadedBytes(String edition) async => 0;

  Future<List<String>> downloadedEditions() async => const <String>[];

  Future<bool> hasPartialSurah({
    required String edition,
    required int surah,
  }) async => false;

  Future<String> downloadSurah({
    required String edition,
    required int surah,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    OfflineRecitationDownloadCancellation? cancellation,
  }) async {
    throw UnsupportedError(
      'Offline recitation downloads are not available on this platform.',
    );
  }

  Future<void> saveEditionCatalogue(List<int> bytes) async {}

  Future<List<int>?> readEditionCatalogue() async => null;

  Future<void> deleteSurah({
    required String edition,
    required int surah,
  }) async {}

  Future<void> deleteAllForEdition(String edition) async {}
  void close() {}
}
