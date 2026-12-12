import 'dart:async';

import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran_study/data/offline_recitation_store.dart';
import 'package:athaar/features/quran_study/data/quran_audio_player_provider.dart';
import 'package:athaar/features/quran_study/data/quran_study_repository.dart';
import 'package:athaar/features/quran_study/data/tasmi_engine.dart';
import 'package:athaar/features/tafsir/data/wajiz_tafsir_pack_store.dart';
import 'package:athaar/features/quran_study/data/quranenc_translation_pack_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final tasmiEngineProvider = Provider<TasmiEngine>((ref) {
  final engine = TasmiEngine();
  ref.onDispose(engine.close);
  return engine;
});

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  static const int _wajizBytes = 27556028;
  static const int _sherpaBytes = 36000000;

  TasmiEngine get _tasmiEngine => ref.read(tasmiEngineProvider);
  TafsirPackDownloadCancellation? _wajizCancellation;
  QuranTranslationDownloadCancellation? _translationCancellation;
  OfflineRecitationDownloadCancellation? _audioCancellation;
  bool _wajizBusy = false;
  bool _translationBusy = false;
  bool _audioBusy = false;
  bool _tasmiBusy = false;
  bool _tasmiCancelled = false;
  bool _wajizInstalled = false;
  bool _translationInstalled = false;
  bool _tasmiInstalled = false;
  bool _loading = true;
  int _wajizBytesOnDisk = 0;
  int _translationBytesOnDisk = 0;
  int _translationCompleted = 0;
  int _audioBytesOnDisk = 0;
  int _audioReceived = 0;
  int? _audioTotal;
  int _tasmiReceived = 0;
  int? _tasmiTotal;
  double? _wajizProgress;
  double? _translationProgress;
  double? _audioProgress;
  double? _tasmiProgress;
  String? _error;
  List<QuranTranslationEdition> _translations = const [];
  List<QuranAudioEdition> _reciters = const [];
  QuranTranslationEdition? _selectedTranslation;
  QuranAudioEdition? _selectedReciter;
  int _selectedSurah = 1;
  Set<int> _downloadedSurahs = <int>{};

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _refresh() async {
    final repository = ref.read(quranStudyRepositoryProvider);
    final audioStore = ref.read(offlineRecitationStoreProvider);
    try {
      final results = await Future.wait<Object?>([
        repository.isTafsirPackAvailable(),
        repository.downloadedTafsirBytes(),
        repository.getTranslations(localization: 'ar'),
        repository.getAudioEditions(),
        _tasmiEngine.isModelAvailable(),
      ]);
      if (!mounted) return;
      final translations = results[2] as List<QuranTranslationEdition>;
      final reciters = results[3] as List<QuranAudioEdition>;
      final matchingTranslations = _selectedTranslation == null
          ? <QuranTranslationEdition>[]
          : translations
                .where(
                  (item) =>
                      item.key == _selectedTranslation!.key &&
                      item.version == _selectedTranslation!.version,
                )
                .toList();
      final selectedTranslation = matchingTranslations.isNotEmpty
          ? matchingTranslations.first
          : translations.isEmpty
          ? null
          : translations.first;
      final matchingReciters = _selectedReciter == null
          ? <QuranAudioEdition>[]
          : reciters
                .where(
                  (item) => item.identifier == _selectedReciter!.identifier,
                )
                .toList();
      final selectedReciter = matchingReciters.isNotEmpty
          ? matchingReciters.first
          : reciters.isEmpty
          ? null
          : reciters.first;
      var translationAvailable = false;
      var translationBytes = 0;
      if (selectedTranslation != null) {
        translationAvailable = await repository.isTranslationEditionAvailable(
          key: selectedTranslation.key,
          version: selectedTranslation.version,
        );
        translationBytes = await repository.downloadedTranslationBytes(
          key: selectedTranslation.key,
          version: selectedTranslation.version,
        );
      }
      final downloaded = selectedReciter == null
          ? <int>{}
          : await audioStore.downloadedSurahs(selectedReciter.identifier);
      final audioBytes = selectedReciter == null
          ? 0
          : await audioStore.downloadedBytes(selectedReciter.identifier);
      if (!mounted) return;
      setState(() {
        _wajizInstalled = results[0] as bool;
        _wajizBytesOnDisk = results[1] as int;
        _translations = translations;
        _reciters = reciters;
        _selectedTranslation = selectedTranslation;
        _selectedReciter = selectedReciter;
        _translationInstalled = translationAvailable;
        _translationBytesOnDisk = translationBytes;
        _tasmiInstalled = results[4] as bool;
        _downloadedSurahs = downloaded;
        _audioBytesOnDisk = audioBytes;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'تعذر تحديث حالة الحزم: $error';
        });
      }
    }
  }

  Future<void> _downloadWajiz() async {
    if (_wajizBusy) return;
    final cancellation = TafsirPackDownloadCancellation();
    _wajizCancellation = cancellation;
    setState(() {
      _wajizBusy = true;
      _wajizProgress = _wajizBytesOnDisk / _wajizBytes;
      _error = null;
    });
    try {
      await ref
          .read(quranStudyRepositoryProvider)
          .downloadTafsirPack(
            cancellation: cancellation,
            onProgress: (_, received, total) {
              if (!mounted) return;
              setState(() {
                _wajizProgress = (_wajizBytesOnDisk + received) / _wajizBytes;
              });
            },
          );
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = 'تعذر تنزيل تفسير الوجيز: $error');
    } finally {
      _wajizCancellation = null;
      if (mounted) setState(() => _wajizBusy = false);
    }
  }

  Future<void> _deleteWajiz() async {
    await ref.read(quranStudyRepositoryProvider).deleteTafsirPack();
    await _refresh();
  }

  Future<void> _downloadTranslation() async {
    final edition = _selectedTranslation;
    if (edition == null || _translationBusy) return;
    final cancellation = QuranTranslationDownloadCancellation();
    _translationCancellation = cancellation;
    setState(() {
      _translationBusy = true;
      _translationCompleted = 0;
      _translationProgress = 0;
      _error = null;
    });
    try {
      await ref
          .read(quranStudyRepositoryProvider)
          .downloadTranslationEdition(
            key: edition.key,
            version: edition.version,
            cancellation: cancellation,
            onProgress: (completed, total, bytes) {
              if (!mounted) return;
              setState(() {
                _translationCompleted = completed;
                _translationBytesOnDisk = bytes;
                _translationProgress = total == 0 ? null : completed / total;
              });
            },
          );
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = 'تعذر تنزيل الترجمة: $error');
    } finally {
      _translationCancellation = null;
      if (mounted) setState(() => _translationBusy = false);
    }
  }

  Future<void> _deleteTranslation() async {
    final edition = _selectedTranslation;
    if (edition == null) return;
    await ref
        .read(quranStudyRepositoryProvider)
        .deleteTranslationEdition(key: edition.key, version: edition.version);
    await _refresh();
  }

  Future<void> _downloadAudioSurah() async {
    final edition = _selectedReciter;
    if (edition == null || _audioBusy) return;
    final cancellation = OfflineRecitationDownloadCancellation();
    _audioCancellation = cancellation;
    setState(() {
      _audioBusy = true;
      _audioProgress = 0;
      _audioReceived = 0;
      _audioTotal = null;
      _error = null;
    });
    try {
      await ref
          .read(offlineRecitationStoreProvider)
          .downloadSurah(
            edition: edition.identifier,
            surah: _selectedSurah,
            cancellation: cancellation,
            onProgress: (received, total) {
              if (!mounted) return;
              setState(() {
                _audioReceived = received;
                _audioTotal = total;
                _audioProgress = total == null || total <= 0
                    ? null
                    : (received / total).clamp(0.0, 1.0);
              });
            },
          );
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = 'تعذر تنزيل التلاوة: $error');
    } finally {
      _audioCancellation = null;
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  Future<void> _deleteAudioSurah() async {
    final edition = _selectedReciter;
    if (edition == null) return;
    await ref
        .read(offlineRecitationStoreProvider)
        .deleteSurah(edition: edition.identifier, surah: _selectedSurah);
    await _refresh();
  }

  Future<void> _downloadTasmi() async {
    if (_tasmiBusy) return;
    setState(() {
      _tasmiBusy = true;
      _tasmiCancelled = false;
      _tasmiProgress = null;
      _error = null;
    });
    try {
      await _tasmiEngine.ensureModel(
        isCancelled: () => _tasmiCancelled,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _tasmiReceived = received;
            _tasmiTotal = total;
            _tasmiProgress = total == null || total <= 0
                ? null
                : (received / total).clamp(0.0, 1.0);
          });
        },
      );
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = 'تعذر تجهيز محرك التسميع: $error');
    } finally {
      if (mounted) setState(() => _tasmiBusy = false);
    }
  }

  Future<void> _deleteTasmi() async {
    await _tasmiEngine.deleteModel();
    await _refresh();
  }

  Widget _progress(double? value, String label) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(value: value),
        const SizedBox(height: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );

  Widget _status(String label, {bool installed = false, bool busy = false}) =>
      Chip(
        avatar: Icon(
          busy
              ? Icons.downloading_rounded
              : installed
              ? Icons.check_circle
              : Icons.cloud_download_outlined,
          size: 17,
        ),
        label: Text(
          busy
              ? 'جاري التنزيل'
              : installed
              ? 'مثبّت'
              : label,
        ),
      );

  Widget _packCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget status,
    required List<Widget> controls,
    Widget? progress,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(child: Icon(icon)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              status,
            ],
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ?progress,
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: controls),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final selectedAudioDownloaded = _downloadedSurahs.contains(_selectedSurah);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: const Text('مركز التنزيلات'),
        actions: [
          IconButton(
            tooltip: 'تحديث الحالات',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: AthaarPageBody(
        maxWidth: 760,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const AthaarSectionCard(
                    title: 'محتوى أثَر الأساسي',
                    icon: Icons.offline_bolt_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.menu_book_rounded),
                          title: Text('القرآن الكريم'),
                          subtitle: Text(
                            'مدمج ويعمل أوفلاين — لا يحتاج إلى تنزيل.',
                          ),
                          trailing: Icon(
                            Icons.check_circle,
                            color: Colors.green,
                          ),
                        ),
                        Divider(),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.auto_awesome_outlined),
                          title: Text('الأذكار'),
                          subtitle: Text(
                            'مدمجة وتعمل أوفلاين — لا تحتاج إلى تنزيل.',
                          ),
                          trailing: Icon(
                            Icons.check_circle,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _packCard(
                    icon: Icons.menu_book_outlined,
                    title: 'تفسير الوجيز',
                    subtitle:
                        'الحجم الكلي: ${_formatBytes(_wajizBytes)} · الموجود محلياً: ${_formatBytes(_wajizBytesOnDisk)}',
                    status: _status(
                      'غير مثبّت',
                      installed: _wajizInstalled,
                      busy: _wajizBusy,
                    ),
                    progress: _wajizBusy
                        ? _progress(
                            _wajizProgress,
                            'تنزيل ملفات التفسير والتحقق منها…',
                          )
                        : null,
                    controls: [
                      if (_wajizBusy)
                        OutlinedButton.icon(
                          onPressed: _wajizCancellation?.cancel,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء'),
                        )
                      else if (!_wajizInstalled)
                        FilledButton.icon(
                          onPressed: _downloadWajiz,
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('تنزيل / إعادة المحاولة'),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: _deleteWajiz,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('حذف الحزمة'),
                        ),
                    ],
                  ),
                  _packCard(
                    icon: Icons.translate_rounded,
                    title: 'ترجمات QuranEnc',
                    subtitle:
                        'الحجم المثبّت فعلياً: ${_formatBytes(_translationBytesOnDisk)} · ${_translationInstalled ? '114 سورة متاحة دون اتصال' : 'اختر ترجمة لتنزيلها'}',
                    status: _status(
                      'غير مثبّت',
                      installed: _translationInstalled,
                      busy: _translationBusy,
                    ),
                    progress: _translationBusy
                        ? _progress(
                            _translationProgress,
                            'اكتمل $_translationCompleted من 114 سورة · ${_formatBytes(_translationBytesOnDisk)}',
                          )
                        : null,
                    controls: [
                      if (_translations.isNotEmpty)
                        SizedBox(
                          width: 260,
                          child:
                              DropdownButtonFormField<QuranTranslationEdition>(
                                isExpanded: true,
                                initialValue: _selectedTranslation,
                                decoration: const InputDecoration(
                                  labelText: 'الترجمة',
                                ),
                                items: _translations
                                    .map(
                                      (item) => DropdownMenuItem(
                                        value: item,
                                        child: Text(
                                          item.title,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _translationBusy
                                    ? null
                                    : (value) async {
                                        setState(
                                          () => _selectedTranslation = value,
                                        );
                                        await _refresh();
                                      },
                              ),
                        ),
                      if (_translationBusy)
                        OutlinedButton.icon(
                          onPressed: _translationCancellation?.cancel,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء'),
                        )
                      else if (_selectedTranslation != null &&
                          !_translationInstalled)
                        FilledButton.icon(
                          onPressed: _downloadTranslation,
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('تنزيل / إعادة المحاولة'),
                        )
                      else if (_translationInstalled)
                        OutlinedButton.icon(
                          onPressed: _deleteTranslation,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('حذف الترجمة'),
                        ),
                    ],
                  ),
                  _packCard(
                    icon: Icons.headphones_rounded,
                    title: 'التلاوات الصوتية',
                    subtitle:
                        'المحفوظ محلياً للقارئ: ${_formatBytes(_audioBytesOnDisk)} · ${_downloadedSurahs.length} من 114 سورة',
                    status: _status(
                      'السورة غير مثبّتة',
                      installed: selectedAudioDownloaded,
                      busy: _audioBusy,
                    ),
                    progress: _audioBusy
                        ? _progress(
                            _audioProgress,
                            _audioTotal == null
                                ? _formatBytes(_audioReceived)
                                : '${_formatBytes(_audioReceived)} من ${_formatBytes(_audioTotal!)}',
                          )
                        : null,
                    controls: [
                      if (_reciters.isNotEmpty)
                        SizedBox(
                          width: 260,
                          child: DropdownButtonFormField<QuranAudioEdition>(
                            isExpanded: true,
                            initialValue: _selectedReciter,
                            decoration: const InputDecoration(
                              labelText: 'القارئ',
                            ),
                            items: _reciters
                                .map(
                                  (item) => DropdownMenuItem(
                                    value: item,
                                    child: Text(
                                      item.displayName,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _audioBusy
                                ? null
                                : (value) async {
                                    setState(() => _selectedReciter = value);
                                    await _refresh();
                                  },
                          ),
                        ),
                      DropdownButton<int>(
                        value: _selectedSurah,
                        items: List.generate(
                          114,
                          (index) => DropdownMenuItem(
                            value: index + 1,
                            child: Text('السورة ${index + 1}'),
                          ),
                        ),
                        onChanged: _audioBusy
                            ? null
                            : (value) =>
                                  setState(() => _selectedSurah = value ?? 1),
                      ),
                      if (_audioBusy)
                        OutlinedButton.icon(
                          onPressed: _audioCancellation?.cancel,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء'),
                        )
                      else if (!selectedAudioDownloaded &&
                          _selectedReciter != null)
                        FilledButton.icon(
                          onPressed: _downloadAudioSurah,
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('تنزيل السورة / إعادة المحاولة'),
                        )
                      else if (selectedAudioDownloaded)
                        OutlinedButton.icon(
                          onPressed: _deleteAudioSurah,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('حذف السورة'),
                        ),
                    ],
                  ),
                  _packCard(
                    icon: Icons.graphic_eq_rounded,
                    title: 'محرك التسميع Sherpa-ONNX',
                    subtitle:
                        'الحجم التقريبي: ${_formatBytes(_sherpaBytes)} · الموجود: ${_tasmiInstalled ? 'مثبّت ومتحقق منه' : 'غير مثبّت'}',
                    status: _status(
                      'غير مثبّت',
                      installed: _tasmiInstalled,
                      busy: _tasmiBusy,
                    ),
                    progress: _tasmiBusy
                        ? _progress(
                            _tasmiProgress,
                            _tasmiTotal == null
                                ? _formatBytes(_tasmiReceived)
                                : '${_formatBytes(_tasmiReceived)} من ${_formatBytes(_tasmiTotal!)}',
                          )
                        : null,
                    controls: [
                      if (_tasmiBusy)
                        OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _tasmiCancelled = true),
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء'),
                        )
                      else if (!_tasmiInstalled)
                        FilledButton.icon(
                          onPressed: _downloadTasmi,
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('تنزيل / إعادة المحاولة'),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: _deleteTasmi,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('حذف المحرك'),
                        ),
                      TextButton(
                        onPressed: () => context.push<void>('/tasmi'),
                        child: const Text('فتح التسميع'),
                      ),
                    ],
                  ),
                  if (_error case final error?)
                    AthaarMessageCard(message: error, isError: true),
                ],
              ),
      ),
    );
  }
}
