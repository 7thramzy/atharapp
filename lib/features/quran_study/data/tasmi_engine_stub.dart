typedef TasmiDownloadProgress = void Function(int received, int? total);

class TasmiEngine {
  Future<bool> isModelAvailable() async => false;

  Future<void> deleteModel() async {}
  Future<void> ensureModel({
    TasmiDownloadProgress? onProgress,
    bool Function()? isCancelled,
  }) async {
    throw UnsupportedError('التسميع التلقائي المحلي غير متاح على الويب.');
  }

  Future<void> initialize({TasmiDownloadProgress? onProgress}) async {
    throw UnsupportedError(
      'التسميع التلقائي المحلي متاح على الأجهزة المدعومة فقط.',
    );
  }

  Future<String> transcribeWav(String wavPath) async {
    throw UnsupportedError('التسميع التلقائي المحلي غير متاح على الويب.');
  }

  void close() {}
}
