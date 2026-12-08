import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:athaar/features/quran_study/data/tasmi_matcher.dart';
import 'package:athaar/features/quran_study/data/tasmi_recording_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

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
  final AudioRecorder _recorder = AudioRecorder();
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
  String? _recordingPath;
  String? _transcript;
  TasmiComparison? _comparison;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAyahs());
  }

  @override
  void dispose() {
    final path = _recordingPath;
    unawaited(_disposeRecorder(path));
    _engine.close();
    super.dispose();
  }

  Future<void> _disposeRecorder(String? path) async {
    if (_recording) {
      try {
        await _recorder.stop();
      } catch (_) {}
    }
    if (path != null) await _deleteRecording(path);
    await _recorder.dispose();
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
          final n = row['number'] as int;
          return n >= _startAyah! && n <= _endAyah!;
        })
        .map((row) => row['text'] as String)
        .join(' ');
  }

  Future<void> _prepareEngine() async {
    if (_preparing || _ready) return;
    setState(() {
      _preparing = true;
      _error = null;
      _downloadProgress = null;
    });
    try {
      await _engine.initialize(
        onProgress: (received, total) {
          if (!mounted || total == null || total <= 0) return;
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

  Future<void> _startRecording() async {
    if (!_ready || _recording || _recognizing) return;
    String? pendingPath;
    var recorderStarted = false;
    try {
      if (!await _recorder.hasPermission()) {
        throw StateError('يجب السماح باستخدام الميكروفون لبدء التسميع.');
      }
      pendingPath = await createTasmiRecordingPath();
      if (!await _recorder.isEncoderSupported(AudioEncoder.wav)) {
        throw UnsupportedError('تسجيل WAV غير مدعوم على هذا الجهاز.');
      }
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
        ),
        path: pendingPath,
      );
      recorderStarted = true;
      if (!mounted) {
        await _recorder.stop();
        await _deleteRecording(pendingPath);
        return;
      }
      setState(() {
        _recordingPath = pendingPath;
        _recording = true;
        _transcript = null;
        _comparison = null;
        _showTargetText = false;
        _error = null;
      });
      pendingPath = null;
    } catch (error) {
      if (recorderStarted) {
        try {
          await _recorder.stop();
        } catch (_) {}
      }
      if (pendingPath != null) await _deleteRecording(pendingPath);
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _stopAndAnalyze() async {
    final path = _recordingPath;
    if (!_recording || path == null) return;
    setState(() {
      _recording = false;
      _recognizing = true;
      _error = null;
    });
    try {
      await _recorder.stop();
      final text = await _engine.transcribeWav(path);
      final comparison = TasmiMatcher.compare(
        expectedText: _expectedText,
        recognizedText: text,
      );
      if (mounted) {
        setState(() {
          _transcript = text;
          _comparison = comparison;
          _showTargetText = false;
          _recordingPath = null;
        });
      }
      if (mounted) {
        try {
          await ref
              .read(athaarFeatureStoreProvider)
              .recordTasmiSession(
                surah: widget.surahNumber,
                startAyah: _startAyah!,
                endAyah: _endAyah!,
              );
        } catch (error) {
          if (mounted) {
            setState(() => _error = 'تعذر تسجيل نشاط جلسة التسميع: $error');
          }
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      await _deleteRecording(path);
      if (mounted) setState(() => _recognizing = false);
    }
  }

  Future<void> _deleteRecording(String path) => deleteTasmiRecording(path);

  Color _color(TasmiWordMatchKind kind) => switch (kind) {
    TasmiWordMatchKind.matched => Colors.green.shade700,
    TasmiWordMatchKind.substituted => Colors.orange.shade800,
    TasmiWordMatchKind.missing => Theme.of(context).colorScheme.error,
    TasmiWordMatchKind.extra => Colors.blue.shade700,
  };

  Widget _comparisonCard() {
    final result = _comparison;
    if (result == null) return const SizedBox.shrink();
    final uncertain =
        result.similarity < 0.60 || result.recognizedWordCount < 3;
    final matched = result.words
        .where((w) => w.kind == TasmiWordMatchKind.matched)
        .length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tasmiText(
                context,
                'المطابقة النصية التقديرية',
                'Estimated text match',
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              _tasmiText(
                context,
                'تُسجل الجلسة كنشاط تدريبي فقط؛ لا تمثل حكماً على صحة التلاوة.',
                'This records a practice session only; it is not a correctness verdict.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              uncertain
                  ? _tasmiText(
                      context,
                      'غير متأكد — أعد التسجيل.',
                      'Uncertain — please record again.',
                    )
                  : '${(result.similarity * 100).round()}%',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text(
              _tasmiText(
                context,
                'متطابق: $matched · استبدال: ${result.substitutions} · سقط: ${result.omissions} · زائد: ${result.additions}',
                'Matched: $matched · Substitutions: ${result.substitutions} · Omissions: ${result.omissions} · Extra: ${result.additions}',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              textDirection: TextDirection.rtl,
              spacing: 5,
              runSpacing: 6,
              children: result.words.map((word) {
                final label = switch (word.kind) {
                  TasmiWordMatchKind.matched => word.expected,
                  TasmiWordMatchKind.substituted =>
                    '${word.expected} ← ${word.recognized}',
                  TasmiWordMatchKind.missing => '${word.expected} · سقطت',
                  TasmiWordMatchKind.extra => '${word.recognized} · زائدة',
                };
                return Chip(
                  label: Text(label),
                  backgroundColor: _color(word.kind).withValues(alpha: 0.10),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingAyahs) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AthaarBackButton(),
          title: Text(
            _tasmiText(context, 'التسميع التلقائي', 'Automatic tasmee'),
          ),
        ),
        body: const AthaarLoadingState(),
      );
    }
    final count = _ayahs.length;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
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
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text('${i + 1}'),
                        ),
                      ),
                      onChanged: _recording || _recognizing
                          ? null
                          : (v) => setState(() {
                              _startAyah = v;
                              if (v != null &&
                                  (_endAyah == null || _endAyah! < v)) {
                                _endAyah = v;
                              }
                              _comparison = null;
                            }),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: _endAyah,
                      decoration: InputDecoration(
                        labelText: _tasmiText(context, 'إلى الآية', 'To ayah'),
                      ),
                      items: List.generate(
                        count - (_startAyah ?? 1) + 1,
                        (i) => DropdownMenuItem(
                          value: (_startAyah ?? 1) + i,
                          child: Text('${(_startAyah ?? 1) + i}'),
                        ),
                      ),
                      onChanged: _recording || _recognizing
                          ? null
                          : (v) => setState(() {
                              _endAyah = v;
                              _comparison = null;
                            }),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _showTargetText = !_showTargetText),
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
                        'محرك التعرف المحلي',
                        'On-device recognition engine',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _ready
                          ? _tasmiText(
                              context,
                              'المحرك جاهز ويعمل دون إنترنت.',
                              'Engine ready; works offline.',
                            )
                          : _tasmiText(
                              context,
                              'تنزيل أولي لمرة واحدة (نحو 36 ميغابايت)؛ يُحفظ على الجهاز ويعمل لاحقاً دون إنترنت.',
                              'One-time model download (about 36 MB); saved on device for offline use.',
                            ),
                    ),
                    if (_preparing) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: _downloadProgress),
                    ],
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
                            ? _tasmiText(context, 'المحرك جاهز', 'Engine ready')
                            : _tasmiText(
                                context,
                                'تنزيل المحرك وحفظه',
                                'Download and save engine',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: !_ready || _recognizing
                  ? null
                  : (_recording ? _stopAndAnalyze : _startRecording),
              icon: Icon(_recording ? Icons.stop_circle : Icons.mic),
              label: Text(
                _recording
                    ? _tasmiText(
                        context,
                        'إنهاء التسميع ومراجعته',
                        'Stop and review',
                      )
                    : _recognizing
                    ? _tasmiText(
                        context,
                        'جارٍ تحليل التلاوة…',
                        'Analyzing recitation…',
                      )
                    : _tasmiText(context, 'ابدأ التسميع', 'Start recitation'),
              ),
            ),
            if (_recognizing) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_transcript != null) ...[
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
                          'النص الذي تعرّف عليه المحرك',
                          'Recognized transcript',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _transcript!,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(height: 1.8),
                      ),
                    ],
                  ),
                ),
              ),
              _comparisonCard(),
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
                'هذه مطابقة نصية تقريبية فقط، وليست تقييماً للتجويد أو المخارج أو حكماً على صحة التلاوة. قد يخطئ التعرف؛ راجع المصحف أو معلماً مؤهلاً. التسجيل يعالج محلياً ويحذف بعد التحليل.',
                'This is approximate text matching only, not a tajweed, pronunciation, or religious correctness assessment. Recognition can be wrong; verify with the Mushaf or a qualified teacher. Audio is processed locally and deleted after analysis.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
