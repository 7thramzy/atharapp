import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/features/quran/data/quran_reader_routes.dart';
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
        ? QuranReaderRoutes.hafsMushaf(surahNumber: surah, ayahNumber: ayah)
        : QuranReaderRoutes.downloadedText(
            surahNumber: surah,
            ayahNumber: ayah,
          );
    await context.push<void>(route);
  }

  String _resumeSubtitle(BuildContext context) {
    final surah = _lastSurah;
    final ayah = _lastAyah;
    if (surah == null || ayah == null) {
      return _t(
        context,
        'ابدأ رحلتك مع القرآن الكريم',
        'Begin your Quran journey',
      );
    }
    return _t(
      context,
      'آخر موضع محفوظ: السورة $surah · الآية $ayah',
      'Last position: Surah $surah · Ayah $ayah',
    );
  }

  String _t(BuildContext context, String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: colors.primary,
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            const Text('أثَر'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _t(context, 'الإشعارات', 'Notifications'),
            onPressed: () => context.push<void>('/notifications'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: _t(context, 'الإعدادات', 'Settings'),
            onPressed: () => context.push<void>('/settings'),
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: AthaarPageBody(
          maxWidth: 960,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              Text(
                _t(context, 'السلام عليك،', 'Peace be upon you,'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _t(context, 'اجعل يومك أثرًا طيبًا', 'Make today meaningful'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 18),
              _ContinueReadingCard(
                loading: _loadingPosition,
                subtitle: _resumeSubtitle(context),
                onTap: _loadingPosition ? null : _continueReading,
                label: _t(context, 'متابعة القراءة', 'Continue reading'),
                actionLabel: _t(context, 'افتح المصحف', 'Open Mushaf'),
              ),
              const SizedBox(height: 24),
              AthaarSectionHeader(
                title: _t(context, 'مساحتك في أثَر', 'Your space in Athaar'),
                subtitle: _t(
                  context,
                  'كل ما تحتاجه في مكان واضح',
                  'Your daily tools, neatly organized',
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 650 ? 3 : 2;
                  final spacing = 12.0;
                  final cardWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      _FeatureCard(
                        width: cardWidth,
                        icon: Icons.menu_book_rounded,
                        title: _t(context, 'القرآن الكريم', 'The Quran'),
                        subtitle: _t(
                          context,
                          'قراءة وتدبّر',
                          'Read and reflect',
                        ),
                        tint: const Color(0xFF2D7657),
                        onTap: () => context.push<void>('/quran'),
                      ),
                      _FeatureCard(
                        width: cardWidth,
                        icon: Icons.spa_rounded,
                        title: _t(context, 'الأذكار', 'Adhkar'),
                        subtitle: _t(
                          context,
                          'وردك اليومي',
                          'Daily remembrance',
                        ),
                        tint: const Color(0xFF8A7952),
                        onTap: () => context.push<void>('/adhkar'),
                      ),
                      _FeatureCard(
                        width: cardWidth,
                        icon: Icons.auto_stories_rounded,
                        title: _t(context, 'الحفظ والمراجعة', 'Memorization'),
                        subtitle: _t(context, 'خطوات ثابتة', 'Steady progress'),
                        tint: const Color(0xFF587A8A),
                        onTap: () => context.push<void>('/memorization'),
                      ),
                      _FeatureCard(
                        width: cardWidth,
                        icon: Icons.graphic_eq_rounded,
                        title: _t(context, 'التسميع', 'Recitation practice'),
                        subtitle: _t(
                          context,
                          'تدرّب وسجّل',
                          'Practice and record',
                        ),
                        tint: const Color(0xFF826A91),
                        onTap: () => context.push<void>('/audio-capture'),
                      ),
                      _FeatureCard(
                        width: cardWidth,
                        icon: Icons.insights_rounded,
                        title: _t(context, 'أثري الشخصي', 'My impact'),
                        subtitle: _t(
                          context,
                          'تابع استمراريتك',
                          'Track your journey',
                        ),
                        tint: const Color(0xFF9A715B),
                        onTap: () => context.push<void>('/impact'),
                      ),
                      _FeatureCard(
                        width: cardWidth,
                        icon: Icons.notifications_active_outlined,
                        title: _t(context, 'التذكيرات', 'Reminders'),
                        subtitle: _t(
                          context,
                          'نظّم أوقاتك',
                          'Set your routine',
                        ),
                        tint: const Color(0xFF6B866B),
                        onTap: () => context.push<void>('/reminders'),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    16,
                    8,
                    16,
                    8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colors.primary.withValues(alpha: 0.10),
                    child: Icon(Icons.grid_view_rounded, color: colors.primary),
                  ),
                  title: Text(
                    _t(
                      context,
                      'كل الأدوات والخدمات',
                      'All tools and services',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    _t(
                      context,
                      'الإشعارات، المشاركة، النسخ الاحتياطي والمزيد',
                      'Notifications, sharing, backup and more',
                    ),
                  ),
                  trailing: Icon(
                    isArabic
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onTap: () => showAthaarMoreSheet(context),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _t(
                  context,
                  'أثَر — رفيق رحلتك اليومية',
                  'Athaar — a companion for your daily journey',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueReadingCard extends StatelessWidget {
  const _ContinueReadingCard({
    required this.loading,
    required this.subtitle,
    required this.onTap,
    required this.label,
    required this.actionLabel,
  });

  final bool loading;
  final String subtitle;
  final VoidCallback? onTap;
  final String label;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AthaarColors.forest,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            PositionedDirectional(
              end: -24,
              top: -34,
              child: Icon(
                Icons.auto_awesome,
                size: 180,
                color: Colors.white.withValues(alpha: 0.045),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.menu_book_rounded,
                        color: AthaarColors.sand,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_outward_rounded,
                        color: AthaarColors.sand,
                        size: 19,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'اقْرَأْ وَارْتَقِ',
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.tonalIcon(
                      onPressed: onTap,
                      style: FilledButton.styleFrom(
                        backgroundColor: AthaarColors.sand,
                        foregroundColor: AthaarColors.forestDeep,
                      ),
                      icon: loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_arrow_rounded),
                      label: Text(actionLabel),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 142,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: tint, size: 23),
                ),
                const Spacer(),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
