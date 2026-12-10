import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: const AthaarBackButton(),
      title: const Text('مركز التنزيلات'),
    ),
    body: AthaarPageBody(
      maxWidth: 760,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'المحتوى الأساسي للقرآن والأذكار مضمّن ويعمل دون اتصال من أول تشغيل. التنزيلات هنا للموارد الإضافية الاختيارية فقط.',
            style: TextStyle(height: 1.6),
          ),
          const SizedBox(height: 16),
          _PackTile(
            icon: Icons.menu_book_outlined,
            title: 'تفسير الوجيز',
            description: 'حزمة تفسير اختيارية · نحو 27.6 MB',
            onTap: () => context.push<void>('/quran/study/1/1?tab=0'),
          ),
          _PackTile(
            icon: Icons.translate_rounded,
            title: 'ترجمات QuranEnc',
            description: 'اختر الترجمة ثم نزّل محتواها للاستخدام دون اتصال.',
            onTap: () => context.push<void>('/quran/study/1/1?tab=1'),
          ),
          _PackTile(
            icon: Icons.headphones_rounded,
            title: 'التلاوات الصوتية',
            description: 'تنزيل تلاوات القارئ والسور التي تختارها.',
            onTap: () => context.push<void>('/quran/study/1/1?tab=2'),
          ),
          _PackTile(
            icon: Icons.graphic_eq_rounded,
            title: 'محرك التسميع Sherpa-ONNX',
            description: 'نموذج اختياري · نحو 36 MB، يعمل محلياً بعد تجهيزه.',
            onTap: () => context.push<void>('/tasmi'),
          ),
        ],
      ),
    ),
  );
}

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Text(description),
      ),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    ),
  );
}
