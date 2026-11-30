import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';

typedef TasmiDownloadProgress = void Function(int received, int total);

/// Adapter around Quran Lab's official TajweedFormer SDK.
///
/// The SDK owns microphone capture, protected model storage, verification,
/// offline lease handling and its learner-controlled sharing consent.
class TasmiEngine {
  TasmiEngine({String? key})
      : _key = key ?? const String.fromEnvironment('QURANLAB_KEY');

  final String _key;
  TajweedClient? _client;
  TajweedModel? _model;
  TajweedSession? _session;

  bool get isConfigured => _key.trim().isNotEmpty;
  bool get isReady => _model != null;

  Future<void> initialize({TasmiDownloadProgress? onProgress}) async {
    if (!isConfigured) {
      throw StateError(
        'مفتاح Quran Lab غير مضبوط. أضف QURANLAB_KEY إلى إعدادات البناء الخاصة '
        'بك، ولا تضعه في ملفات Git أو داخل الشيفرة.',
      );
    }
    if (_model != null) return;

    _client ??= await TajweedClient.create(_key.trim());
    _model = await _client!.model(
      onProgress: onProgress == null
          ? null
          : (received, total) => onProgress(received, total),
    );
  }

  /// Starts a native SDK microphone take and returns its incremental output.
  ///
  /// The decoded text is only what the model heard. It is not compared against
  /// Quran text and is not interpreted as a Tajweed verdict.
  Future<Stream<String>> listen() async {
    final model = _model;
    if (model == null) {
      throw StateError('يجب تجهيز محرك التسميع أولاً.');
    }
    if (_session != null) {
      throw StateError('هناك جلسة تسميع مفتوحة بالفعل.');
    }

    final session = await model.listen(
      options: const TajweedSessionOptions(endOnSilenceMs: 1800),
    );
    _session = session;
    return session.chunks.map((chunk) => chunk.decoded.text);
  }

  /// Stops the current take and returns its final decoded output.
  Future<String> finish() async {
    final session = _session;
    if (session == null) return '';
    try {
      final heads = await session.finish();
      return heads.decoded().text;
    } finally {
      _session = null;
    }
  }

  Future<void> cancel() async {
    final session = _session;
    _session = null;
    if (session == null) return;
    try {
      await session.cancel();
    } on TajweedError {
      // The SDK may already have ended the take (silence/background).
    }
  }

  Future<void> close() async {
    await cancel();
    final client = _client;
    _client = null;
    _model = null;
    if (client != null) await client.close();
  }
}
