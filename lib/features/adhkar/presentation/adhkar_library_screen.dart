import 'dart:async';

import 'package:athaar/features/adhkar/data/adhkar_library_repository.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AdhkarLibraryScreen extends ConsumerStatefulWidget {
  const AdhkarLibraryScreen({super.key});

  @override
  ConsumerState<AdhkarLibraryScreen> createState() =>
      _AdhkarLibraryScreenState();
}

class _AdhkarLibraryScreenState extends ConsumerState<AdhkarLibraryScreen> {
  List<Map<String, Object?>> _items = const [];
  List<Map<String, Object?>> _categories = const [];
  String _selectedCategory = 'morning';
  bool _favoritesOnly = false;
  String _searchQuery = '';
  bool _loading = true;
  String? _error;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final repository = ref.read(adhkarLibraryRepositoryProvider);
      if (!_seeded) {
        await repository.ensureCuratedLibrarySeeded();
        _seeded = true;
      }
      final items = await repository.listAdhkar();
      final categories = await repository.listCategories();
      if (!mounted) {
        return;
      }
      setState(() {
        _items = items;
        _categories = categories;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _increment(String id) async {
    await ref.read(adhkarLibraryRepositoryProvider).increment(id);
    await _load();
  }

  Future<void> _favorite(String id) async {
    await ref.read(adhkarLibraryRepositoryProvider).toggleFavorite(id);
    await _load();
  }

  Future<void> _addPersonalAdhkar() async {
    final textController = TextEditingController();
    final countController = TextEditingController(text: '1');
    final sourceController = TextEditingController();
    final values = await showDialog<(String, int, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة ذكر شخصي'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textController,
                autofocus: true,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'نص الذكر',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: countController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'العدد المستهدف',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: sourceController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'المرجع أو المصدر',
                  hintText:
                      'اكتب المرجع كما هو؛ لن يعتبره التطبيق موثقاً تلقائياً',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final count = int.tryParse(countController.text.trim());
              if (textController.text.trim().isEmpty ||
                  sourceController.text.trim().isEmpty ||
                  count == null ||
                  count < 1 ||
                  count > 10000) {
                return;
              }
              Navigator.of(dialogContext).pop((
                textController.text.trim(),
                count,
                sourceController.text.trim(),
              ));
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    textController.dispose();
    countController.dispose();
    sourceController.dispose();
    if (values == null) return;
    try {
      await ref
          .read(adhkarLibraryRepositoryProvider)
          .createPersonalAdhkar(
            textArabic: values.$1,
            targetCount: values.$2,
            sourceReference: values.$3,
          );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضيف الذكر إلى قسم أذكاري الشخصي')),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _items.where((item) {
      final categoryMatches =
          _selectedCategory == 'all' ||
          item['category_id'] == _selectedCategory;
      final favoriteMatches = !_favoritesOnly || item['favorite'] == true;
      return categoryMatches &&
          favoriteMatches &&
          adhkarItemMatchesSearch(item, _searchQuery);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: const Text('الأذكار والأوراد'),
        actions: [
          IconButton(
            tooltip: 'إضافة ذكر شخصي',
            onPressed: _addPersonalAdhkar,
            icon: const Icon(Icons.add_circle_outline),
          ),
          IconButton(
            tooltip: _favoritesOnly ? 'عرض الكل' : 'المفضلة',
            onPressed: () => setState(() => _favoritesOnly = !_favoritesOnly),
            icon: Icon(_favoritesOnly ? Icons.favorite : Icons.favorite_border),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: AthaarEmptyState(
                title: 'تعذر تحميل الأذكار',
                message: _error!,
                icon: Icons.error_outline_rounded,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [Color(0xFF153E38), Color(0xFF28685A)],
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'وِردك اليومي',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'قليلٌ دائم، خيرٌ من كثيرٍ منقطع',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.6,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'ابدأ بما تيسر، وتابع تقدمك بهدوء.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('adhkar-search-field'),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: const InputDecoration(
                    hintText: 'ابحث في الذكر أو الفئة أو المصدر',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'اختر قسم الأذكار',
                    prefixIcon: Icon(Icons.category_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: 'all',
                      child: Text('كل الأذكار'),
                    ),
                    ..._categories.map((category) {
                      final id = category['id'] as String;
                      return DropdownMenuItem<String>(
                        value: id,
                        child: Text(category['name'] as String),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedCategory = value;
                      if (value != 'all') _favoritesOnly = false;
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (_favoritesOnly)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('الأذكار المفضلة'),
                  ),
                if (visible.isEmpty)
                  AthaarEmptyState(
                    title: 'لا توجد أذكار هنا بعد',
                    message: _searchQuery.trim().isEmpty
                        ? 'جرّب قسمًا آخر أو ألغِ تصفية المفضلة.'
                        : 'لم نجد ذكرًا يطابق عبارة البحث.',
                    icon: Icons.spa_outlined,
                  ),
                ...visible.map((item) {
                  final count = item['count'] as int;
                  final target = item['target'] as int;
                  final verified = item['verified'] == true;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item['category'] as String,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              ),
                              if (verified)
                                const Tooltip(
                                  message: 'النص من مصدر موثق؛ راجع حول أثَر ومصادره',
                                  child: Icon(
                                    Icons.verified_outlined,
                                    size: 18,
                                    color: Color(0xFF28745B),
                                  ),
                                ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _favorite(item['id'] as String),
                                icon: Icon(
                                  item['favorite'] == true
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: item['favorite'] == true
                                      ? Colors.redAccent
                                      : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item['text'] as String,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  height: 2.0,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            item['source'] as String,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LinearProgressIndicator(
                              minHeight: 6,
                              value: (count / target).clamp(0.0, 1.0),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('$count / $target'),
                              FilledButton.tonalIcon(
                                onPressed:
                                    canIncrementAdhkar(
                                      count: count,
                                      target: target,
                                    )
                                    ? () => _increment(item['id'] as String)
                                    : null,
                                icon: const Icon(Icons.add),
                                label: const Text('تسبيح'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Text(
                  'تُعرض الأذكار من حصن المسلم مع نسبة المصدر. تُحفظ البيانات محلياً لتعمل المكتبة دون اتصال بعد الاستيراد الأول.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }
}
