import 'dart:async';

import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/design_system/text_scale_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/core/notifications/notification_admin_access.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Center(
          child: Text(
            'الإعدادات',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        children: [
          _SectionCard(
            title: 'اللغة',
            icon: Icons.language_rounded,
            child: Column(
              children: [
                RadioGroup<String>(
                  groupValue: locale.languageCode,
                  onChanged: (value) {
                    if (value != null) {
                      ref
                          .read(localeProvider.notifier)
                          .setLocale(Locale(value));
                    }
                  },
                  child: const Column(
                    children: [
                      RadioListTile<String>(
                        value: 'ar',
                        title: Text('العربية'),
                      ),
                      Divider(height: 1),
                      RadioListTile<String>(
                        value: 'en',
                        title: Text('English'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'المظهر',
            icon: Icons.palette_outlined,
            child: Column(
              children: [
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('النظام'),
                      ),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('فاتح'),
                      ),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('داكن'),
                      ),
                    ),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (selection) => ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(selection.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'تنزيل التطبيق',
            icon: Icons.download_rounded,
            child: const Text(
              'روابط النسخ التجريبية أزيلت من واجهة المستخدم. ستظهر روابط Android وWindows وiPhone هنا بعد اعتماد ملفات إنتاج موقعة وثابتة.',
            ),
          ),
          const SizedBox(height: 14),
          _SettingsRow(
            icon: Icons.text_fields_rounded,
            title: 'الخط وحجم النص',
            onTap: () => _showTextScaleDialog(context, ref),
          ),
          _SettingsRow(
            icon: Icons.notifications_none_rounded,
            title: 'الإشعارات والتذكيرات',
            onTap: () => context.push('/notifications'),
          ),
          const _AdminNotificationsEntry(),
          _SettingsRow(
            icon: Icons.verified_user_outlined,
            title: 'الخصوصية والأمان',
            onTap: () => _showInfo(
              context,
              'معلومات البيانات',
              'الملاحظات والإشارات والتقدم الشخصي تُحفظ محلياً ولا تُرسل إلى خوادم أثَر. عند فتح شاشة الدراسة، يجلب التطبيق تلقائياً التفسير وقائمة الترجمات والترجمة الافتراضية وقائمة القرّاء من jsDelivr وQuranEnc وAlQuran Cloud. عند تشغيل التلاوة أو تنزيل السورة، يتصل بخوادم الصوت لجلب التسجيل. قد تستقبل هذه الخدمات عنوان IP وبيانات الطلب ورقم السورة والآية أو إصدار القارئ المطلوب. لا تتضمن هذه الطلبات ملاحظاتك أو تقدم الحفظ. ملفات التلاوة المنزلة تحفظ في مساحة التطبيق الخاصة ويمكن حذفها من شاشة الصوت. لا يوجد حالياً حساب أو مزامنة سحابية. سياسة الخصوصية النهائية لم تُنشر بعد.',
            ),
          ),
          _SettingsRow(
            icon: Icons.info_outline_rounded,
            title: 'حول التطبيق والمصادر',
            onTap: () => context.push('/about'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF203B36) : const Color(0xFFE1EEDC),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.shield_rounded,
                    color: dark
                        ? AthaarColors.darkSuccess
                        : const Color(0xFF28745B),
                    size: 30,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'أثَر — مصادر موثقة\nالنص القرآني المرجعي محفوظ دون تعديل',
                    style: TextStyle(
                      color: colors.onSurface,
                      height: 1.6,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 3,
        onDestinationSelected: (i) {
          const paths = ['/', '/impact', '/memorization', '/settings'];
          if (i != 3) context.go(paths[i]);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'إنجازاتي',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_rounded),
            label: 'الحفظ',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }


  static Future<void> _showTextScaleDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    var selected = ref.read(textScaleProvider);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('حجم النص'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'معاينة لحجم النص',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 18),
              Slider(
                value: selected
                    .clamp(
                      TextScaleController.minScale,
                      TextScaleController.maxScale,
                    )
                    .toDouble(),
                min: TextScaleController.minScale,
                max: TextScaleController.maxScale,
                divisions: 13,
                label: '${(selected * 100).round()}%',
                onChanged: (value) {
                  setDialogState(() => selected = value);
                  ref.read(textScaleProvider.notifier).setScale(value);
                },
              ),
              Text(
                '${(selected * 100).round()}٪',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'يتغير حجم النص في التطبيق كله، ويمكنك تعديله في أي وقت.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setDialogState(() => selected = 1.0);
                ref.read(textScaleProvider.notifier).setScale(1.0);
              },
              child: const Text('إعادة الضبط'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('تم'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _showInfo(
    BuildContext context,
    String title,
    String message,
  ) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إغلاق'),
        ),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(child: Icon(icon, color: primary)),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ExcludeSemantics(child: Icon(icon, color: primary)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: ExcludeSemantics(
          child: Icon(
            isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

/// The admin destination is not rendered for regular or anonymous app users.
class _AdminNotificationsEntry extends StatefulWidget {
  const _AdminNotificationsEntry();

  @override
  State<_AdminNotificationsEntry> createState() =>
      _AdminNotificationsEntryState();
}

class _AdminNotificationsEntryState extends State<_AdminNotificationsEntry> {
  bool _allowed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkAccess());
  }

  Future<void> _checkAccess() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) {
        return;
      }
      final token = await user.getIdTokenResult(true);
      final allowed = canManageNotificationUi(token.claims);
      if (mounted) {
        setState(() => _allowed = allowed);
      }
    } catch (_) {
      // Fail closed: do not render an admin-only destination.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) {
      return const SizedBox.shrink();
    }
    return _SettingsRow(
      icon: Icons.admin_panel_settings_outlined,
      title: 'إدارة إشعارات أثَر',
      onTap: () => context.push('/admin/notifications'),
    );
  }
}
