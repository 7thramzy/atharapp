typedef TasmiDownloadProgress = void Function(int received, int total);

class TasmiEngine {
  // Keep the constructor API aligned with the native implementation.
  TasmiEngine({String? key});

  bool get isConfigured => false;
  bool get isReady => false;

  Future<void> initialize({TasmiDownloadProgress? onProgress}) async {
    throw UnsupportedError(
      'محرك TajweedFormer متاح في إصداري Android وiOS المدعومين فقط.',
    );
  }

  Future<Stream<String>> listen() async {
    throw UnsupportedError('التسميع غير متاح على هذه المنصة.');
  }

  Future<String> finish() async => '';

  Future<void> cancel() async {}

  Future<void> close() async {}
}
