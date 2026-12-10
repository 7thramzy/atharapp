import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

abstract final class AthaarSpacing {
  static const page = 16.0;
  static const section = 20.0;
  static const item = 10.0;
}

class AthaarPageBody extends StatelessWidget {
  const AthaarPageBody({
    required this.child,
    this.maxWidth = 920,
    this.expandHeight = false,
    super.key,
  });
  final Widget child;
  final double maxWidth;
  final bool expandHeight;
  @override
  Widget build(BuildContext context) {
    if (expandHeight) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth.clamp(0.0, maxWidth).toDouble()
              : maxWidth;
          return Center(
            child: SizedBox(
              width: width,
              height: constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : null,
              child: child,
            ),
          );
        },
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

class AthaarSectionHeader extends StatelessWidget {
  const AthaarSectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        top: AthaarSpacing.section,
        bottom: AthaarSpacing.item,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class AthaarActionTile extends StatelessWidget {
  const AthaarActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.enabled = true,
    super.key,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        enabled: enabled,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 3,
        ),
        leading: ExcludeSemantics(child: Icon(icon, color: colors.primary)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing:
            trailing ??
            ExcludeSemantics(
              child: Icon(
                rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              ),
            ),
        onTap: enabled ? onTap : null,
      ),
    );
  }
}

class AthaarSectionCard extends StatelessWidget {
  const AthaarSectionCard({
    required this.title,
    required this.icon,
    required this.child,
    super.key,
  });
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(child: Icon(icon, color: colors.primary)),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class AthaarEmptyState extends StatelessWidget {
  const AthaarEmptyState({
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
    super.key,
  });
  final String title;
  final String message;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(icon, size: 42, color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class AthaarMessageCard extends StatelessWidget {
  const AthaarMessageCard({
    required this.message,
    this.isError = false,
    this.selectable = false,
    super.key,
  });

  final String message;
  final bool isError;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodyMedium;
    return Card(
      color: isError ? colors.errorContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: selectable
            ? SelectableText(message, style: style)
            : Text(message, textAlign: TextAlign.center, style: style),
      ),
    );
  }
}

class AthaarLoadingState extends StatelessWidget {
  const AthaarLoadingState({this.label, super.key});
  final String? label;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (label != null) ...[
          const SizedBox(height: 12),
          Text(label!, textAlign: TextAlign.center),
        ],
      ],
    ),
  );
}

/// Explicit RTL-aware back affordance for secondary routes. If a screen
/// was opened directly (without a back stack), return safely to Home.
class AthaarBackButton extends StatelessWidget {
  const AthaarBackButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'رجوع',
    icon: const Icon(Icons.arrow_back_rounded),
    onPressed: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    },
  );
}

class AthaarNavigationBar extends StatelessWidget {
  const AthaarNavigationBar({required this.selectedIndex, super.key});
  final int selectedIndex;

  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: selectedIndex < 0
        ? 0
        : (selectedIndex > 2 ? 2 : selectedIndex),
    onDestinationSelected: (index) {
      if (index == 0) {
        context.go('/');
      } else if (index == 1) {
        context.go('/quran');
      } else {
        showAthaarMoreSheet(context);
      }
    },
    destinations: const [
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'الرئيسية',
      ),
      NavigationDestination(
        icon: Icon(Icons.menu_book_outlined),
        selectedIcon: Icon(Icons.menu_book_rounded),
        label: 'القرآن',
      ),
      NavigationDestination(
        icon: Icon(Icons.grid_view_outlined),
        selectedIcon: Icon(Icons.grid_view_rounded),
        label: 'المزيد',
      ),
    ],
  );
}

void showAthaarMoreSheet(
  BuildContext context, {
  int initialSurah = 1,
  int initialAyah = 1,
}) {
  final items = <(IconData, String, String)>[
    (Icons.spa_outlined, 'الأذكار', '/adhkar'),
    (Icons.auto_stories_outlined, 'الحفظ والمراجعة', '/memorization'),
    (Icons.graphic_eq_rounded, 'التسجيل الصوتي', '/audio-capture'),
    (Icons.mic_rounded, 'التسميع الآلي', '/tasmi'),
    (Icons.download_for_offline_outlined, 'مركز التنزيلات', '/downloads'),
    (Icons.bookmarks_outlined, 'علاماتي', '/quran/bookmarks'),
    (Icons.insights_outlined, 'أثري الشخصي', '/impact'),
    (Icons.notifications_outlined, 'الإشعارات', '/notifications'),
    (Icons.alarm_outlined, 'التذكيرات', '/reminders'),
    (
      Icons.share_outlined,
      'مشاركة آخر آية',
      '/share-ayah/$initialSurah/$initialAyah',
    ),
    (Icons.settings_outlined, 'الإعدادات', '/settings'),
    (Icons.info_outline_rounded, 'عن أثَر والمصادر', '/about'),
  ];

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'كل أدوات أثَر',
              style: Theme.of(sheetContext).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.95,
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                final colors = Theme.of(context).colorScheme;
                return Material(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(context.push<void>(item.$3));
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.$1, color: colors.primary, size: 25),
                          const SizedBox(height: 8),
                          Text(
                            item.$2,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
