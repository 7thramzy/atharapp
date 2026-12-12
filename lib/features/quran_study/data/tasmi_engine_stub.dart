import 'dart:typed_data';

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

  Future<void> startLiveRecognition() async {
    throw UnsupportedError('التسميع الحي المحلي غير متاح على الويب.');
  }

  Future<String> transcribeLiveWindow(Float32List samples) async {
    throw UnsupportedError('التسميع الحي المحلي غير متاح على الويب.');
  }

  Future<void> stopLiveRecognition() async {}

  Future<String> transcribeWav(String wavPath) async {
    throw UnsupportedError('التسميع التلقائي المحلي غير متاح على الويب.');
  }

  void close() {}
}
