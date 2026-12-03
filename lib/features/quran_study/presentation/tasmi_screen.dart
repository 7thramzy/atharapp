import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

String _tasmiText(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class TasmiScreen extends ConsumerStatefulWidget {
  const TasmiScreen({
    required this.surahNumber,
    required this.initialAyah,
    required this.surahName,
    super.key,
  });

  final int surahNumber;
  final int initialAyah;
  final String surahName;

  @override
  ConsumerState<TasmiScreen> createState() => _TasmiScreenState();
}

class _TasmiScreenState extends ConsumerState<TasmiScreen> {
  final TasmiEngine _engine = TasmiEngine();
  StreamSubscription<String>? _recognitionSubscription;
  List<Map<String, Object?>> _ayahs = const [];
  int? _startAyah;
  int? _endAyah;
  bool _loadingAyahs = true;
  bool _preparing = false;
  bool _ready = false;
  bool _recording = false;
  bool _recognizing = false;
  bool _showTargetText = false;
  double? _downloadProgress;
  String? _error;
  String _heardText = '';

  @override
  void initState() {
    super.initState();
    unawaited(_loadAyahs());
  }

  @override
  void dispose() {
    unawaited(_recognitionSubscription?.cancel());
    unawaited(_engine.close());
    super.dispose();
  }

  Future<void> _loadAyahs() async {
    try {
      final rows = await ref
          .read(athaarFeatureStoreProvider)
          .getSurahAyahs(widget.surahNumber);
      if (!mounted) return;
      if (rows.isEmpty) {
        setState(() {
          _error = 'لا توجد آيات محلية لهذه السورة.';
          _loadingAyahs = false;
        });
        return;
      }
      final first = widget.initialAyah.clamp(1, rows.length);
      setState(() {
        _ayahs = rows;
        _startAyah = first;
        _endAyah = first;
        _loadingAyahs = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loadingAyahs = false;
        });
      }
    }
  }

  String get _expectedText {
    if (_startAyah == null || _endAyah == null) return '';
    return _ayahs
        .where((row) {
          final number = row['number'] as int;
          return number >= _startAyah! && number <= _endAyah!;
        })
        .map((row) => row['text'] as String)
        .join(' ');
  }

  Future<void> _prepareEngine() async {
    if (_preparing || _ready || !_engine.isConfigured) return;
    setState(() {
      _preparing = true;
      _error = null;
      _downloadProgress = null;
    });
    try {
      await _engine.initialize(
        onProgress: (received, total) {
          if (!mounted || total <= 0) return;
          setState(() => _downloadProgress = received / total);
        },
      );
      if (mounted) setState(() => _ready = true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _startRecitation() async {
    if (!_ready || _recording || _recognizing) return;
    setState(() {
      _recording = true;
      _heardText = '';
      _error = null;
      _showTargetText = false;
    });

    try {
      final stream = await _engine.listen();
      if (!mounted) {
        await _engine.cancel();
        return;
      }
      _recognitionSubscription = stream.listen(
        (text) {
          if (mounted) setState(() => _heardText = text);
        },
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _recording = false;
              _error = error.toString();
            });
          }
          unawaited(_engine.cancel());
        },
        onDone: () {
          if (mounted && _recording) {
            unawaited(_finishRecitation());
          }
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _recording = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _finishRecitation() async {
    if (!_recording || _recognizing) return;
    setState(() {
      _recording = false;
      _recognizing = true;
      _error = null;
    });
    try {
      final finalText = await _engine.finish();
      if (mounted) setState(() => _heardText = finalText);

      // Empty/silence-only takes must not award activity points.
      if (finalText.trim().isEmpty) {
        throw StateError('لم يتم التقاط تلاوة واضحة؛ لم تُسجّل الجلسة كنشاط.');
      }

      // Do not award tasmi points or mark memorization from sound tokens.
      // The SDK does not currently provide a verified Hafs transcript/alignment.
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      await _recognitionSubscription?.cancel();
      _recognitionSubscription = null;
      if (mounted) setState(() => _recognizing = false);
    }
  }

  Future<void> _cancelRecitation() async {
    if (!_recording) return;
    setState(() {
      _recording = false;
      _recognizing = true;
    });
    try {
      await _engine.cancel();
      await _recognitionSubscription?.cancel();
      _recognitionSubscription = null;
      if (mounted) setState(() => _heardText = '');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _recognizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingAyahs) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            _tasmiText(context, 'التسميع التلقائي', 'Automatic tasmee'),
          ),
        ),
        body: const AthaarLoadingState(),
      );
    }

    final count = _ayahs.length;
    final canSelect = !_recording && !_recognizing;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _tasmiText(context, 'التسميع التلقائي', 'Automatic tasmee'),
        ),
      ),
      body: AthaarPageBody(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${widget.surahName} · ${widget.surahNumber}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _tasmiText(
                        context,
                        'حدّد الآيات التي ستسمّعها من حفظك.',
                        'Choose the ayahs you will recite from memory.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _startAyah,
                      decoration: InputDecoration(
                        labelText: _tasmiText(context, 'من الآية', 'From ayah'),
                      ),
                      items: List.generate(
                        count,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text('${index + 1}'),
                        ),
                      ),
                      onChanged: !canSelect
                          ? null
                          : (value) => setState(() {
                              _startAyah = value;
                              if (value != null &&
                                  (_endAyah == null || _endAyah! < value)) {
                                _endAyah = value;
                              }
                            }),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: _endAyah,
                      decoration: InputDecoration(
                        labelText: _tasmiText(context, 'إلى الآية', 'To ayah'),
                      ),
                      items: List.generate(count - (_startAyah ?? 1) + 1, (
                        index,
                      ) {
                        final value = (_startAyah ?? 1) + index;
                        return DropdownMenuItem(
                          value: value,
                          child: Text('$value'),
                        );
                      }),
                      onChanged: !canSelect
                          ? null
                          : (value) => setState(() => _endAyah = value),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: !canSelect
                          ? null
                          : () => setState(
                              () => _showTargetText = !_showTargetText,
                            ),
                      icon: Icon(
                        _showTargetText
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      label: Text(
                        _showTargetText
                            ? _tasmiText(context, 'إخفاء النص', 'Hide passage')
                            : _tasmiText(
                                context,
                                'إظهار النص للمراجعة',
                                'Reveal passage for review',
                              ),
                      ),
                    ),
                    if (_showTargetText)
                      Text(
                        _expectedText,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(height: 2),
                      )
                    else
                      Text(
                        _tasmiText(
                          context,
                          'النص مخفي حتى تتمكن من التسميع من حفظك.',
                          'The passage is hidden so you can recite from memory.',
                        ),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _tasmiText(
                        context,
                        'محرك TajweedFormer V4',
                        'TajweedFormer V4 engine',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      !_engine.isConfigured
                          ? _tasmiText(
                              context,
                              'يلزم إعداد مفتاح Quran Lab في إعدادات البناء لتفعيل المحرك.',
                              'Configure the Quran Lab app key in build settings to enable the engine.',
                            )
                          : _ready
                          ? _tasmiText(
                              context,
                              'تم تجهيز النموذج. يعمل على الجهاز دون اتصال بعد التنزيل الأول، وقد يحتاج الاتصال لتجديد الترخيص.',
                              'Model ready. It runs on-device offline after the first download; a connection may be needed to refresh its lease.',
                            )
                          : _tasmiText(
                              context,
                              'التنزيل الأول يحتاج اتصالاً بالإنترنت: نحو 56.5 ميغابايت (قرابة 73.8 ميغابايت على الجهاز).',
                              'First download requires internet: about 56.5 MB (around 73.8 MB on disk).',
                            ),
                    ),
                    if (_preparing) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: _downloadProgress),
                    ],
                    if (_engine.isConfigured) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _preparing || _ready ? null : _prepareEngine,
                        icon: const Icon(Icons.download_for_offline_outlined),
                        label: Text(
                          _preparing
                              ? _tasmiText(
                                  context,
                                  'جارٍ تجهيز المحرك…',
                                  'Preparing engine…',
                                )
                              : _ready
                              ? _tasmiText(
                                  context,
                                  'المحرك جاهز',
                                  'Engine ready',
                                )
                              : _tasmiText(
                                  context,
                                  'تنزيل وتجهيز المحرك',
                                  'Download and prepare engine',
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: !_ready || _recognizing || _startAyah == null
                  ? null
                  : (_recording ? _finishRecitation : _startRecitation),
              icon: Icon(_recording ? Icons.stop_circle : Icons.mic),
              label: Text(
                _recording
                    ? _tasmiText(context, 'إيقاف التسميع', 'Stop recitation')
                    : _recognizing
                    ? _tasmiText(
                        context,
                        'جارٍ إنهاء الجلسة…',
                        'Finishing session…',
                      )
                    : _tasmiText(context, 'ابدأ التسميع', 'Start recitation'),
              ),
            ),
            if (_recording) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _cancelRecitation,
                icon: const Icon(Icons.close),
                label: Text(
                  _tasmiText(context, 'إلغاء الجلسة', 'Cancel session'),
                ),
              ),
            ],
            if (_recognizing) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_heardText.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _tasmiText(
                          context,
                          'الرموز الصوتية التي تعرّف عليها المحرك',
                          'Sound tokens recognized by the engine',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _heardText,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(height: 1.8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_error!),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              _tasmiText(
                context,
                'يعرض أثَر الرموز الصوتية كما أعادها المحرك؛ وهي ليست كتابة المصحف ولا نصاً مضبوطاً للآية. لا يصدر التطبيق حكماً على صحة التلاوة أو التجويد ولا يقارن هذه الرموز بالآية في هذا الإصدار؛ لذلك لا تُحتسب نقاط ولا يُحدّث تقدم الحفظ بناءً عليها. قد يخطئ التعرف؛ راجع المصحف أو معلماً مؤهلاً. يعالج الصوت على الجهاز، ولا يُشارك إلا إذا وافقت صراحةً في نافذة Quran Lab. تُرسل إحصاءات استخدام وأخطاء مجهولة إلى Quran Lab.',
                'Athaar displays only the sound tokens returned by the engine; they are not Mushaf text or a normalized ayah transcript. The app does not judge recitation or tajweed and does not compare these tokens with the ayah in this release; therefore no points are awarded and memorization progress is not updated from them. Recognition can be wrong; verify with the Mushaf or a qualified teacher. Audio is processed on-device and is shared only if you explicitly consent in Quran Lab’s sheet. Anonymous usage and error telemetry is sent to Quran Lab.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
