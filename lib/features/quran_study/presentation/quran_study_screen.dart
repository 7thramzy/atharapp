import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/quran_study/data/quran_study_repository.dart';
import 'package:athaar/features/quran_study/data/quranenc_translation_pack_store.dart';
import 'package:athaar/features/tafsir/data/wajiz_tafsir_pack_store.dart';
import 'package:athaar/features/quran_study/data/quran_audio_player_provider.dart';
import 'package:athaar/features/quran_study/data/offline_recitation_store.dart';
import 'package:athaar/features/quran_study/presentation/tasmi_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

String _studyText(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class QuranStudyScreen extends ConsumerStatefulWidget {
  const QuranStudyScreen({
    required this.surahNumber,
    required this.ayahNumber,
    this.initialTab = 0,
    super.key,
  });

  final int surahNumber;
  final int ayahNumber;
  final int initialTab;

  @override
  ConsumerState<QuranStudyScreen> createState() => _QuranStudyScreenState();
}

class _QuranStudyScreenState extends ConsumerState<QuranStudyScreen>
    with WidgetsBindingObserver {
  late final AudioPlayer _audioPlayer;
  late final OfflineRecitationStore _offlineStore;
  StreamSubscription<PlaybackEvent>? _playbackEventSubscription;
  Set<int> _downloadedSurahs = <int>{};
  int _downloadedBytes = 0;
  double? _currentDownloadProgress;
  bool _downloadingWholeQuran = false;
  bool _offlineBusy = false;
  int _offlineProgress = 0;
  String? _offlineError;
  OfflineRecitationDownloadCancellation? _activeDownloadCancellation;
  bool _usingOfflineReciterFallback = false;

  bool _loadingAyah = true;
  bool _loadingTafsir = true;
  bool _loadingTranslations = true;
  bool _loadingTranslation = false;
  bool _loadingReciters = true;
  bool _loadingAudio = false;

  String? _ayahError;
  String? _tafsirError;
  String? _translationsError;
  String? _translationError;
  String? _recitersError;
  String? _audioError;

  String _surahName = '';
  String _ayahText = '';
  List<QuranTranslationEdition> _translations = const [];
  List<QuranAudioEdition> _reciters = const [];
  QuranTranslationEdition? _selectedTranslation;
  QuranAudioEdition? _selectedReciter;
  String? _loadedReciterIdentifier;
  bool _loadedAudioIsOffline = false;
  double _playbackSpeed = 1.0;
  LoopMode _loopMode = LoopMode.off;
  bool _isRangePlayback = false;
  QuranTranslationText? _translation;
  QuranTafsirText? _tafsir;
  bool _tafsirPackAvailable = false;
  bool _downloadingTafsirPack = false;
  int _tafsirReceivedBytes = 0;
  int _tafsirInitialBytes = 0;
  final Map<String, int> _tafsirProgressByFile = {};
  String? _tafsirDownloadError;
  TafsirPackDownloadCancellation? _tafsirCancellation;
  bool _translationPackAvailable = false;
  bool _downloadingTranslationPack = false;
  int _translationDownloadedSurahs = 0;
  int _translationDownloadedBytes = 0;
  String? _translationDownloadError;
  QuranTranslationDownloadCancellation? _translationCancellation;

  static const int _wajizPackBytes = 27556028;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audioPlayer = ref.read(quranAudioPlayerProvider);
    _offlineStore = ref.read(offlineRecitationStoreProvider);
    _playbackEventSubscription = _audioPlayer.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace _) {
        if (!mounted) {
          return;
        }
        setState(() {
          _loadingAudio = false;
          _audioError = error.toString();
        });
      },
    );
    unawaited(_loadLocalAyah());
    unawaited(_loadTafsir());
    unawaited(_loadTranslationCatalog());
    unawaited(_loadReciterCatalog());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshOfflineSurahs());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_playbackEventSubscription?.cancel());
    super.dispose();
  }

  Future<void> _loadLocalAyah() async {
    try {
      final store = ref.read(athaarFeatureStoreProvider);
      final surahs = await store.listSurahs();
      final verses = await store.getSurahAyahs(widget.surahNumber);
      final matchingSurah = surahs.where(
        (item) => item['number'] == widget.surahNumber,
      );
      final matchingAyah = verses.where(
        (item) => item['number'] == widget.ayahNumber,
      );

      if (matchingAyah.isEmpty) {
        throw StateError(
          'The selected ayah is not present in the local Quran dataset.',
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _surahName = matchingSurah.isEmpty
            ? 'السورة ${widget.surahNumber}'
            : matchingSurah.first['name'] as String? ?? '';
        _ayahText = matchingAyah.first['text'] as String? ?? '';
        _loadingAyah = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _ayahError = error.toString();
        _loadingAyah = false;
      });
    }
  }

  Future<void> _loadTafsir() async {
    try {
      final repository = ref.read(quranStudyRepositoryProvider);
      final available = await repository.isTafsirPackAvailable();
      if (!mounted) {
        return;
      }
      setState(() {
        _tafsirPackAvailable = available;
        _loadingTafsir = false;
        _tafsirError = null;
      });
      if (!available) {
        return;
      }
      final text = await repository.getTafsir(
        surah: widget.surahNumber,
        ayah: widget.ayahNumber,
      );
      if (!mounted) {
        return;
      }
      setState(() => _tafsir = text);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _tafsirError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingTafsir = false);
    }
  }

  Future<void> _downloadTafsirPack() async {
    if (_downloadingTafsirPack) {
      return;
    }
    final repository = ref.read(quranStudyRepositoryProvider);
    final alreadyDownloaded = await repository.downloadedTafsirBytes();
    if (!mounted) {
      return;
    }
    final cancellation = TafsirPackDownloadCancellation();
    _tafsirCancellation = cancellation;
    setState(() {
      _downloadingTafsirPack = true;
      _tafsirInitialBytes = alreadyDownloaded;
      _tafsirReceivedBytes = alreadyDownloaded;
      _tafsirProgressByFile.clear();
      _tafsirDownloadError = null;
    });
    try {
      await repository.downloadTafsirPack(
        cancellation: cancellation,
        onProgress: (fileName, received, _) {
          if (!mounted) {
            return;
          }
          setState(() {
            _tafsirProgressByFile[fileName] = received;
            _tafsirReceivedBytes =
                _tafsirInitialBytes +
                _tafsirProgressByFile.values.fold(
                  0,
                  (total, value) => total + value,
                );
          });
        },
      );
      final available = await repository.isTafsirPackAvailable();
      if (!available) {
        throw StateError('تعذر التحقق من اكتمال حزمة التفسير.');
      }
      final text = await repository.getTafsir(
        surah: widget.surahNumber,
        ayah: widget.ayahNumber,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _tafsirPackAvailable = true;
        _tafsir = text;
      });
    } on TafsirPackDownloadCancelled {
      if (mounted) {
        setState(
          () => _tafsirDownloadError =
              'أُلغي التنزيل. يمكنك إعادة المحاولة لاحقاً.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _tafsirDownloadError = error.toString());
      }
    } finally {
      if (identical(_tafsirCancellation, cancellation)) {
        _tafsirCancellation = null;
      }
      if (mounted) {
        setState(() => _downloadingTafsirPack = false);
      }
    }
  }

  void _cancelTafsirDownload() => _tafsirCancellation?.cancel();

  Future<void> _loadTranslationCatalog() async {
    try {
      final items = await ref
          .read(quranStudyRepositoryProvider)
          .getTranslations(localization: 'ar');
      final preferred = items.where((item) => item.key == 'english_rwwad');
      final english = items.where((item) => item.languageCode == 'en');
      final selected = preferred.isNotEmpty
          ? preferred.first
          : english.isNotEmpty
          ? english.first
          : items.isNotEmpty
          ? items.first
          : null;
      if (!mounted) {
        return;
      }
      setState(() {
        _translations = items;
        _selectedTranslation = selected;
        _loadingTranslations = false;
      });
      if (selected != null) {
        unawaited(_loadTranslation(selected));
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _translationsError = error.toString();
        _loadingTranslations = false;
      });
    }
  }

  Future<void> _loadTranslation(QuranTranslationEdition edition) async {
    setState(() {
      _loadingTranslation = true;
      _translationError = null;
      _translationDownloadError = null;
      _translation = null;
    });
    try {
      final repository = ref.read(quranStudyRepositoryProvider);
      final available = await repository.isTranslationEditionAvailable(
        key: edition.key,
        version: edition.version,
      );
      if (!mounted) {
        return;
      }
      setState(() => _translationPackAvailable = available);
      if (!available) return;
      final text = await repository.getTranslation(
        key: edition.key,
        version: edition.version,
        surah: widget.surahNumber,
        ayah: widget.ayahNumber,
      );
      if (!mounted) {
        return;
      }
      setState(() => _translation = text);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _translationError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingTranslation = false);
    }
  }

  Future<void> _downloadTranslationEdition() async {
    final edition = _selectedTranslation;
    if (edition == null || _downloadingTranslationPack) return;
    final cancellation = QuranTranslationDownloadCancellation();
    _translationCancellation = cancellation;
    setState(() {
      _downloadingTranslationPack = true;
      _translationDownloadedSurahs = 0;
      _translationDownloadedBytes = 0;
      _translationDownloadError = null;
    });
    try {
      final repository = ref.read(quranStudyRepositoryProvider);
      await repository.downloadTranslationEdition(
        key: edition.key,
        version: edition.version,
        cancellation: cancellation,
        onProgress: (completed, _, downloadedBytes) {
          if (!mounted) {
            return;
          }
          setState(() {
            _translationDownloadedSurahs = completed;
            _translationDownloadedBytes = downloadedBytes;
          });
        },
      );
      final text = await repository.getTranslation(
        key: edition.key,
        version: edition.version,
        surah: widget.surahNumber,
        ayah: widget.ayahNumber,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _translationPackAvailable = true;
        _translation = text;
      });
    } on QuranTranslationDownloadCancelled {
      if (mounted) {
        setState(
          () => _translationDownloadError =
              'أُلغي التنزيل. السور المكتملة محفوظة ويمكن استكمال الباقي.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _translationDownloadError = error.toString());
    } finally {
      if (identical(_translationCancellation, cancellation)) {
        _translationCancellation = null;
      }
      if (mounted) setState(() => _downloadingTranslationPack = false);
    }
  }

  void _cancelTranslationDownload() => _translationCancellation?.cancel();

  Future<void> _loadReciterCatalog() async {
    try {
      final items = await ref
          .read(quranStudyRepositoryProvider)
          .getAudioEditions();
      final preferred = items.where((item) => item.identifier == 'ar.husary');
      final selected = preferred.isNotEmpty
          ? preferred.first
          : items.isNotEmpty
          ? items.first
          : null;
      if (!mounted) {
        return;
      }
      setState(() {
        _reciters = items;
        _selectedReciter = selected;
        _loadingReciters = false;
        _usingOfflineReciterFallback = false;
      });
      await _refreshOfflineSurahs();
    } catch (error) {
      if (_offlineStore.isSupported) {
        try {
          final localEditions = await _offlineStore.downloadedEditions();
          if (localEditions.isNotEmpty) {
            final items = localEditions
                .map(
                  (id) => QuranAudioEdition(
                    identifier: id,
                    name: id,
                    englishName: id,
                  ),
                )
                .toList(growable: false);
            final preferred = items.where(
              (item) => item.identifier == 'ar.husary',
            );
            final selected = preferred.isNotEmpty
                ? preferred.first
                : items.first;
            if (!mounted) {
              return;
            }
            setState(() {
              _reciters = items;
              _selectedReciter = selected;
              _loadingReciters = false;
              _recitersError = null;
              _usingOfflineReciterFallback = true;
            });
            await _refreshOfflineSurahs();
            return;
          }
        } catch (_) {
          // Fall through to surface original catalogue error.
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _recitersError = error.toString();
        _loadingReciters = false;
      });
    }
  }

  Future<void> _refreshOfflineSurahs() async {
    final reciter = _selectedReciter;
    if (reciter == null || !_offlineStore.isSupported) return;
    try {
      final downloaded = await _offlineStore.downloadedSurahs(
        reciter.identifier,
      );
      final downloadedBytes = await _offlineStore.downloadedBytes(
        reciter.identifier,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _downloadedSurahs = downloaded;
        _downloadedBytes = downloadedBytes;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _offlineError = error.toString());
    }
  }

  void _cancelOfflineDownload() {
    _activeDownloadCancellation?.cancel();
  }

  Future<void> _downloadCurrentSurah() async {
    final reciter = _selectedReciter;
    if (reciter == null || _offlineBusy) return;
    final cancellation = OfflineRecitationDownloadCancellation();
    _activeDownloadCancellation = cancellation;
    setState(() {
      _offlineBusy = true;
      _offlineProgress = 0;
      _currentDownloadProgress = null;
      _downloadingWholeQuran = false;
      _offlineError = null;
    });
    try {
      await _offlineStore.downloadSurah(
        edition: reciter.identifier,
        surah: widget.surahNumber,
        cancellation: cancellation,
        onProgress: (receivedBytes, totalBytes) {
          if (!mounted) {
            return;
          }
          final progress = totalBytes == null || totalBytes <= 0
              ? null
              : (receivedBytes / totalBytes).clamp(0.0, 1.0).toDouble();
          setState(() => _currentDownloadProgress = progress);
        },
      );
      await _refreshOfflineSurahs();
    } on OfflineRecitationDownloadCancelled {
      if (mounted) {
        setState(() {
          _offlineError = _studyText(
            context,
            'أُلغي التنزيل. يمكنك المتابعة لاحقاً دون فقد الجزء المكتمل.',
            'Download cancelled. You can resume later without losing the completed partial file.',
          );
        });
      }
    } catch (error) {
      if (mounted) setState(() => _offlineError = error.toString());
    } finally {
      if (identical(_activeDownloadCancellation, cancellation)) {
        _activeDownloadCancellation = null;
      }
      if (mounted) {
        setState(() {
          _offlineBusy = false;
          _currentDownloadProgress = null;
          _downloadingWholeQuran = false;
        });
      }
    }
  }

  Future<void> _downloadWholeQuranAudio() async {
    final reciter = _selectedReciter;
    if (reciter == null || _offlineBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _studyText(
            context,
            'تنزيل المصحف الصوتي كاملاً؟',
            'Download the full Quran audio?',
          ),
        ),
        content: Text(
          _studyText(
            context,
            'سيتم تنزيل 114 ملفاً صوتياً إلى مساحة التطبيق الخاصة لهذا القارئ. قد يحتاج ذلك مساحة تخزين كبيرة واتصالاً مستقراً. يمكن حذف التنزيلات من هنا لاحقاً.',
            'This downloads 114 surah audio files into Athaar private storage for this reciter. It may use substantial storage and a stable connection. You can remove the downloads here later.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_studyText(context, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_studyText(context, 'تنزيل', 'Download')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final cancellation = OfflineRecitationDownloadCancellation();
    _activeDownloadCancellation = cancellation;
    setState(() {
      _offlineBusy = true;
      _offlineProgress = 0;
      _currentDownloadProgress = null;
      _downloadingWholeQuran = true;
      _offlineError = null;
    });
    final failures = <int>[];
    for (var surah = 1; surah <= 114; surah++) {
      if (cancellation.isCancelled) break;
      if (!_downloadedSurahs.contains(surah)) {
        try {
          await _offlineStore.downloadSurah(
            edition: reciter.identifier,
            surah: surah,
            cancellation: cancellation,
          );
          _downloadedSurahs.add(surah);
        } on OfflineRecitationDownloadCancelled {
          break;
        } catch (_) {
          failures.add(surah);
        }
      }
      if (!mounted) {
        return;
      }
      setState(() => _offlineProgress = surah);
    }
    await _refreshOfflineSurahs();
    if (!mounted) {
      return;
    }
    if (identical(_activeDownloadCancellation, cancellation)) {
      _activeDownloadCancellation = null;
    }
    setState(() {
      _offlineBusy = false;
      _downloadingWholeQuran = false;
      _currentDownloadProgress = null;
      _offlineError = cancellation.isCancelled
          ? _studyText(
              context,
              'أُلغي تنزيل المصحف. السور المكتملة محفوظة ويمكن استكمال الباقي لاحقاً.',
              'Quran download cancelled. Completed surahs are saved and the remaining downloads can be resumed later.',
            )
          : failures.isEmpty
          ? null
          : _studyText(
              context,
              'تعذر تنزيل السور: ${failures.join(', ')}. يمكن إعادة المحاولة.',
              'Could not download surahs: ${failures.join(', ')}. You can retry.',
            );
    });
  }

  Future<void> _playOfflineSurah() async {
    final reciter = _selectedReciter;
    if (reciter == null) return;
    try {
      final path = await _offlineStore.localSurahPath(
        edition: reciter.identifier,
        surah: widget.surahNumber,
      );
      if (path == null) {
        throw StateError('This surah has not been downloaded.');
      }
      await _audioPlayer.setAudioSource(
        AudioSource.file(
          path,
          tag: MediaItem(
            id: 'offline:${reciter.identifier}:${widget.surahNumber}',
            album: 'القرآن الكريم',
            title: _surahName.isEmpty
                ? 'سورة ${widget.surahNumber}'
                : _surahName,
            artist: reciter.displayName,
          ),
        ),
      );
      await _audioPlayer.setSpeed(_playbackSpeed);
      await _audioPlayer.setLoopMode(_loopMode);
      _isRangePlayback = false;
      _loadedReciterIdentifier = reciter.identifier;
      _loadedAudioIsOffline = true;
      if (!mounted) {
        return;
      }
      setState(() => _audioError = null);
      unawaited(_audioPlayer.play());
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _audioError = error.toString());
    }
  }

  bool _isPlayingOfflineDownload({required String edition, int? surah}) {
    final tag = _audioPlayer.sequenceState.currentSource?.tag;
    if (tag is! MediaItem) return false;
    final editionPrefix = 'offline:$edition:';
    if (!tag.id.startsWith(editionPrefix)) return false;
    return surah == null || tag.id == '$editionPrefix$surah';
  }

  Future<void> _deleteCurrentSurahDownload() async {
    final reciter = _selectedReciter;
    if (reciter == null) return;
    if (_isPlayingOfflineDownload(
      edition: reciter.identifier,
      surah: widget.surahNumber,
    )) {
      await _audioPlayer.stop();
    }
    await _offlineStore.deleteSurah(
      edition: reciter.identifier,
      surah: widget.surahNumber,
    );
    await _refreshOfflineSurahs();
  }

  Future<void> _deleteAllAudioDownloads() async {
    final reciter = _selectedReciter;
    if (reciter == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _studyText(context, 'حذف كل التنزيلات؟', 'Delete all downloads?'),
        ),
        content: Text(
          _studyText(
            context,
            'سيتم حذف ملفات هذا القارئ المحفوظة على هذا الجهاز فقط.',
            'This removes this reciter’s downloaded files from this device only.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_studyText(context, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_studyText(context, 'حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (_isPlayingOfflineDownload(edition: reciter.identifier)) {
      await _audioPlayer.stop();
    }
    await _offlineStore.deleteAllForEdition(reciter.identifier);
    await _refreshOfflineSurahs();
  }

  Future<void> _playAyah() async {
    final reciter = _selectedReciter;
    if (reciter == null) return;

    setState(() {
      _loadingAudio = true;
      _audioError = null;
    });

    try {
      final uri = await ref
          .read(quranStudyRepositoryProvider)
          .getAyahAudioUri(
            surah: widget.surahNumber,
            ayah: widget.ayahNumber,
            edition: reciter.identifier,
          );
      await _audioPlayer.setAudioSource(
        AudioSource.uri(
          uri,
          tag: MediaItem(
            id: 'ayah:${widget.surahNumber}:${widget.ayahNumber}:${reciter.identifier}',
            album: 'القرآن الكريم',
            title: '$_surahName · الآية ${widget.ayahNumber}',
            artist: reciter.displayName,
          ),
        ),
      );
      await _audioPlayer.setSpeed(_playbackSpeed);
      await _audioPlayer.setLoopMode(_loopMode);
      _isRangePlayback = false;
      _loadedReciterIdentifier = reciter.identifier;
      _loadedAudioIsOffline = false;
      if (!mounted) {
        return;
      }
      setState(() => _loadingAudio = false);
      unawaited(_audioPlayer.play());
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _audioError = error.toString();
        _loadingAudio = false;
      });
    }
  }

  Future<void> _playAyahRange(int startAyah, int endAyah) async {
    final reciter = _selectedReciter;
    if (reciter == null) return;
    if (startAyah < 1 || endAyah < startAyah) {
      throw RangeError('Invalid ayah range $startAyah-$endAyah.');
    }
    setState(() {
      _loadingAudio = true;
      _audioError = null;
    });
    try {
      final repository = ref.read(quranStudyRepositoryProvider);
      final sources = <AudioSource>[];
      for (var ayah = startAyah; ayah <= endAyah; ayah++) {
        if (!mounted) {
          return;
        }
        final uri = await repository.getAyahAudioUri(
          surah: widget.surahNumber,
          ayah: ayah,
          edition: reciter.identifier,
        );
        sources.add(
          AudioSource.uri(
            uri,
            tag: MediaItem(
              id: 'ayah:${widget.surahNumber}:$ayah:${reciter.identifier}',
              album: 'القرآن الكريم',
              title: '$_surahName · الآية $ayah',
              artist: reciter.displayName,
            ),
          ),
        );
      }
      if (!mounted) {
        return;
      }
      await _audioPlayer.setAudioSources(
        sources,
        initialIndex: 0,
        initialPosition: Duration.zero,
      );
      await _audioPlayer.setSpeed(_playbackSpeed);
      await _audioPlayer.setLoopMode(_loopMode);
      _loadedReciterIdentifier = reciter.identifier;
      _loadedAudioIsOffline = false;
      if (!mounted) {
        return;
      }
      setState(() {
        _isRangePlayback = true;
        _loadingAudio = false;
      });
      unawaited(_audioPlayer.play());
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _audioError = error.toString();
        _loadingAudio = false;
      });
    }
  }

  Future<void> _showAyahRangeDialog() async {
    final rows = await ref
        .read(athaarFeatureStoreProvider)
        .getSurahAyahs(widget.surahNumber);
    if (!mounted || rows.isEmpty) return;
    final count = rows.length;
    var start = widget.ayahNumber.clamp(1, count).toInt();
    var end = (start + 4).clamp(start, count).toInt();
    final selected = await showDialog<(int, int)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text(
            _studyText(context, 'تحديد نطاق الآيات', 'Choose ayah range'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: start,
                decoration: InputDecoration(
                  labelText: _studyText(context, 'من الآية', 'From ayah'),
                ),
                items: List.generate(
                  count,
                  (index) => DropdownMenuItem(
                    value: index + 1,
                    child: Text('${index + 1}'),
                  ),
                ),
                onChanged: (value) => updateDialog(() {
                  if (value == null) return;
                  start = value;
                  if (end < start) end = start;
                }),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: end,
                decoration: InputDecoration(
                  labelText: _studyText(context, 'إلى الآية', 'To ayah'),
                ),
                items: List.generate(
                  count - start + 1,
                  (index) => DropdownMenuItem(
                    value: start + index,
                    child: Text('${start + index}'),
                  ),
                ),
                onChanged: (value) => updateDialog(() {
                  if (value != null) end = value;
                }),
              ),
              const SizedBox(height: 8),
              Text(
                _studyText(
                  context,
                  'سيتم بث الآيات بالتتابع، مع الانتقال التلقائي بينها.',
                  'Ayahs will stream in sequence and advance automatically.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_studyText(context, 'إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, (start, end)),
              child: Text(_studyText(context, 'تشغيل النطاق', 'Play range')),
            ),
          ],
        ),
      ),
    );
    if (selected != null) await _playAyahRange(selected.$1, selected.$2);
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    final previous = _playbackSpeed;
    setState(() => _playbackSpeed = speed);
    try {
      await _audioPlayer.setSpeed(speed);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _playbackSpeed = previous;
        _audioError = error.toString();
      });
    }
  }

  Future<void> _cycleLoopMode() async {
    final next = switch (_loopMode) {
      LoopMode.off => LoopMode.one,
      LoopMode.one => LoopMode.all,
      LoopMode.all => LoopMode.off,
    };
    setState(() => _loopMode = next);
    await _audioPlayer.setLoopMode(next);
  }

  String _formatStorageUsage(int bytes) {
    const kilobyte = 1024;
    const megabyte = 1024 * 1024;
    const gigabyte = 1024 * 1024 * 1024;
    if (bytes >= gigabyte) {
      return '${(bytes / gigabyte).toStringAsFixed(2)} GB';
    }
    if (bytes >= megabyte) {
      return '${(bytes / megabyte).toStringAsFixed(1)} MB';
    }
    return '${(bytes / kilobyte).toStringAsFixed(1)} KB';
  }

  Future<void> _openSource(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _studyText(
              context,
              'تعذّر فتح المصدر الخارجي.',
              'Unable to open the external source.',
            ),
          ),
        ),
      );
    }
  }

  Widget _buildTafsirTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loadingTafsir)
          const Center(child: CircularProgressIndicator())
        else if (_downloadingTafsirPack)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تنزيل الجامع الوجيز — ${_formatStorageUsage(_tafsirReceivedBytes)} / 27.6 MB',
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (_tafsirReceivedBytes / _wajizPackBytes)
                        .clamp(0.0, 1.0)
                        .toDouble(),
                  ),
                  TextButton.icon(
                    onPressed: _cancelTafsirDownload,
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('إلغاء التنزيل'),
                  ),
                ],
              ),
            ),
          )
        else if (!_tafsirPackAvailable)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('تفسير الجامع الوجيز غير مثبت على الجهاز.'),
                  const SizedBox(height: 6),
                  const Text(
                    'حجم الحزمة الكامل: 27.6 MB (27,556,028 بايت) · 6,228 موضعاً تفسيرياً.',
                  ),
                  if (_tafsirDownloadError != null)
                    AthaarMessageCard(
                      isError: true,
                      message: _tafsirDownloadError!,
                    ),
                  FilledButton.icon(
                    onPressed: _downloadTafsirPack,
                    icon: const Icon(Icons.download),
                    label: Text(
                      _tafsirDownloadError == null
                          ? 'تنزيل التفسير للاستخدام دون اتصال'
                          : 'إعادة المحاولة',
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (_tafsirError != null)
          AthaarMessageCard(isError: true, message: _tafsirError!)
        else if (_tafsir == null)
          AthaarMessageCard(
            message: _studyText(
              context,
              'لا يتوفر نص تفسير لهذا الموضع في الإصدار المحدد.',
              'No tafsir text is available for this ayah in the pinned edition.',
            ),
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SelectableText(
                _tafsir!.text,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(height: 1.95, fontSize: 16),
              ),
            ),
          ),
          _SourceAttribution(
            title: 'الجامع الوجيز في تفسير آي الكتاب العزيز',
            description: _studyText(
              context,
              'تأليف الشيخ الدكتور أيمن فاتح آل عامر',
              'Authored by Sheikh Dr. Ayman Fathih Al-Amer',
            ),
            version: 'v1.2.3 · CC BY-ND 4.0',
            onOpen: () => _openSource(
              Uri.https(
                'github.com',
                '/yamanamr/quran-tafsir-jami-wajiz/blob/main/LICENSE',
              ),
            ),
            extraNote: _studyText(
              context,
              'يُعرض نص التفسير كما ورد من المصدر دون تعديل. الرخصة تسمح بإعادة التوزيع مع نسب المؤلف ورابط الرخصة، ولا تسمح بتوزيع نص معدل.',
              'The publisher text is displayed verbatim. CC BY-ND 4.0 permits redistribution with attribution and a licence link, but not distribution of modified text.',
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTranslationTab(BuildContext context) {
    final selected = _selectedTranslation;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loadingTranslations)
          const LinearProgressIndicator()
        else if (_translationsError != null)
          AthaarMessageCard(isError: true, message: _translationsError!)
        else if (_translations.isEmpty)
          AthaarMessageCard(
            message: _studyText(
              context,
              'لم تصل قائمة الترجمات من المصدر.',
              'The translation catalogue is unavailable.',
            ),
          )
        else
          DropdownButtonFormField<QuranTranslationEdition>(
            initialValue: selected,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _studyText(
                context,
                'اختر ترجمة المعاني',
                'Choose a translation of the meanings',
              ),
              border: const OutlineInputBorder(),
            ),
            items: _translations
                .map(
                  (item) => DropdownMenuItem<QuranTranslationEdition>(
                    value: item,
                    child: Text(item.title, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _downloadingTranslationPack
                ? null
                : (item) {
                    if (item == null) return;
                    setState(() => _selectedTranslation = item);
                    unawaited(_loadTranslation(item));
                  },
          ),
        const SizedBox(height: 12),
        if (_downloadingTranslationPack)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تنزيل الترجمة: $_translationDownloadedSurahs / 114 سورة',
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: _translationDownloadedSurahs / 114,
                  ),
                  Text(
                    'الحجم المحمّل: ${_formatStorageUsage(_translationDownloadedBytes)} · الحجم الإجمالي يختلف باختلاف الإصدار.',
                  ),
                  TextButton.icon(
                    onPressed: _cancelTranslationDownload,
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('إلغاء التنزيل'),
                  ),
                ],
              ),
            ),
          )
        else if (!_translationPackAvailable && selected != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('هذه الترجمة غير مثبتة للاستخدام دون اتصال.'),
                  Text(
                    'الإصدار: ${selected.version} · 114 سورة. الحجم يختلف حسب الترجمة ويُقاس من البيانات الفعلية أثناء التنزيل.',
                  ),
                  if (_translationDownloadError != null)
                    AthaarMessageCard(
                      isError: true,
                      message: _translationDownloadError!,
                    ),
                  FilledButton.icon(
                    onPressed: _downloadTranslationEdition,
                    icon: const Icon(Icons.download),
                    label: Text(
                      _translationDownloadError == null
                          ? 'تنزيل الترجمة للاستخدام دون اتصال'
                          : 'إعادة المحاولة',
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_loadingTranslation)
          Column(
            children: [
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 10),
              Text(
                _studyText(
                  context,
                  'يُنزّل الإصدار الكامل لأول مرة ويحفظه على الجهاز لاستخدامه دون إنترنت.',
                  'Downloading this complete edition once and saving it on this device for offline use.',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          )
        else if (_translationError != null)
          AthaarMessageCard(isError: true, message: _translationError!)
        else if (_translation == null)
          AthaarMessageCard(
            message: _studyText(
              context,
              'اختر ترجمة متاحة لعرض معنى الآية.',
              'Choose an available translation to view the meaning of this ayah.',
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SelectableText(
                _translation!.text,
                textDirection: selected?.direction == 'rtl'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                textAlign: TextAlign.start,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(height: 1.8, fontSize: 16),
              ),
            ),
          ),
        if (_translation?.footnotes.isNotEmpty == true)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                _translation!.footnotes,
                textDirection: selected?.direction == 'rtl'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(height: 1.6),
              ),
            ),
          ),
        if (_translation != null && selected != null)
          _SourceAttribution(
            title: selected.title,
            description: selected.description,
            version: selected.version,
            onOpen: () =>
                _openSource(Uri.https('quranenc.com', '/ar/home/api')),
          ),
      ],
    );
  }

  Widget _buildRecitationTab(BuildContext context) {
    final selected = _selectedReciter;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loadingReciters)
          const LinearProgressIndicator()
        else if (_recitersError != null)
          AthaarMessageCard(isError: true, message: _recitersError!)
        else if (_reciters.isEmpty)
          AthaarMessageCard(
            message: _studyText(
              context,
              'قائمة القرّاء غير متاحة حاليًا.',
              'The reciter catalogue is unavailable.',
            ),
          )
        else
          DropdownButtonFormField<QuranAudioEdition>(
            initialValue: selected,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _studyText(context, 'اختر القارئ', 'Choose a reciter'),
              border: const OutlineInputBorder(),
            ),
            items: _reciters
                .map(
                  (item) => DropdownMenuItem<QuranAudioEdition>(
                    value: item,
                    child: Text(
                      item.displayName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (item) {
              if (item == null) return;
              setState(() {
                _selectedReciter = item;
                _loadedReciterIdentifier = null;
                _loadedAudioIsOffline = false;
                _audioError = null;
                _offlineError = null;
                _downloadedSurahs = <int>{};
              });
              unawaited(_audioPlayer.stop());
              unawaited(_refreshOfflineSurahs());
            },
          ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Icon(Icons.graphic_eq_rounded, size: 42),
                const SizedBox(height: 8),
                Text(
                  selected?.displayName ?? '',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  _studyText(
                    context,
                    _loadedAudioIsOffline
                        ? 'تشغيل السورة المحمّلة دون اتصال'
                        : 'بث مباشر للآية المحددة',
                    _loadedAudioIsOffline
                        ? 'Play the downloaded surah offline'
                        : 'Stream the selected ayah',
                  ),
                ),
                const SizedBox(height: 12),
                StreamBuilder<PlayerState>(
                  stream: _audioPlayer.playerStateStream,
                  builder: (context, snapshot) {
                    final state = snapshot.data;
                    final playing = state?.playing ?? false;
                    final completed =
                        state?.processingState == ProcessingState.completed;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filled(
                          tooltip: playing
                              ? _studyText(context, 'إيقاف مؤقت', 'Pause')
                              : _studyText(context, 'تشغيل', 'Play'),
                          onPressed: _loadingAudio || selected == null
                              ? null
                              : playing
                              ? _audioPlayer.pause
                              : completed ||
                                    _loadedReciterIdentifier !=
                                        selected.identifier
                              ? (_loadedAudioIsOffline ||
                                        (_usingOfflineReciterFallback &&
                                            _downloadedSurahs.contains(
                                              widget.surahNumber,
                                            ))
                                    ? _playOfflineSurah
                                    : _playAyah)
                              : _audioPlayer.play,
                          icon: Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: _studyText(context, 'إيقاف', 'Stop'),
                          onPressed: _audioPlayer.stop,
                          icon: const Icon(Icons.stop_rounded),
                        ),
                        if (_loadingAudio)
                          const Padding(
                            padding: EdgeInsetsDirectional.only(start: 10),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                StreamBuilder<Duration?>(
                  stream: _audioPlayer.durationStream,
                  builder: (context, durationSnapshot) {
                    final duration = durationSnapshot.data ?? Duration.zero;
                    return StreamBuilder<Duration>(
                      stream: _audioPlayer.positionStream,
                      builder: (context, positionSnapshot) {
                        final position = positionSnapshot.data ?? Duration.zero;
                        final max = duration.inMilliseconds.toDouble();
                        final value = max <= 0
                            ? 0.0
                            : position.inMilliseconds
                                  .toDouble()
                                  .clamp(0.0, max)
                                  .toDouble();
                        return Column(
                          children: [
                            Slider(
                              min: 0,
                              max: max <= 0 ? 1 : max,
                              value: value,
                              onChanged: max <= 0
                                  ? null
                                  : (next) => _audioPlayer.seek(
                                      Duration(milliseconds: next.round()),
                                    ),
                            ),
                            Text(
                              '${_formatDuration(position)} / ${_formatDuration(duration)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    DropdownButton<double>(
                      value: _playbackSpeed,
                      underline: const SizedBox.shrink(),
                      items: const [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                          .map(
                            (speed) => DropdownMenuItem(
                              value: speed,
                              child: Text('${speed}x'),
                            ),
                          )
                          .toList(),
                      onChanged: (speed) {
                        if (speed != null) unawaited(_setPlaybackSpeed(speed));
                      },
                    ),
                    OutlinedButton.icon(
                      onPressed: _loadingAudio ? null : _showAyahRangeDialog,
                      icon: const Icon(Icons.queue_music_rounded),
                      label: Text(
                        _studyText(context, 'نطاق الآيات', 'Ayah range'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _cycleLoopMode,
                      icon: Icon(
                        _loopMode == LoopMode.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                      ),
                      label: Text(
                        _loopMode == LoopMode.one
                            ? _studyText(
                                context,
                                'تكرار المقطع',
                                'Repeat track',
                              )
                            : _loopMode == LoopMode.all
                            ? _studyText(
                                context,
                                'تكرار النطاق',
                                'Repeat range',
                              )
                            : _studyText(context, 'التكرار مغلق', 'Repeat off'),
                      ),
                    ),
                  ],
                ),
                if (_isRangePlayback)
                  Text(
                    _studyText(
                      context,
                      'تشغيل متتابع لنطاق الآيات المحدد',
                      'Sequential playback of the selected ayah range',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (_audioError != null) ...[
                  const SizedBox(height: 8),
                  AthaarMessageCard(isError: true, message: _audioError!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_offlineStore.isSupported)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _studyText(
                      context,
                      'التشغيل دون اتصال',
                      'Offline listening',
                    ),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _studyText(
                      context,
                      'تنزيل السورة الحالية أو المصحف الصوتي كاملاً للقارئ المختار. الملفات تحفظ داخل التطبيق ولا تُرفع أو تُصدّر.',
                      'Download the current surah or all 114 surahs for the selected reciter. Files stay in app-private storage and are not uploaded or exported.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _studyText(
                      context,
                      'السور المحمّلة: ${_downloadedSurahs.length} / 114',
                      'Downloaded surahs: ${_downloadedSurahs.length} / 114',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _studyText(
                      context,
                      'المساحة المستخدمة: ${_formatStorageUsage(_downloadedBytes)}',
                      'Storage used: ${_formatStorageUsage(_downloadedBytes)}',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_offlineBusy) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: _downloadingWholeQuran
                          ? _offlineProgress / 114
                          : _currentDownloadProgress,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _downloadingWholeQuran
                          ? '$_offlineProgress / 114'
                          : _currentDownloadProgress == null
                          ? _studyText(
                              context,
                              'جارٍ تنزيل السورة',
                              'Downloading surah',
                            )
                          : '${(_currentDownloadProgress! * 100).round()}%',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (_offlineBusy)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: _activeDownloadCancellation == null
                            ? null
                            : _cancelOfflineDownload,
                        icon: const Icon(Icons.cancel_outlined),
                        label: Text(
                          _studyText(
                            context,
                            'إلغاء التنزيل',
                            'Cancel download',
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed:
                            _offlineBusy ||
                                selected == null ||
                                _downloadedSurahs.contains(widget.surahNumber)
                            ? null
                            : _downloadCurrentSurah,
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          _studyText(
                            context,
                            'تنزيل هذه السورة',
                            'Download this surah',
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _offlineBusy ||
                                selected == null ||
                                !_downloadedSurahs.contains(widget.surahNumber)
                            ? null
                            : _playOfflineSurah,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          _studyText(
                            context,
                            'تشغيل السورة دون اتصال',
                            'Play offline surah',
                          ),
                        ),
                      ),
                      if (_downloadedSurahs.contains(widget.surahNumber))
                        TextButton.icon(
                          onPressed: _offlineBusy
                              ? null
                              : _deleteCurrentSurahDownload,
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: Text(
                            _studyText(context, 'حذف السورة', 'Delete surah'),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed:
                        _offlineBusy ||
                            selected == null ||
                            _downloadedSurahs.length == 114
                        ? null
                        : _downloadWholeQuranAudio,
                    icon: const Icon(Icons.library_music_outlined),
                    label: Text(
                      _studyText(
                        context,
                        'تنزيل المصحف الصوتي كاملاً',
                        'Download all 114 surahs',
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _offlineBusy || _downloadedSurahs.isEmpty
                        ? null
                        : _deleteAllAudioDownloads,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: Text(
                      _studyText(
                        context,
                        'حذف تنزيلات هذا القارئ',
                        'Remove this reciter’s downloads',
                      ),
                    ),
                  ),
                  if (_offlineError != null) ...[
                    const SizedBox(height: 6),
                    AthaarMessageCard(isError: true, message: _offlineError!),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        _SourceAttribution(
          title: 'AlQuran Cloud / Islamic Network',
          description: _studyText(context, 'تلاوة قرآنية', 'Quran recitation'),
          version: 'API v1 · ${selected?.identifier ?? '—'}',
          onOpen: () =>
              _openSource(Uri.https('alquran.cloud', '/terms-and-conditions')),
          extraNote: _studyText(
            context,
            'تسمح شروط AlQuran Cloud بالتنزيل الذي يطلبه المستخدم للاستماع الشخصي والتعليمي. تحفظ أثَر الملفات داخل مساحة التطبيق الخاصة فقط، ولا تصدّرها أو تعيد استضافتها أو تستخدمها للتدريب. حقوق التسجيل تبقى للقارئ أو صاحب الحق، ويجب حذف الملف إذا سُحبت إتاحته. راجع الشروط قبل أي استخدام تجاري.',
            'AlQuran Cloud permits user-requested downloads for personal and educational listening. Athaar stores files only in private app storage, does not export or re-host them, and does not use them for model training. Reciters retain recording rights; remove a file if withdrawn. Recheck terms before any commercial use.',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2).toInt(),
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AthaarBackButton(),
          title: Text(_studyText(context, 'دراسة الآية', 'Study this ayah')),
          actions: [
            IconButton(
              tooltip: _studyText(
                context,
                'مشاركة الآية مع التفسير والترجمة',
                'Share ayah with available context',
              ),
              icon: const Icon(Icons.image_outlined),
              onPressed: () {
                final query = <String, String>{
                  if (_translation != null) 'translation': _translation!.text,
                  if (_tafsir != null) 'tafsir': _tafsir!.text,
                  if (_translation != null || _tafsir != null)
                    'source': [
                      if (_tafsir != null) 'تفسير الوجيز — Quranpedia',
                      if (_translation != null)
                        'QuranEnc — ${_selectedTranslation?.title ?? 'الترجمة المحددة'}',
                    ].join('؛ '),
                };
                final shareUri = Uri(
                  path:
                      '/share-ayah/${widget.surahNumber}/${widget.ayahNumber}',
                  queryParameters: query.isEmpty ? null : query,
                );
                unawaited(context.push<void>(shareUri.toString()));
              },
            ),
            IconButton(
              tooltip: _studyText(
                context,
                'التسميع التلقائي',
                'Automatic tasmee',
              ),
              icon: const Icon(Icons.mic_none_rounded),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TasmiScreen(
                      surahNumber: widget.surahNumber,
                      initialAyah: widget.ayahNumber,
                      surahName: _surahName,
                    ),
                  ),
                );
              },
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                icon: const Icon(Icons.menu_book_outlined),
                text: _studyText(context, 'التفسير', 'Tafsir'),
              ),
              Tab(
                icon: const Icon(Icons.translate_rounded),
                text: _studyText(context, 'الترجمة', 'Translation'),
              ),
              Tab(
                icon: const Icon(Icons.headphones_rounded),
                text: _studyText(context, 'التلاوة', 'Recitation'),
              ),
            ],
          ),
        ),
        body: _loadingAyah
            ? const AthaarLoadingState()
            : _ayahError != null
            ? AthaarMessageCard(
                message: _ayahError!,
                isError: true,
                selectable: true,
              )
            : AthaarPageBody(
                expandHeight: true,
                maxWidth: 1040,
                child: Column(
                  children: [
                    Card(
                      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '$_surahName · ${widget.surahNumber}:${widget.ayahNumber}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const SizedBox(height: 10),
                            SelectableText(
                              _ayahText,
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(height: 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildTafsirTab(context),
                          _buildTranslationTab(context),
                          _buildRecitationTab(context),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SourceAttribution extends StatelessWidget {
  const _SourceAttribution({
    required this.title,
    required this.description,
    required this.version,
    required this.onOpen,
    this.extraNote,
  });

  final String title;
  final String description;
  final String version;
  final VoidCallback onOpen;
  final String? extraNote;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _studyText(
                context,
                'المصدر وحقوق المحتوى',
                'Source and content rights',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Text(title),
            if (description.isNotEmpty) Text(description),
            if (version.isNotEmpty) Text('Version: $version'),
            if (extraNote != null) ...[
              const SizedBox(height: 6),
              Text(extraNote!, style: Theme.of(context).textTheme.bodySmall),
            ],
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(_studyText(context, 'صفحة المصدر', 'Source page')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDuration(Duration value) {
  final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
