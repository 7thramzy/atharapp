import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/design_system/text_scale_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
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
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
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
      body: AthaarPageBody(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            AthaarSectionCard(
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
            AthaarSectionCard(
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
            AthaarSectionCard(
              title: 'تنزيل التطبيق',
              icon: Icons.download_rounded,
              child: const Text(
                'روابط النسخ التجريبية أزيلت من واجهة المستخدم. ستظهر روابط Android وWindows وiPhone هنا بعد اعتماد ملفات إنتاج موقعة وثابتة.',
              ),
            ),
            const SizedBox(height: 14),
            AthaarActionTile(
              icon: Icons.text_fields_rounded,
              title: 'الخط وحجم النص',
              onTap: () => _showTextScaleDialog(context, ref),
            ),
            AthaarActionTile(
              icon: Icons.alarm_rounded,
              title: 'التذكيرات المحلية للأذكار والورد',
              subtitle: 'تعمل دون إنترنت مع تحديد الوقت والأيام',
              onTap: () => context.push('/reminders'),
            ),
            AthaarActionTile(
              icon: Icons.notifications_none_rounded,
              title: 'الإشعارات والتذكيرات',
              subtitle: 'تذكيرات محلية وإعلانات الإدارة المباشرة الاختيارية',
              onTap: () => context.push('/notifications'),
            ),
            AthaarActionTile(
              icon: Icons.backup_outlined,
              title: 'النسخ الاحتياطي والاستعادة',
              subtitle: 'تصدير واستعادة وتصفير بياناتك محلياً',
              onTap: () => context.push('/settings/backup'),
            ),
            AthaarActionTile(
              icon: Icons.admin_panel_settings_outlined,
              title: 'إدارة إشعارات أثَر',
              subtitle: 'دخول مخصص لفريق الإدارة لإرسال التنبيهات',
              onTap: () => context.push('/admin/notifications'),
            ),
            AthaarActionTile(
              icon: Icons.verified_user_outlined,
              title: 'الخصوصية والأمان',
              onTap: () => _showInfo(
                context,
                'معلومات البيانات',
                'لا يتطلب أثَر للمستخدم العادي حساباً أو تسجيل دخول أو مزامنة سحابية. تُحفظ الملاحظات والإشارات والتقدم الشخصي في قاعدة بيانات محلية على جهازك. لا يرسل التطبيق نشاط القراءة أو الحفظ أو الأذكار إلى خوادم. عند تفعيل إشعارات الإدارة المباشرة اختيارياً، يستخدم Firebase Cloud Messaging معرّفاً تقنياً للتطبيق واشتراكاً في قناة بث مشتركة لإيصال الرسائل؛ لا يرتبط ذلك بحساب أو بنشاط القراءة والتقدم، ويمكن إيقافه من إعدادات الإشعارات. بعض مصادر التفسير والترجمات والتلاوات قد تتطلب اتصالاً عند طلب فتحها أو تشغيلها أو تنزيلها؛ وقد تستقبل تلك الخدمات عنوان IP وبيانات المورد المطلوب. تحفظ التنزيلات المسموح بها في مساحة التطبيق الخاصة ويمكن حذفها من الجهاز. النسخ الاحتياطي والاستعادة يتمان باختيارك لملف محلي. سياسة الخصوصية النهائية لم تُنشر بعد.',
              ),
            ),
            AthaarActionTile(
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
