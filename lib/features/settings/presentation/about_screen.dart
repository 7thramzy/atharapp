import 'package:athaar/core/content/content_distribution_manifest.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر فتح رابط المصدر.')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر فتح رابط المصدر.')));
      }
    }
  }

  ({String label, Color color, IconData icon}) _policyBadge(
    ContentDistributionClass distributionClass, {
    required bool dark,
    required Color primaryColor,
  }) {
    final successColor = dark ? AthaarColors.darkSuccess : AthaarColors.success;
    final warningColor = dark ? AthaarColors.darkWarning : AthaarColors.warning;
    final blockedColor = dark ? const Color(0xFFFF8A80) : AthaarColors.error;
    final onlineColor = primaryColor;

    return switch (distributionClass) {
      ContentDistributionClass.bundledOffline => (
        label: 'مضمّن دون إنترنت',
        color: successColor,
        icon: Icons.offline_pin_outlined,
      ),
      ContentDistributionClass.userDownloadedOffline => (
        label: 'تنزيل يطلبه المستخدم (متاح دون إنترنت بعد التنزيل)',
        color: onlineColor,
        icon: Icons.download_for_offline_outlined,
      ),
      ContentDistributionClass.onlineOnly => (
        label: 'عبر الإنترنت فقط — لا يوجد حفظ دون اتصال',
        color: warningColor,
        icon: Icons.cloud_outlined,
      ),
      ContentDistributionClass.onlineWithLocalCache => (
        label: 'عبر الإنترنت مع حفظ مؤقت محدد',
        color: warningColor,
        icon: Icons.cloud_outlined,
      ),
      ContentDistributionClass.approvedNotIntegrated => (
        label: 'الحقوق واضحة — لم يُدمج الملف بعد',
        color: warningColor,
        icon: Icons.verified_outlined,
      ),
      ContentDistributionClass.blocked => (
        label: 'محجوب للتوزيع العام / بانتظار توثيق الحقوق',
        color: blockedColor,
        icon: Icons.block_outlined,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final dark = theme.brightness == Brightness.dark;
    final isEnglish =
        Localizations.maybeLocaleOf(context)?.languageCode == 'en';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: const Text('حول أثَر ومصادره'),
      ),
      body: AthaarPageBody(
        maxWidth: 860,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'أثَر',
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'تطبيق للقراءة والذكر والحفظ والتعلّم، يعتمد على التضمين المحلي للمصادر المرخصة، ويفصل بوضوح بين المضمّن دون إنترنت، والتنزيل الخاص الذي يطلبه المستخدم، والمحتوى المتصل بالشبكة، والموارد المحجوبة.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 18),
            for (final resource in kAthaarContentResources)
              _SourceCard(
                policy: resource,
                badge: _policyBadge(
                  resource.distributionClass,
                  dark: dark,
                  primaryColor: theme.colorScheme.primary,
                ),
                isEnglish: isEnglish,
                onOpen: () => _open(context, resource.sourceUrl),
              ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'تنويه مهم: توثيق المصدر والرخصة لا يعني امتلاك أثَر للمحتوى أو صلاحية التوزيع التجاري دون إذن صريح. عند تغيّر المصدر أو شروطه أو سحب الإذن، يُوقف المورد أو يُحذف. النص القرآني المرجعي لا يُحرّف ولا يُعاد تحريره.',
                  style: textTheme.bodyMedium?.copyWith(height: 1.7),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Athaar',
                applicationVersion: '0.3.0',
              ),
              icon: const Icon(Icons.gavel_outlined),
              label: const Text('عرض جميع رخص المكتبات مفتوحة المصدر'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.policy,
    required this.badge,
    required this.isEnglish,
    required this.onOpen,
  });

  final ContentResourcePolicy policy;
  final ({String label, Color color, IconData icon}) badge;
  final bool isEnglish;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: ValueKey('about_source_${policy.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEnglish ? policy.titleEn : policy.titleAr,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(badge.icon, size: 18, color: badge.color),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    badge.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: badge.color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'المصدر: ${policy.sourceName} · الإصدار: ${policy.editionOrVersion}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'الرخصة / الشروط: ${policy.licenseIdentifier}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              policy.limitations,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
            ),
            const SizedBox(height: 8),
            Text(
              policy.attribution,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (policy.sha256 != null) ...[
              const SizedBox(height: 6),
              SelectableText(
                'SHA-256: ${policy.sha256}',
                textDirection: TextDirection.ltr,
                style: theme.textTheme.bodySmall,
              ),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('الرخصة / المصدر'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
