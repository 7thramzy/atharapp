import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _tanzilUrl = 'https://tanzil.net/docs/Text_License';
  static const _qcfUrl = 'https://github.com/hussein12347/qcf_quran_plus';
  static const _kfgqpcUrl = 'https://qurancomplex.gov.sa/mushaf-printing';
  static const _tafsirUrl =
      'https://github.com/yamanamr/quran-tafsir-jami-wajiz/blob/main/LICENSE';
  static const _quranEncUrl = 'https://quranenc.com/en/home/about/conditions';
  static const _audioTermsUrl = 'https://alquran.cloud/terms-and-conditions';

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر فتح رابط المصدر.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final dark = theme.brightness == Brightness.dark;
    final successColor = dark ? AthaarColors.darkSuccess : AthaarColors.success;
    final warningColor = dark ? AthaarColors.darkWarning : AthaarColors.warning;
    return Scaffold(
      appBar: AppBar(title: const Text('حول أثَر ومصادره')),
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
              'تطبيق للقراءة والذكر والحفظ والتعلّم، مع إبقاء التقدّم الشخصي على الجهاز قدر الإمكان.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 18),
            _SourceCard(
              title: 'نص القرآن الكريم — Tanzil Uthmani v1.1',
              status: 'معتمد للنص العربي المعروض دون تعديل',
              statusColor: successColor,
              description: 'المصدر المرجعي للنص العربي داخل أثَر هو مشروع Tanzil، رواية/رسم Uthmani، الإصدار 1.1. حجم ملف المصدر 1,384,612 بايت، وبصمة SHA-256: 4b91f9e6e8ac645d039e4ed85b3be492e795232a31cd22d668ac58238722e26f. يجب إبقاء النص كما ورد، ونسبه إلى Tanzil Project، وإظهار رابط المصدر. أي تطبيع للبحث يجب أن يكون منفصلاً عن النص القرآني الأصلي.',
              attribution: 'Tanzil Project · Uthmani v1.1 · CC BY 3.0 مع شروط Tanzil الإضافية',
              onOpen: () => _open(context, _tanzilUrl),
            ),
            _SourceCard(
              title: 'عرض المصحف — qcf_quran_plus 0.1.1',
              status: 'المجمع يجيز استخدام نسخته الرقمية في البرمجيات؛ مطابقة أصول الحزمة تحتاج إثباتاً',
              statusColor: warningColor,
              description: 'تستخدم أثَر الحزمة qcf_quran_plus 0.1.1 لعرض مصحف حفص ذي الصفحات الـ604. يعلن مجمع الملك فهد رسمياً إتاحة نسخته الرقمية برواية حفص للاستخدام في البرامج الحاسوبية والنشر الرقمي، مجاناً وداخل المملكة وخارجها. هذا الإذن يخص النسخة الرقمية الصادرة من المجمع؛ أما ملفات الخطوط وبيانات الصفحات المرفقة داخل إصدار الحزمة فيجب مطابقة مصدرها ونسختها مع الأصول الرسمية قبل الجزم بأنها هي نفسها المشمولة بالإذن. رخصة MIT تخص كود الحزمة ولا تمنح وحدها حقوق الأصول. نعرض هذه الحدود بوضوح ولا ننسب الحزمة إلى المجمع على أنها حزمة رسمية. يظل نص Tanzil هو المرجع العربي المستقل ولا يُعدّل بواسطة محرك العرض.',
              attribution: 'qcf_quran_plus 0.1.1 · مستودع المطوّر · إذن المجمع للنسخة الرقمية الرسمية',
              onOpen: () => _open(context, _qcfUrl),
              onOpenSecondary: () => _open(context, _kfgqpcUrl),
              secondaryLabel: 'الموقع الرسمي لمجمع الملك فهد',
            ),
            _SourceCard(
              title: 'الأذكار والأوراد — OpenDua / حصن المسلم v0.0.4',
              status: 'مُدمج محلياً بعد أول تنزيل ناجح؛ متاح دون اتصال بعد الاستيراد',
              statusColor: successColor,
              description: 'تعتمد مكتبة الأذكار على بيانات OpenDua المبنية على حصن المسلم لسعيد بن علي بن وهف القحطاني. يضم الإصدار 267 مدخلاً ضمن 132 باباً؛ يستورد أثَر النصوص العربية القابلة للقراءة ويخزنها في قاعدة Drift المحلية. لا يستخدم التطبيق تسجيلات OpenDua الصوتية حالياً. يشمل الإصدار جميع الأبواب، بما فيها باب الدعاء الخاص بالحياة الزوجية، مع عرض نص الدعاء العربي دون تفاصيل غير لازمة. لا يدّعي OpenDua ملكية النصوص الدينية الأصلية.',
              attribution: 'OpenDua dataset v0.0.4 (https://opendua.org), by Ihsan Labs at the Human Development Fund. Based on Hisn al-Muslim by Sa\'id ibn Ali ibn Wahf al-Qahtani. OpenDua editorial text, dataset structure and the recitation by Muhammad Jumah are licensed CC BY 4.0. OpenDua makes no ownership claim over the underlying religious texts.',
              onOpen: () => _open(context, 'https://opendua.org/licence/data'),
              onOpenSecondary: () =>
                  _open(context, 'https://opendua.org/v0.0.4/catalogue.json'),
              secondaryLabel: 'ملف البيانات',
            ),
            _SourceCard(
              title: 'التفسير — الجامع الوجيز',
              status: 'يُعرض من المصدر دون تعديل',
              statusColor: successColor,
              description: 'الجامع الوجيز في تفسير آي الكتاب العزيز، تأليف الشيخ الدكتور أيمن فاتح آل عامر. النسخة المستخدمة مثبتة عند spa5k/tafsir_api v1.2.3. النص يُعرض حرفياً مع نسبة المؤلف والمصدر، ولا يُعاد صياغته أو تعديله.',
              attribution: 'Dr. Ayman Fathih Al-Amer · CC BY-ND 4.0 · v1.2.3',
              onOpen: () => _open(context, _tafsirUrl),
            ),
            _SourceCard(
              title: 'ترجمات معاني القرآن — QuranEnc',
              status: 'اتصال مباشر؛ الحقوق حسب كل طبعة',
              statusColor: warningColor,
              description: 'تُحمّل قائمة الترجمات والنصوص والحواشي عند طلبها من QuranEnc. يُعرض اسم الطبعة وإصدارها ووصفها كما يقدّمها الناشر. لا يعني توفر الترجمة أن كل الترجمات لها رخصة واحدة، ولا تُضمّن قاعدة ترجمات كاملة دون مراجعة رخصة كل طبعة.',
              attribution: 'QuranEnc · Attribution and edition terms apply',
              onOpen: () => _open(context, _quranEncUrl),
            ),
            _SourceCard(
              title: 'التلاوات — AlQuran Cloud / Islamic Network',
              status: 'بث مباشر وتنزيل يطلبه المستخدم للاستماع الشخصي/التعليمي',
              statusColor: successColor,
              description: 'يمكن للمستخدم تشغيل التلاوة عبر الإنترنت أو تنزيل ملف السورة إلى مساحة أثَر الخاصة على جهازه للاستماع دون اتصال. لا يرفع التطبيق الملفات ولا يعيد استضافتها ولا يتيح تصديرها من مساحة التطبيق. حقوق التسجيل تبقى للقارئ أو صاحب الحق؛ يجب إظهار اسم القارئ والمصدر، وحذف الملف إذا سُحبت إتاحته. يجب مراجعة الشروط مجدداً قبل أي اشتراك أو إعلان أو نشاط تجاري.',
              attribution: 'AlQuran Cloud / Islamic Network · Reciter retains recording copyright',
              onOpen: () => _open(context, _audioTermsUrl),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'تنويه مهم: توثيق المصدر والرخصة لا يعني امتلاك أثَر للمحتوى. عند تغيّر المصدر أو شروطه أو سحب الإذن، قد يتم إيقاف المورد أو حذفه من التطبيق. النص القرآني المرجعي لا يُحرّف ولا يُعاد تحريره.',
                  style: textTheme.bodyMedium?.copyWith(height: 1.7),
                ),
              ),
            ),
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
    required this.title,
    required this.status,
    required this.statusColor,
    required this.description,
    required this.attribution,
    required this.onOpen,
    this.onOpenSecondary,
    this.secondaryLabel,
  });

  final String title;
  final String status;
  final Color statusColor;
  final String description;
  final String attribution;
  final VoidCallback onOpen;
  final VoidCallback? onOpenSecondary;
  final String? secondaryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_outlined, size: 18, color: statusColor),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    status,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
            ),
            const SizedBox(height: 8),
            Text(
              attribution,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('الرخصة / المصدر'),
                  ),
                  if (onOpenSecondary != null)
                    TextButton(
                      onPressed: onOpenSecondary,
                      child: Text(secondaryLabel ?? 'مصدر إضافي'),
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
