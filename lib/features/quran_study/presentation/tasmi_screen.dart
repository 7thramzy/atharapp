import 'dart:async';
import 'dart:typed_data';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:athaar/features/quran_study/data/tasmi_matcher.dart';
import 'package:athaar/features/quran_study/data/tasmi_recording_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../data/tasmi_live_alignment.dart';
import '../data/tasmi_quiz.dart';
import '../data/tasmi_session_machine.dart';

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

class _TasmiScreenState extends ConsumerState<TasmiScreen>
    with WidgetsBindingObserver {
  final TasmiEngine _engine = TasmiEngine();
  final TasmiSessionMachine _sessionMachine = TasmiSessionMachine();
  final TextEditingController _quizAnswerController = TextEditingController();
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
  Timer? _sessionTimer;
  int _elapsedSeconds = 0;
  List<double> _waveformLevels = List<double>.filled(24, 0.08);
  bool _showTargetText = false;
  bool _quizMode = false;
  bool? _quizCorrect;
  bool _hintNextWord = false;
  int _revealedWordCount = 0;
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
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAyahs());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _quizAnswerController.dispose();
    _sessionTimer?.cancel();
    final path = _recordingPath;
    unawaited(_disposeRecorder(path));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_releaseAudioForLifecycle());
    }
  }

  Future<void> _releaseAudioForLifecycle() async {
    _recording = false;
    _stopSessionTimer();
    _sessionMachine.pause();
    final interruptedPath = _recordingPath;
    _recordingPath = null;
    await _liveSubscription?.cancel();
    _liveSubscription = null;
    try {
      await _recorder?.stop();
    } catch (_) {
      // The recorder may already have been stopped by the platform.
    }
    await _engine.stopLiveRecognition();
    if (interruptedPath != null) await _deleteRecording(interruptedPath);
    _rollingSamples.clear();
    _liveDecoding = false;
    _pendingFinalWindow = false;
    _utteranceOpen = false;
    if (mounted) {
      setState(() {
        _recognizing = false;
        _ready = false;
        _error = _tasmiText(
          context,
          'أُوقف الميكروفون عند انتقال التطبيق إلى الخلفية. جهّز المحرك مجدداً للمتابعة.',
          'Microphone stopped while the app was in the background. Prepare the engine again to continue.',
        );
      });
    }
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

  void _beginTasmiSession() {
    if (_sessionMachine.phase != TasmiSessionPhase.ready &&
        _sessionMachine.phase != TasmiSessionPhase.paused) {
      _sessionMachine.reset();
      _sessionMachine.prepare();
      _sessionMachine.ready();
    }
    _sessionMachine.start();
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
      _beginTasmiSession();
      _startSessionTimer();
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
        _hintNextWord = false;
        _revealedWordCount = 0;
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
    _waveformLevels = [
      ..._waveformLevels.skip(1),
      averageEnergy.clamp(0.06, 0.9).toDouble(),
    ];
    if (mounted) setState(() {});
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
        final revealed = words
            .takeWhile(
              (word) =>
                  word.status == TasmiLiveWordStatus.confirmed ||
                  word.status == TasmiLiveWordStatus.current,
            )
            .length;
        setState(() {
          _liveWords = words;
          _revealedWordCount = revealed;
          _hintNextWord = false;
        });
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
    _stopSessionTimer();
    _sessionMachine.review();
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
              _revealedWordCount = words
                  .takeWhile(
                    (word) =>
                        word.status == TasmiLiveWordStatus.confirmed ||
                        word.status == TasmiLiveWordStatus.current,
                  )
                  .length;
              _transcript = transcript;
              _comparison = TasmiMatcher.compare(
                expectedText: _expectedText,
                recognizedText: transcript,
              );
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
      _sessionMachine.complete();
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

  Future<void> _showSessionReport() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: 0.88,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _tasmiText(
                    sheetContext,
                    'تقرير جلسة التسميع',
                    'Recitation session report',
                  ),
                  style: Theme.of(sheetContext).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                _comparisonCard(),
                const SizedBox(height: 12),
                _reviewCard(),
              ],
            ),
          ),
        ),
      ),
    );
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

  Future<void> _openQuiz() async {
    if (_recording || _recognizing || _startAyah == null) return;
    setState(() {
      _quizMode = true;
      _quizCorrect = null;
      _quizAnswerController.clear();
    });
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
          ),
          child: SingleChildScrollView(child: _quizCard()),
        ),
      ),
    );
    if (mounted) setState(() => _quizMode = false);
  }

  Widget _quizCard() {
    if (!_quizMode || _startAyah == null) return const SizedBox.shrink();
    final row = _ayahs.cast<Map<String, Object?>>().firstWhere(
      (item) => item['number'] == _startAyah,
      orElse: () => <String, Object?>{},
    );
    final verse = row['text'] as String?;
    if (verse == null || verse.isEmpty) return const SizedBox.shrink();
    if (verse.trim().split(RegExp(r'\s+')).length < 2) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _tasmiText(
              context,
              'هذه الآية قصيرة جداً لهذا النوع من الأسئلة.',
              'This verse is too short for this question type.',
            ),
          ),
        ),
      );
    }
    final question = TasmiQuizQuestion.fromVerse(verse);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tasmiText(context, 'اختبر حفظك', 'Test your memorization'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              _tasmiText(context, 'أكمل الآية', 'Complete the verse'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary
                    .withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${question.prompt} ...',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontFamily: 'AmiriQuran', height: 1.9),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _quizAnswerController,
              textDirection: TextDirection.rtl,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: _tasmiText(
                  context,
                  'اكتب إكمال الآية هنا',
                  'Type the rest of the verse',
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _quizCorrect = null),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => setState(() {
                _quizCorrect = question.checkCompletion(
                  _quizAnswerController.text,
                );
              }),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(
                _tasmiText(context, 'تحقق من الإجابة', 'Check answer'),
              ),
            ),
            if (_quizCorrect != null)
              Text(
                _quizCorrect!
                    ? _tasmiText(
                        context,
                        'إجابة صحيحة، أحسنت.',
                        'Correct answer.',
                      )
                    : _tasmiText(
                        context,
                        'ليست مطابقة بعد. راجع النص وحاول مرة أخرى.',
                        'Not an exact match yet. Review and try again.',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _quizCorrect!
                      ? Colors.green.shade700
                      : Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              _tasmiText(
                context,
                'يمكنك الإجابة بالصوت أيضاً. صوتك يُعالج على جوالك ولا يُرسل إلى أي مكان.',
                'You can also answer by voice. Your audio is processed on this device and is not sent anywhere.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            OutlinedButton.icon(
              onPressed: !_ready || _recording || _recognizing
                  ? null
                  : () {
                      setState(() {
                        _endAyah = _startAyah;
                        _liveMode = true;
                      });
                      unawaited(_startLiveRecording());
                    },
              icon: const Icon(Icons.mic_none_rounded),
              label: Text(
                _tasmiText(context, 'ابدأ الإجابة بالصوت', 'Answer by voice'),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _quizAnswerController.clear();
                  _quizCorrect = null;
                  _quizMode = false;
                });
              },
              child: Text(_tasmiText(context, 'إغلاق الاختبار', 'Close quiz')),
            ),
          ],
        ),
      ),
    );
  }

  void _startSessionTimer() {
    _sessionTimer?.cancel();
    _elapsedSeconds = 0;
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  void _stopSessionTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = null;
  }

  Widget _recordingTelemetry() {
    if (!_recording) return const SizedBox.shrink();
    final minutes = (_elapsedSeconds ~/ 60).toString();
    final seconds = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    final totalWords = _expectedText.trim().isEmpty
        ? 0
        : _expectedText.trim().split(RegExp(r'\s+')).length;
    return Card(
      color: const Color(0xFF133E2E),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _waveformLevels
                  .map((level) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 100),
                        width: 4,
                        height: 9 + level * 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFC5A46D),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$minutes:$seconds',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  _tasmiText(
                    context,
                    '$_revealedWordCount من $totalWords',
                    '$_revealedWordCount of $totalWords',
                  ),
                  style: const TextStyle(color: Color(0xFFD6E3D9)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _maskedWordsPreview() {
    final words = TasmiSessionMachine.presentWords(
      _expectedText,
      revealedWordCount: _revealedWordCount,
      hintNext: _hintNextWord,
    );
    if (words.isEmpty) {
      return Text(
        _tasmiText(
          context,
          'حدّد نطاق الآيات أولاً.',
          'Choose an ayah range first.',
        ),
        textAlign: TextAlign.center,
      );
    }
    return Column(
      children: [
        Text(
          _tasmiText(
            context,
            '$_revealedWordCount من ${words.length} كلمات · النص مخفي — المس «الكلمة التالية» للتقدم يدوياً أو استخدم التلميح.',
            'Passage hidden — reveal words manually or request a hint.',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 8,
            children: words
                .asMap()
                .entries
                .map((entry) {
                  final index = entry.key;
                  final word = entry.value;
                  final revealed =
                      word.visibility == TasmiWordVisibility.visible;
                  final hinted = word.visibility == TasmiWordVisibility.hinted;
                  final width = (word.source.runes.length * 9.0)
                      .clamp(34.0, 82.0)
                      .toDouble();
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _recording || _recognizing || _showTargetText
                        ? null
                        : () {
                            unawaited(HapticFeedback.selectionClick());
                            setState(() {
                              _revealedWordCount = index + 1;
                              _hintNextWord = false;
                            });
                          },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      constraints: BoxConstraints(
                        minWidth: revealed ? 42 : width,
                        minHeight: 42,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: revealed
                            ? Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.10)
                            : Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: hinted
                              ? Theme.of(context).colorScheme.secondary
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        revealed
                            ? word.display
                            : hinted
                            ? word.display
                            : '',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: 20,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),
        ),
      ],
    );
  }

  void _undoLastReveal() {
    if (_revealedWordCount <= 0 || _recording || _recognizing) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _revealedWordCount--;
      _hintNextWord = false;
    });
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
      _beginTasmiSession();
      _startSessionTimer();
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
        _hintNextWord = false;
        _revealedWordCount = 0;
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
    _stopSessionTimer();
    _sessionMachine.review();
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

  Widget _comparisonValueCard(
    BuildContext sheetContext,
    String label,
    String value,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(sheetContext).textTheme.labelMedium),
          const SizedBox(height: 8),
          Text(
            value,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
              fontFamily: 'AmiriQuran',
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showComparisonWordDetails(TasmiWordComparison word) async {
    final kind = switch (word.kind) {
      TasmiWordMatchKind.matched => _tasmiText(
        context,
        'مطابقة نصية',
        'Text match',
      ),
      TasmiWordMatchKind.substituted => _tasmiText(
        context,
        'كلمة بدل كلمة',
        'Word substitution',
      ),
      TasmiWordMatchKind.missing => _tasmiText(
        context,
        'كلمة لم تظهر في التعرف',
        'Word not recognized',
      ),
      TasmiWordMatchKind.extra => _tasmiText(
        context,
        'كلمة زائدة في التعرف',
        'Extra recognized word',
      ),
    };
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(kind, style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 16),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (word.expected.isNotEmpty)
                    Expanded(
                      child: _comparisonValueCard(
                        sheetContext,
                        _tasmiText(sheetContext, 'المتوقع', 'Expected'),
                        word.expected,
                        Theme.of(sheetContext).colorScheme.primary,
                      ),
                    ),
                  if (word.expected.isNotEmpty && word.recognized != null)
                    const SizedBox(width: 8),
                  if (word.recognized != null)
                    Expanded(
                      child: _comparisonValueCard(
                        sheetContext,
                        _tasmiText(sheetContext, 'المسموع', 'Recognized'),
                        word.recognized!,
                        Theme.of(sheetContext).colorScheme.tertiary,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              _tasmiText(
                sheetContext,
                'هذا اختلاف في المطابقة النصية الآلية، وقد يحتاج إلى مراجعتك. لا يُعد تقييماً للتجويد أو مخارج الحروف.',
                'This is an automated text-alignment difference and may need your review. It is not a Tajweed or articulation assessment.',
              ),
              style: Theme.of(sheetContext).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricTile(String label, String value, Color color) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _comparisonCard() {
    final result = _comparison;
    if (result == null) return const SizedBox.shrink();
    final uncertain =
        result.similarity < 0.60 || result.recognizedWordCount < 3;
    final matched = result.words
        .where((w) => w.kind == TasmiWordMatchKind.matched)
        .length;
    final elapsed = _sessionStartedAt == null
        ? null
        : DateTime.now().toUtc().difference(_sessionStartedAt!);
    final duration = elapsed == null
        ? '—'
        : '${elapsed.inMinutes.toString().padLeft(2, '0')}:${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
    final percent = (result.similarity * 100).round();
    final ayahsToReview = _reviewCandidates
        .map((candidate) => candidate['ayah_number'])
        .whereType<int>()
        .toSet()
        .length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tasmiText(context, 'تقرير جلسة التسميع', 'Tasmi session report'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF133E2E),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_stories_outlined,
                    color: Color(0xFFC5A46D),
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _tasmiText(
                            context,
                            'آيات تحتاج إلى مراجعة: $ayahsToReview',
                            'Ayahs to review: $ayahsToReview',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _tasmiText(
                            context,
                            'مدة الجلسة: $duration',
                            'Session duration: $duration',
                          ),
                          style: const TextStyle(color: Color(0xFFD6E3D9)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                SizedBox(
                  width: 88,
                  height: 88,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: result.similarity,
                          strokeWidth: 8,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          color: const Color(0xFFC5A46D),
                        ),
                      ),
                      Text(
                        uncertain ? '—' : '$percent%',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        uncertain
                            ? _tasmiText(
                                context,
                                'نتيجة غير كافية للتقدير',
                                'Insufficient data for a reliable estimate',
                              )
                            : _tasmiText(
                                context,
                                'نسبة المطابقة النصية',
                                'Text match percentage',
                              ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _tasmiText(
                          context,
                          'النسبة تقيس تقارب الكلمات وإتمام النص فقط، ولا تقيس صحة التجويد.',
                          'This percentage measures word alignment and text completion only; it does not assess Tajweed.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _metricTile(
                  _tasmiText(context, 'مطابق', 'Matched'),
                  '$matched',
                  Colors.green.shade700,
                ),
                const SizedBox(width: 6),
                _metricTile(
                  _tasmiText(context, 'استبدال', 'Substitutions'),
                  '${result.substitutions}',
                  Colors.orange.shade800,
                ),
                const SizedBox(width: 6),
                _metricTile(
                  _tasmiText(context, 'نقص / زيادة', 'Missing / extra'),
                  '${result.omissions + result.additions}',
                  Colors.blueGrey,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _tasmiText(
                context,
                'اضغط على أي كلمة لعرض تفاصيل المطابقة.',
                'Tap any word to inspect its alignment details.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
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
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _showComparisonWordDetails(word),
                  child: Chip(
                    label: Text(label),
                    backgroundColor: _color(word.kind).withValues(alpha: 0.10),
                    side: BorderSide(
                      color: _color(word.kind).withValues(alpha: 0.45),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Text(
              _tasmiText(
                context,
                'ملاحظات التشكيل تُسجّل بعد تأكيدك، ولا يصدر التطبيق حكماً آلياً على الحركات أو التجويد.',
                'Harakah notes are recorded only after your confirmation; the app does not automatically grade diacritics or Tajweed.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: _tasmiText(
                  context,
                  'تلميح بالحرف الأول',
                  'First-letter hint',
                ),
                onPressed:
                    _showTargetText || _expectedText.isEmpty || _recording
                    ? null
                    : () {
                        unawaited(HapticFeedback.selectionClick());
                        setState(() => _hintNextWord = true);
                      },
                icon: const Icon(Icons.lightbulb_outline_rounded),
              ),
              IconButton(
                tooltip: _showTargetText
                    ? _tasmiText(context, 'إخفاء النص', 'Hide passage')
                    : _tasmiText(
                        context,
                        'إظهار النص مؤقتاً',
                        'Reveal passage',
                      ),
                onPressed: _recording || _recognizing
                    ? null
                    : () => setState(() => _showTargetText = !_showTargetText),
                icon: Icon(
                  _showTargetText ? Icons.visibility_off : Icons.visibility,
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _recognizing
                          ? _tasmiText(
                              context,
                              'يعالج الصوت الآن',
                              'Processing audio',
                            )
                          : _recording
                          ? (_waveformLevels.last < 0.075
                                ? _tasmiText(
                                    context,
                                    'بانتظار الصوت',
                                    'Waiting for audio',
                                  )
                                : _tasmiText(
                                    context,
                                    'يستمع الآن',
                                    'Listening now',
                                  ))
                          : _ready
                          ? _tasmiText(
                              context,
                              'جاهز للاستماع',
                              'Ready to listen',
                            )
                          : _tasmiText(
                              context,
                              'المحرك غير جاهز',
                              'Engine not ready',
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    Text(
                      '${(_elapsedSeconds ~/ 60).toString().padLeft(2, '0')}:${(_elapsedSeconds % 60).toString().padLeft(2, '0')}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _waveformLevels
                          .take(12)
                          .map(
                            (level) => Container(
                              width: 3,
                              height: 5 + level * 14,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: _recording
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context)
                                          .colorScheme
                                          .outlineVariant,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                tooltip: _recording
                    ? _tasmiText(context, 'إنهاء التسميع', 'Stop recitation')
                    : _tasmiText(context, 'بدء التسميع', 'Start recitation'),
                onPressed: !_ready || _recognizing
                    ? null
                    : _recording
                    ? (_liveMode ? _stopLiveRecording : _stopAndAnalyze)
                    : (_liveMode ? _startLiveRecording : _startRecording),
                icon: Icon(_recording ? Icons.stop_rounded : Icons.mic_rounded),
              ),
              IconButton(
                tooltip: _tasmiText(
                  context,
                  'تراجع عن آخر كلمة',
                  'Undo last reveal',
                ),
                onPressed:
                    _revealedWordCount > 0 && !_recording && !_recognizing
                    ? _undoLastReveal
                    : null,
                icon: const Icon(Icons.undo_rounded),
              ),
            ],
          ),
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
                      _maskedWordsPreview(),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _showTargetText || _expectedText.isEmpty
                              ? null
                              : () {
                                  unawaited(HapticFeedback.selectionClick());
                                  setState(() => _hintNextWord = true);
                                },
                          icon: const Icon(Icons.lightbulb_outline, size: 18),
                          label: Text(
                            _tasmiText(
                              context,
                              'أول حرف / تلميح',
                              'First letter / hint',
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _showTargetText || _expectedText.isEmpty
                              ? null
                              : () {
                                  unawaited(HapticFeedback.selectionClick());
                                  setState(() {
                                    _revealedWordCount =
                                        (_revealedWordCount + 1)
                                            .clamp(
                                              0,
                                              _expectedText
                                                  .trim()
                                                  .split(RegExp(r'\s+'))
                                                  .length,
                                            )
                                            .toInt();
                                    _hintNextWord = false;
                                  });
                                },
                          icon: const Icon(Icons.touch_app_outlined, size: 18),
                          label: Text(
                            _tasmiText(
                              context,
                              'الكلمة التالية',
                              'Reveal next word',
                            ),
                          ),
                        ),
                      ],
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
                  label: Text(_tasmiText(context, 'اختبر حفظك', 'Quiz mode')),
                  selected: _quizMode,
                  onSelected: _recording || _recognizing
                      ? null
                      : (selected) {
                          if (selected) unawaited(_openQuiz());
                        },
                ),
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
            _recordingTelemetry(),
            if (_liveMode && _liveWords.isNotEmpty) ...[
              const SizedBox(height: 12),
              _liveWordsCard(),
            ],
            if (_reviewPending) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _showSessionReport,
                icon: const Icon(Icons.assessment_outlined),
                label: Text(
                  _tasmiText(
                    context,
                    'عرض تقرير الجلسة',
                    'View session report',
                  ),
                ),
              ),
            ],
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(_error!),
                      if (_error!.contains('ميكروفون') ||
                          _error!.contains('permission'))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: FilledButton.icon(
                            onPressed: _recognizing
                                ? null
                                : (_liveMode
                                      ? _startLiveRecording
                                      : _startRecording),
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(
                              _tasmiText(
                                context,
                                'إعادة طلب إذن الميكروفون والمحاولة مجدداً',
                                'Request microphone permission and retry',
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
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
