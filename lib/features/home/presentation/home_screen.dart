import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
