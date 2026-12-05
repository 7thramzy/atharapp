import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/features/quran/data/quran_reader_routes.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int? _lastSurah;
  int? _lastAyah;
  String? _lastReadingMode;
  bool _loadingPosition = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadReadingPosition());
  }

  Future<void> _loadReadingPosition() async {
    try {
      final position = await ref
          .read(athaarFeatureStoreProvider)
          .getReadingPosition();
      if (!mounted) return;
      setState(() {
        if (position != null) {
          _lastSurah = position.surahNumber;
          _lastAyah = position.ayahNumber;
          _lastReadingMode = position.readingMode;
        }
        _loadingPosition = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingPosition = false);
    }
  }

  Future<void> _continueReading() async {
    final surah = _lastSurah;
    final ayah = _lastAyah;
    if (surah == null || ayah == null) {
      await context.push<void>('/quran');
      return;
    }

    final route = _lastReadingMode == 'hafs_mushaf'
        ? QuranReaderRoutes.hafsMushaf(
            surahNumber: surah,
            ayahNumber: ayah,
          )
        : QuranReaderRoutes.downloadedText(
            surahNumber: surah,
            ayahNumber: ayah,
          );
    await context.push<void>(route);
  }

  String _resumeLabel(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar'
          ? 'تابع القراءة من حيث توقفت'
          : 'Continue where you left off';

  String _resumeSubtitle(BuildContext context) {
    final surah = _lastSurah;
    final ayah = _lastAyah;
    if (surah == null || ayah == null) {
      return Localizations.localeOf(context).languageCode == 'ar'
          ? 'ابدأ رحلتك مع القرآن الكريم'
          : 'Start your Quran reading journey';
    }
    final prefix = Localizations.localeOf(context).languageCode == 'ar'
        ? 'آخر موضع محفوظ: السورة $surah، الآية $ayah'
        : 'Last saved position: Surah $surah, Ayah $ayah';
    return prefix;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.spa_rounded,
                color: AthaarColors.mutedGold,
                size: 27,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'أثَر',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () => context.push<void>('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: AthaarPageBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              Text(
                'أهلاً بك في أثَر',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                'خطوات صغيرة تصنع أثراً طيباً',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.menu_book_rounded),
                  ),
                  title: Text(
                    _resumeLabel(context),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    _loadingPosition
                        ? (Localizations.localeOf(context).languageCode == 'ar'
                            ? 'جارٍ استعادة موضع القراءة...'
                            : 'Restoring your reading position...')
                        : _resumeSubtitle(context),
                  ),
                  trailing: _loadingPosition
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_forward_ios_rounded, size: 17),
                  onTap: _loadingPosition ? null : _continueReading,
                ),
              ),
              const AthaarSectionHeader(
                title: 'مسارك',
                subtitle: 'اختر ما تريد متابعته الآن',
              ),
              AthaarActionTile(
                icon: Icons.menu_book_rounded,
                title: 'القرآن الكريم',
                subtitle: 'قراءة وتدبّر',
                onTap: () => context.push<void>('/quran'),
              ),
              AthaarActionTile(
                icon: Icons.mic_rounded,
                title: l10n.audioCaptureEntry,
                subtitle: l10n.audioPrivacyTitle,
                onTap: () => context.push<void>('/audio-capture'),
              ),
              AthaarActionTile(
                icon: Icons.grain_rounded,
                title: 'الأذكار',
                subtitle: 'طمأنينة في كل حين',
                onTap: () => context.push<void>('/adhkar'),
              ),
              AthaarActionTile(
                icon: Icons.bookmark_added_rounded,
                title: 'الحفظ والمراجعة',
                subtitle: 'ثبّت وتذكّر دائماً',
                onTap: () => context.push<void>('/memorization'),
              ),
              AthaarActionTile(
                icon: Icons.insights_rounded,
                title: 'أثري الشخصي',
                subtitle: 'تابع أثر خطواتك',
                onTap: () => context.push<void>('/impact'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AthaarNavigationBar(selectedIndex: 0),
    );
  }
}
