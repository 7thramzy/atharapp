import 'dart:async';
import 'dart:typed_data';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:athaar/features/quran_study/data/tasmi_matcher.dart';
import 'package:athaar/features/quran_study/data/tasmi_recording_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../data/tasmi_live_alignment.dart';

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
  AudioRecorder? _recorder;
  AudioRecorder get _audioRecorder => _recorder ??= AudioRecorder();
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
  bool _liveMode = true;
  StreamSubscription<Uint8List>? _liveSubscription;
  TasmiLiveAlignment? _liveAlignment;
  List<TasmiLiveWordState> _liveWords = const [];
  final List<double> _rollingSamples = [];
  int _samplesSinceDecode = 0;
  int _silenceSamples = 0;
  bool _utteranceOpen = false;
  bool _liveDecoding = false;
  bool _pendingFinalWindow = false;
  DateTime? _sessionStartedAt;
  bool _reviewPending = false;
  String? _reviewRating;
  final Set<int> _confirmedReviewCandidates = {};
  List<Map<String, Object?>> _reviewCandidates = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadAyahs());
  }

  @override
  void dispose() {
    final path = _recordingPath;
    unawaited(_disposeRecorder(path));
    super.dispose();
  }

  Future<void> _disposeRecorder(String? path) async {
    if (_recording) {
      try {
        await _audioRecorder.stop();
      } catch (_) {}
    }
    await _liveSubscription?.cancel();
    if (path != null) await _deleteRecording(path);
    await _engine.stopLiveRecognition();
    await _recorder?.dispose();
    _engine.close();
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
      if (!await _engine.isModelAvailable()) {
        if (mounted) await context.push<void>('/downloads');
        return;
      }
      await _engine.initialize();
      if (mounted) setState(() => _ready = true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _startLiveRecording() async {
    if (!_ready || _recording || _recognizing) return;
    try {
      if (!await _audioRecorder.hasPermission()) {
        throw StateError('يجب السماح باستخدام الميكروفون لبدء التسميع.');
      }
      if (!await _audioRecorder.isEncoderSupported(AudioEncoder.pcm16bits)) {
        throw UnsupportedError('تدفق PCM16 غير مدعوم على هذا الجهاز.');
      }
      await _engine.startLiveRecognition();
      final stream = await _audioRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
        ),
      );
      _rollingSamples.clear();
      _sessionStartedAt = DateTime.now().toUtc();
      _samplesSinceDecode = 0;
      _silenceSamples = 0;
      _utteranceOpen = false;
      _liveDecoding = false;
      _pendingFinalWindow = false;
      _liveAlignment = TasmiLiveAlignment(expectedText: _expectedText);
      if (!mounted) {
        await _audioRecorder.stop();
        return;
      }
      setState(() {
        _recording = true;
        _reviewPending = false;
        _reviewRating = null;
        _reviewCandidates = const [];
        _confirmedReviewCandidates.clear();
        _transcript = null;
        _comparison = null;
        _liveWords = const [];
        _showTargetText = false;
        _error = null;
      });
      _liveSubscription = stream.listen(
        _onLivePcm,
        onError: (Object error) {
          if (mounted) setState(() => _error = error.toString());
          unawaited(_stopLiveRecording());
        },
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
      await _engine.stopLiveRecognition();
    }
  }

  void _onLivePcm(Uint8List bytes) {
    if (!_recording || bytes.length < 2) return;
    final data = ByteData.sublistView(bytes);
    var energy = 0.0;
    final count = bytes.length ~/ 2;
    final samples = List<double>.filled(count, 0);
    for (var i = 0; i < count; i++) {
      final sample = data.getInt16(i * 2, Endian.little) / 32768.0;
      samples[i] = sample;
      energy += sample.abs();
    }
    final averageEnergy = energy / count;
    final speech = averageEnergy >= 0.012;
    _rollingSamples.addAll(samples);
    _samplesSinceDecode += count;
    if (speech) {
      _utteranceOpen = true;
      _silenceSamples = 0;
    } else if (_utteranceOpen) {
      _silenceSamples += count;
    }

    const maxWindowSamples = 80000; // 5 seconds at 16 kHz.
    if (_rollingSamples.length > maxWindowSamples) {
      _rollingSamples.removeRange(0, _rollingSamples.length - maxWindowSamples);
    }

    if (_utteranceOpen &&
        _rollingSamples.length >= 64000 &&
        _samplesSinceDecode >= 32000) {
      unawaited(_decodeLiveWindow(utteranceFinal: false));
    }

    if (_utteranceOpen && _silenceSamples >= 9600) {
      _utteranceOpen = false;
      if (_rollingSamples.length >= 8000) {
        unawaited(_decodeLiveWindow(utteranceFinal: true));
      }
      _silenceSamples = 0;
    }
  }

  Future<void> _decodeLiveWindow({required bool utteranceFinal}) async {
    if (_liveDecoding) {
      if (utteranceFinal) _pendingFinalWindow = true;
      return;
    }
    if (_rollingSamples.isEmpty || !_recording) return;
    _liveDecoding = true;
    _samplesSinceDecode = 0;
    final window = Float32List.fromList(_rollingSamples);
    try {
      final transcript = await _engine.transcribeLiveWindow(window);
      if (!mounted || transcript.isEmpty) return;
      final words = _liveAlignment?.update(
        transcript,
        utteranceFinal: utteranceFinal,
      );
      if (words != null) {
        setState(() => _liveWords = words);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _liveDecoding = false;
      if (_recording && _pendingFinalWindow) {
        _pendingFinalWindow = false;
        unawaited(_decodeLiveWindow(utteranceFinal: true));
      } else if (_recording &&
          _utteranceOpen &&
          _samplesSinceDecode >= 32000 &&
          _rollingSamples.length >= 64000) {
        unawaited(_decodeLiveWindow(utteranceFinal: false));
      }
    }
  }

  int _ayahForExpectedOrdinal(int ordinal) {
    var offset = 0;
    for (final row in _ayahs) {
      final number = row['number'] as int;
      if (number < (_startAyah ?? 1) || number > (_endAyah ?? number)) continue;
      final text = (row['text'] as String).trim();
      final wordCount = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
      if (ordinal < offset + wordCount) return number;
      offset += wordCount;
    }
    return _startAyah ?? 1;
  }

  Future<void> _stopLiveRecording() async {
    if (!_recording) return;
    setState(() {
      _recording = false;
      _recognizing = true;
      _error = null;
    });
    try {
      await _audioRecorder.stop();
      await _liveSubscription?.cancel();
      _liveSubscription = null;
      if (_rollingSamples.length >= 8000) {
        final transcript = await _engine.transcribeLiveWindow(
          Float32List.fromList(_rollingSamples),
        );
        if (transcript.isNotEmpty && mounted) {
          final words = _liveAlignment?.update(
            transcript,
            utteranceFinal: true,
          );
          if (words != null) {
            setState(() {
              _liveWords = words;
              _transcript = transcript;
              var expectedOrdinal = 0;
              final candidates = <Map<String, Object?>>[];
              for (final word in words) {
                final ordinal = expectedOrdinal;
                if (word.expected.isNotEmpty) expectedOrdinal++;
                if (word.status != TasmiLiveWordStatus.mismatch) continue;
                candidates.add({
                  'expected_text': word.expected,
                  'recognized_text': word.recognized ?? '',
                  'mistake_kind': word.expected.isEmpty
                      ? 'extra'
                      : word.recognized == null
                      ? 'missing'
                      : 'substituted',
                  'ayah_number': _ayahForExpectedOrdinal(
                    word.expected.isEmpty && ordinal > 0
                        ? ordinal - 1
                        : ordinal,
                  ),
                });
              }
              _reviewCandidates = candidates;
              _confirmedReviewCandidates.clear();
              _reviewPending = true;
            });
          }
        }
      }
      if (mounted && !_reviewPending) {
        setState(() {
          _reviewCandidates = const [];
          _confirmedReviewCandidates.clear();
          _reviewPending = true;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      await _engine.stopLiveRecognition();
      _rollingSamples.clear();
      if (mounted) {
        setState(() {
          _recognizing = false;
          _liveDecoding = false;
        });
      }
    }
  }

  Future<void> _saveRecitationReview() async {
    if (!_reviewPending ||
        _reviewRating == null ||
        _startAyah == null ||
        _endAyah == null) {
      return;
    }
    setState(() {
      _recognizing = true;
      _error = null;
    });
    try {
      final confirmed = _confirmedReviewCandidates
          .where((index) => index >= 0 && index < _reviewCandidates.length)
          .map((index) => _reviewCandidates[index])
          .toList(growable: false);
      final transcript =
          _transcript ??
          _liveWords
              .map((word) => word.recognized)
              .whereType<String>()
              .join(' ');
      final sessionId = 'recitation-${DateTime.now().microsecondsSinceEpoch}';
      await ref
          .read(athaarFeatureStoreProvider)
          .saveRecitationReview(
            sessionId: sessionId,
            surah: widget.surahNumber,
            startAyah: _startAyah!,
            endAyah: _endAyah!,
            transcript: transcript,
            rating: _reviewRating!,
            startedAt: _sessionStartedAt ?? DateTime.now().toUtc(),
            confirmedMistakes: confirmed,
          );
      if (!mounted) return;
      setState(() {
        _reviewPending = false;
        _confirmedReviewCandidates.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tasmiText(
              context,
              'حُفظت الجلسة والأخطاء التي أكّدتها، وأُضيفت المراجعات وفق تقييمك.',
              'Session and confirmed mistakes saved; reviews scheduled from your rating.',
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _recognizing = false);
    }
  }

  Widget _reviewCard() {
    if (!_reviewPending) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tasmiText(
                context,
                'راجع الاختلافات المرشحة',
                'Review candidate differences',
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              _tasmiText(
                context,
                'التعرّف الآلي قد يخطئ. لا يُحفظ أي خطأ إلا بعد تحديده هنا.',
                'Automatic recognition can be wrong. Nothing is saved as a mistake unless you confirm it here.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_reviewCandidates.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  _tasmiText(
                    context,
                    'لم تظهر اختلافات مرشحة في هذا النطاق.',
                    'No candidate differences were detected in this passage.',
                  ),
                ),
              )
            else
              ..._reviewCandidates.asMap().entries.map((entry) {
                final index = entry.key;
                final candidate = entry.value;
                final expected = candidate['expected_text'] as String? ?? '';
                final recognized =
                    candidate['recognized_text'] as String? ?? '';
                final label = expected.isEmpty
                    ? 'كلمة زائدة: $recognized'
                    : recognized.isEmpty
                    ? 'لم يتعرّف على: $expected'
                    : '$expected ← $recognized';
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _confirmedReviewCandidates.contains(index),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _confirmedReviewCandidates.add(index);
                    } else {
                      _confirmedReviewCandidates.remove(index);
                    }
                  }),
                  title: Text(label, textDirection: TextDirection.rtl),
                  subtitle: Text(
                    _tasmiText(
                      context,
                      'تأكيد الخطأ لإضافته إلى سجلك',
                      'Confirm to add this to your mistake history',
                    ),
                  ),
                );
              }),
            const Divider(),
            Text(
              _tasmiText(
                context,
                'كيف وجدت المراجعة؟',
                'How did this review feel?',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  [
                        ('forgot', 'لم أتذكر', 'Forgot'),
                        ('hard', 'صعب', 'Hard'),
                        ('good', 'جيد', 'Good'),
                        ('easy', 'سهل', 'Easy'),
                      ]
                      .map(
                        (option) => ChoiceChip(
                          label: Text(
                            _tasmiText(context, option.$2, option.$3),
                          ),
                          selected: _reviewRating == option.$1,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _reviewRating = option.$1);
                            }
                          },
                        ),
                      )
                      .toList(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _recognizing || _reviewRating == null
                  ? null
                  : _saveRecitationReview,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _tasmiText(
                  context,
                  'حفظ الجلسة وجدولة المراجعة',
                  'Save session and schedule review',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _liveWordColor(TasmiLiveWordStatus status) => switch (status) {
    TasmiLiveWordStatus.confirmed => Colors.green.shade700,
    TasmiLiveWordStatus.current => const Color(0xFF2F6FA8),
    TasmiLiveWordStatus.provisional => Colors.amber.shade800,
    TasmiLiveWordStatus.pending => Theme.of(context).colorScheme.outline,
    TasmiLiveWordStatus.mismatch => Colors.amber.shade800,
  };

  Widget _liveWordsCard() {
    if (_liveWords.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tasmiText(context, 'متابعة الكلمات الحية', 'Live word tracking'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              textDirection: TextDirection.rtl,
              spacing: 6,
              runSpacing: 8,
              children: _liveWords.map((word) {
                final label = word.expected.isEmpty
                    ? '${word.recognized ?? ''} · زائدة'
                    : word.status == TasmiLiveWordStatus.mismatch &&
                          word.recognized != null
                    ? '${word.expected} ← ${word.recognized}'
                    : word.expected;
                return Chip(
                  label: Text(label),
                  backgroundColor: _liveWordColor(word.status)
                      .withValues(alpha: 0.14),
                  side: BorderSide(
                    color: _liveWordColor(word.status).withValues(alpha: 0.45),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Text(
              _tasmiText(
                context,
                'أخضر: مطابقة مستقرة · أزرق: الكلمة الحالية · كهرماني: اختلاف مرشح يحتاج تأكيدك · رمادي: لم تُقرأ بعد.',
                'Green: stable match · Blue: current · Amber: candidate difference awaiting your confirmation · Grey: not reached.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startRecording() async {
    if (!_ready || _recording || _recognizing) return;
    String? pendingPath;
    var recorderStarted = false;
    try {
      if (!await _audioRecorder.hasPermission()) {
        throw StateError('يجب السماح باستخدام الميكروفون لبدء التسميع.');
      }
      pendingPath = await createTasmiRecordingPath();
      if (!await _audioRecorder.isEncoderSupported(AudioEncoder.wav)) {
        throw UnsupportedError('تسجيل WAV غير مدعوم على هذا الجهاز.');
      }
      _sessionStartedAt = DateTime.now().toUtc();
      await _audioRecorder.start(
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
        await _audioRecorder.stop();
        await _deleteRecording(pendingPath);
        return;
      }
      setState(() {
        _recordingPath = pendingPath;
        _recording = true;
        _reviewPending = false;
        _reviewRating = null;
        _reviewCandidates = const [];
        _confirmedReviewCandidates.clear();
        _transcript = null;
        _comparison = null;
        _showTargetText = false;
        _error = null;
      });
      pendingPath = null;
    } catch (error) {
      if (recorderStarted) {
        try {
          await _audioRecorder.stop();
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
      await _audioRecorder.stop();
      final text = await _engine.transcribeWav(path);
      final comparison = TasmiMatcher.compare(
        expectedText: _expectedText,
        recognizedText: text,
      );
      if (mounted) {
        setState(() {
          _transcript = text;
          _comparison = comparison;
          var expectedOrdinal = 0;
          final candidates = <Map<String, Object?>>[];
          for (final word in comparison.words) {
            final ordinal = expectedOrdinal;
            if (word.expected.isNotEmpty) expectedOrdinal++;
            if (word.kind == TasmiWordMatchKind.matched) continue;
            candidates.add({
              'expected_text': word.expected,
              'recognized_text': word.recognized ?? '',
              'mistake_kind': switch (word.kind) {
                TasmiWordMatchKind.substituted => 'substituted',
                TasmiWordMatchKind.missing => 'missing',
                TasmiWordMatchKind.extra => 'extra',
                TasmiWordMatchKind.matched => 'missing',
              },
              'ayah_number': _ayahForExpectedOrdinal(
                word.expected.isEmpty && ordinal > 0 ? ordinal - 1 : ordinal,
              ),
            });
          }
          _reviewCandidates = candidates;
          _confirmedReviewCandidates.clear();
          _reviewPending = true;
          _showTargetText = false;
          _recordingPath = null;
        });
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
    TasmiWordMatchKind.missing => Colors.amber.shade800,
    TasmiWordMatchKind.extra => Colors.amber.shade800,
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
                              'يُدار تنزيل المحرك وحذفه من مركز التنزيلات فقط.',
                              'Model installation and removal are managed only in Downloads.',
                            ),
                    ),
                    if (_preparing) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: _downloadProgress),
                    ],
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _preparing || _ready ? null : _prepareEngine,
                      icon: const Icon(Icons.open_in_new_rounded),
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
                                'فتح مركز التنزيلات',
                                'Open Downloads',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(
                    _tasmiText(context, 'التسميع الحي', 'Live Tasmi'),
                  ),
                  selected: _liveMode,
                  onSelected: _recording || _recognizing
                      ? null
                      : (_) => setState(() => _liveMode = true),
                ),
                ChoiceChip(
                  label: Text(
                    _tasmiText(
                      context,
                      'التسجيل ثم التحليل',
                      'Record then analyze',
                    ),
                  ),
                  selected: !_liveMode,
                  onSelected: _recording || _recognizing
                      ? null
                      : (_) => setState(() => _liveMode = false),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: !_ready || _recognizing
                  ? null
                  : _recording
                  ? (_liveMode ? _stopLiveRecording : _stopAndAnalyze)
                  : (_liveMode ? _startLiveRecording : _startRecording),
              icon: Icon(_recording ? Icons.stop_circle : Icons.mic),
              label: Text(
                _recording
                    ? _tasmiText(
                        context,
                        _liveMode
                            ? 'إنهاء التسميع الحي'
                            : 'إنهاء التسميع ومراجعته',
                        _liveMode ? 'Stop live tracking' : 'Stop and review',
                      )
                    : _recognizing
                    ? _tasmiText(
                        context,
                        'جارٍ تحليل التلاوة…',
                        'Analyzing recitation…',
                      )
                    : _tasmiText(
                        context,
                        _liveMode ? 'ابدأ التسميع الحي' : 'ابدأ التسجيل',
                        _liveMode ? 'Start live recitation' : 'Start recording',
                      ),
              ),
            ),
            if (_liveMode && _liveWords.isNotEmpty) ...[
              const SizedBox(height: 12),
              _liveWordsCard(),
            ],
            if (_reviewPending) ...[const SizedBox(height: 12), _reviewCard()],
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
                'هذه مطابقة نصية تقريبية فقط، وليست تقييماً للتجويد أو المخارج أو حكماً على صحة التلاوة. قد يخطئ التعرف؛ راجع المصحف أو معلماً مؤهلاً. الصوت يعالج محلياً في الذاكرة ولا يُحفظ افتراضياً.',
                'This is approximate text matching only, not a tajweed, pronunciation, or religious correctness assessment. Recognition can be wrong; verify with the Mushaf or a qualified teacher. Live audio is processed locally in memory and is not saved by default.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
