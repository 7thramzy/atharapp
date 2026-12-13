import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/sharing/athaar_share_card_service.dart';
import 'package:athaar/features/quran/presentation/surah_basmala_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

String _t(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class QuranScreen extends ConsumerStatefulWidget {
  const QuranScreen({super.key});
  @override
  ConsumerState<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends ConsumerState<QuranScreen> {
  final _search = TextEditingController();
  List<Map<String, Object?>> _results = [];
  List<Map<String, Object?>> _surahs = [];
  Map<String, Object?>? _sourceManifest;
  bool _loading = true;
  bool _searchStarted = false;
  bool _searchLoading = false;
  bool _searchError = false;
  int _searchRequestId = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = ref.read(athaarFeatureStoreProvider);
      final rows = await store.listSurahs();
      final sourceManifest = await store.quranManifest;
      if (mounted) {
        setState(() {
          _surahs = rows;
          _sourceManifest = sourceManifest;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _t(
            context,
            'تعذر تحميل بيانات القرآن. تحقق من توفر المحتوى ثم حاول مرة أخرى.',
            'Could not load Quran data. Check that content is available and try again.',
          );
          _loading = false;
        });
      }
    }
  }

  Future<void> _showSourceInfo() async {
    final manifest =
        _sourceManifest ??
        await ref.read(athaarFeatureStoreProvider).quranManifest;
    if (!mounted || manifest == null) return;
    final sourceUrl = manifest['source_url'] as String? ?? 'https://tanzil.net';
    final licenseNotice = manifest['license_notice'] as String? ?? '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _t(context, 'مصدر النص والترخيص', 'Text source and license'),
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            '${manifest['source']}\n${manifest['edition']} — ${manifest['version']}\n$sourceUrl\n\n$licenseNotice',
            textDirection: TextDirection.ltr,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(_t(context, 'إغلاق', 'Close')),
          ),
        ],
      ),
    );
  }

  Future<void> _find(String value) async {
    final query = value.trim();
    final requestId = ++_searchRequestId;
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _results = [];
          _searchStarted = false;
          _searchLoading = false;
          _searchError = false;
        });
      }
      return;
    }
    setState(() {
      _searchStarted = true;
      _searchLoading = true;
      _searchError = false;
    });
    try {
      final rows = await ref
          .read(athaarFeatureStoreProvider)
          .searchAyahs(query);
      if (mounted && requestId == _searchRequestId) {
        setState(() {
          _results = rows;
          _searchLoading = false;
        });
      }
    } catch (_) {
      if (mounted && requestId == _searchRequestId) {
        setState(() {
          _results = [];
          _searchLoading = false;
          _searchError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.read(athaarFeatureStoreProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: Text(_t(context, 'القرآن الكريم', 'The Quran')),
        actions: [
          IconButton(
            tooltip: _t(
              context,
              'مصدر النص والترخيص',
              'Text source and license',
            ),
            icon: const Icon(Icons.info_outline),
            onPressed: _showSourceInfo,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _loading = true;
                          _error = null;
                        });
                        unawaited(_load());
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text(_t(context, 'إعادة المحاولة', 'Try again')),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(
                      value: 'mushaf',
                      icon: Icon(Icons.menu_book_rounded),
                      label: Text('صفحات المصحف'),
                    ),
                    ButtonSegment<String>(
                      value: 'text',
                      icon: Icon(Icons.format_list_bulleted_rounded),
                      label: Text('قائمة الآيات'),
                    ),
                  ],
                  selected: const {'text'},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) async {
                    if (selection.contains('text')) {
                      final saved = await store.getReadingPosition();
                      await store.saveReadingPosition(
                        saved?.surahNumber ?? 1,
                        saved?.ayahNumber ?? 1,
                        readingMode: 'downloaded_text',
                      );
                      if (!context.mounted) return;
                      await context.push<void>(
                        '/quran/text?surah=${saved?.surahNumber ?? 1}&ayah=${saved?.ayahNumber ?? 1}',
                      );
                      return;
                    }
                    if (!selection.contains('mushaf')) return;
                    await store.db.saveMetadata(
                      key: 'quran_display_mode',
                      value: 'mushaf',
                    );
                    if (!context.mounted) return;
                    await context.push<void>('/quran/mushaf');
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => context.push<void>('/quran/text'),
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text(
                    _t(
                      context,
                      'ابدأ القراءة النصية دون اتصال',
                      'Open offline text reader',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: _find,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: _t(context, 'مسح البحث', 'Clear search'),
                            icon: const Icon(Icons.close),
                            onPressed: () async {
                              _search.clear();
                              await _find('');
                            },
                          ),
                    hintText: _t(
                      context,
                      'ابحث في الآيات بعد استيراد النص',
                      'Search ayahs after importing the text',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                if (_searchLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                if (_searchStarted && !_searchLoading && _results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      _searchError
                          ? _t(
                              context,
                              'تعذر تنفيذ البحث. تحقق من المحتوى ثم حاول مرة أخرى.',
                              'Search failed. Check the content and try again.',
                            )
                          : _t(
                              context,
                              'لا توجد نتائج لهذا البحث.',
                              'No results found.',
                            ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 12),
                if (_sourceManifest != null)
                  Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.verified_outlined),
                      title: Text(
                        _t(
                          context,
                          'النص العثماني — مشروع تنزيل',
                          'Uthmani text — Tanzil Project',
                        ),
                      ),
                      subtitle: Text(
                        '${_sourceManifest!['edition']} · ${_sourceManifest!['version']}',
                      ),
                      trailing: const Icon(Icons.open_in_new),
                      onTap: _showSourceInfo,
                    ),
                  ),
                const SizedBox(height: 8),
                if (_surahs.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.verified_user_outlined, size: 32),
                          const SizedBox(height: 10),
                          Text(
                            _t(
                              context,
                              'مصدر القرآن لم يُستورد بعد',
                              'Quran source has not been imported',
                            ),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _t(
                              context,
                              'القارئ جاهز، لكننا لا نعرض نصاً تجريبياً. يلزم استيراد نسخة Tanzil Uthmani v1.1 بعد التحقق من الملف والبصمة والترخيص.',
                              'The reader is ready, but no sample Quran text is shown. Import Tanzil Uthmani v1.1 only after verifying the file, checksum, and license notice.',
                            ),
                          ),
                          const SizedBox(height: 8),
                          const SelectableText('https://tanzil.net/download/'),
                        ],
                      ),
                    ),
                  ),
                if (_surahs.isNotEmpty && !_searchStarted)
                  ..._surahs.map(
                    (s) => Card(
                      child: ListTile(
                        title: Text(s['name'] as String),
                        subtitle: Text(
                          '${s['ayah_count']} ${_t(context, 'آية', 'ayahs')}',
                        ),
                        leading: CircleAvatar(child: Text('${s['number']}')),
                        onTap: () => context.push<void>(
                          '/quran/text?surah=${s['number']}&ayah=1',
                        ),
                      ),
                    ),
                  ),
                if (_results.isNotEmpty)
                  ..._results.map(
                    (v) => Card(
                      child: ListTile(
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if ((v['ayah_number'] as int) == 1 &&
                                SurahBasmalaHeader.shouldDisplay(
                                  v['surah_number'] as int,
                                ))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  SurahBasmalaHeader.text,
                                  textDirection: TextDirection.rtl,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                            Text(
                              SurahBasmalaHeader.displayAyahText(
                                surahNumber: v['surah_number'] as int,
                                ayahNumber: v['ayah_number'] as int,
                                text: v['text'] as String,
                              ),
                              textDirection: TextDirection.rtl,
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${v['surah_name']} — ${v['ayah_number']}',
                        ),
                        onTap: () => context.push<void>(
                          '/quran/text?surah=${v['surah_number']}&ayah=${v['ayah_number']}',
                        ),
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            IconButton(
                              tooltip: 'مشاركة الآية',
                              icon: const Icon(Icons.image_outlined),
                              onPressed: () => context.push(
                                '/share-ayah/${v['surah_number']}/${v['ayah_number']}',
                              ),
                            ),
                            IconButton(
                              tooltip: 'حفظ',
                              icon: const Icon(Icons.bookmark_add_outlined),
                              onPressed: () => store.addBookmark(
                                v['surah_number'] as int,
                                v['ayah_number'] as int,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class AdhkarScreen extends ConsumerStatefulWidget {
  const AdhkarScreen({super.key});
  @override
  ConsumerState<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends ConsumerState<AdhkarScreen> {
  List<Map<String, Object?>> _items = [];
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final rows = await ref.read(athaarFeatureStoreProvider).listAdhkar();
    if (mounted) {
      setState(() => _items = rows);
    }
  }

  Future<void> _add() async {
    final text = TextEditingController();
    final source = TextEditingController();
    final target = TextEditingController(text: '33');
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t(context, 'إضافة ذكر', 'Add a dhikr')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: text,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: _t(context, 'نص الذكر', 'Dhikr text'),
              ),
            ),
            TextField(
              controller: target,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _t(context, 'العدد المستهدف', 'Target count'),
              ),
            ),
            TextField(
              controller: source,
              decoration: InputDecoration(
                labelText: _t(context, 'المصدر / المرجع', 'Source / reference'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t(context, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, [text.text, target.text, source.text]),
            child: Text(_t(context, 'إضافة', 'Add')),
          ),
        ],
      ),
    );
    if (result == null) {
      return;
    }
    await ref
        .read(athaarFeatureStoreProvider)
        .createAdhkarItem(
          textArabic: result[0],
          targetCount: int.tryParse(result[1]) ?? 0,
          sourceReference: result[2],
        );
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: const AthaarBackButton(),
      title: Text(_t(context, 'الأذكار', 'Adhkar')),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add),
      label: Text(_t(context, 'إضافة ذكر', 'Add dhikr')),
    ),
    body: _items.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _t(
                  context,
                  'لا توجد أذكار مضافة بعد. أضف نصاً مع مرجعه حتى لا ننسب ذكراً إلى مصدر غير موثّق.',
                  'No adhkar added yet. Add wording with its reference so content is not attributed to an unverified source.',
                ),
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.all(16),
            children: _items.map((item) {
              final count = item['count'] as int;
              final target = item['target'] as int;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        item['text'] as String,
                        textDirection: TextDirection.rtl,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(height: 1.8),
                      ),
                      const SizedBox(height: 8),
                      Text('${item['source']}'),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (count / target).clamp(0.0, 1.0),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('$count / $target'),
                          FilledButton.tonal(
                            onPressed: () async {
                              await ref
                                  .read(athaarFeatureStoreProvider)
                                  .incrementAdhkar(item['id'] as String);
                              await _load();
                            },
                            child: Text(_t(context, 'تسبيح +1', '+1')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
  );
}

class MemorizationScreen extends ConsumerStatefulWidget {
  const MemorizationScreen({super.key});

  @override
  ConsumerState<MemorizationScreen> createState() => _MemorizationScreenState();
}

class _MemorizationScreenState extends ConsumerState<MemorizationScreen> {
  List<Map<String, Object?>> _surahs = const [];
  List<Map<String, Object?>> _map = const [];
  List<Map<String, Object?>> _due = const [];
  List<Map<String, Object?>> _mistakes = const [];
  final Map<int, Map<int, String>> _ayahStatuses = {};
  int? _expandedSurah;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final store = ref.read(athaarFeatureStoreProvider);
      final results = await Future.wait([
        store.listSurahs(),
        store.memorizationMap(),
        store.listDueReviews(),
        store.listConfirmedRecitationMistakes(),
      ]);
      if (!mounted) return;
      setState(() {
        _surahs = results[0];
        _map = results[1];
        _due = results[2];
        _mistakes = results[3];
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

  Future<void> _expandSurah(int surah) async {
    setState(() => _expandedSurah = _expandedSurah == surah ? null : surah);
    if (_expandedSurah == surah && !_ayahStatuses.containsKey(surah)) {
      try {
        final statuses = await ref
            .read(athaarFeatureStoreProvider)
            .memorizationAyahStatuses(surah);
        if (mounted) setState(() => _ayahStatuses[surah] = statuses);
      } catch (error) {
        if (mounted) setState(() => _error = error.toString());
      }
    }
  }

  Color _statusColor(BuildContext context, String status) {
    final colors = Theme.of(context).colorScheme;
    return switch (status) {
      'stable' => const Color(0xFF28745B),
      'learning' => const Color(0xFF2F6FA8),
      'needs_revision' => const Color(0xFFC28A2C),
      _ => colors.outlineVariant,
    };
  }

  Future<void> _openTasmi(int surah, int ayah, String name) async {
    await context.push<void>(
      '/tasmi?surah=$surah&ayah=$ayah&name=${Uri.encodeComponent(name)}',
    );
    if (!mounted) return;
    _ayahStatuses.remove(surah);
    await _load();
    if (mounted && _expandedSurah == surah) {
      final statuses = await ref
          .read(athaarFeatureStoreProvider)
          .memorizationAyahStatuses(surah);
      if (mounted) setState(() => _ayahStatuses[surah] = statuses);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recorded = _map.fold<int>(
      0,
      (sum, row) => sum + (row['recorded'] as int? ?? 0),
    );
    final total = _map.fold<int>(
      0,
      (sum, row) => sum + (row['ayah_count'] as int? ?? 0),
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: Text(_t(context, 'الحفظ والمراجعة', 'Memorization & Review')),
        actions: [
          IconButton(
            tooltip: _t(context, 'إعادة تحميل', 'Refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _surahs.isEmpty
          ? AthaarEmptyState(
              title: _t(
                context,
                'المصحف غير جاهز بعد',
                'Quran data is not ready',
              ),
              message:
                  _error ??
                  _t(
                    context,
                    'استورد نص القرآن المعتمد لعرض خريطة المحفوظ.',
                    'Import the approved Quran text to show your memorization map.',
                  ),
              icon: Icons.auto_stories_outlined,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _t(
                                  context,
                                  'المراجعات المستحقة',
                                  'Reviews due',
                                ),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Text(
                              '${_due.length}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _due.isEmpty
                              ? _t(
                                  context,
                                  'لا توجد مراجعات مستحقة الآن.',
                                  'Nothing is due right now.',
                                )
                              : _t(
                                  context,
                                  'ابدأ بالمقاطع التي حان موعد مراجعتها.',
                                  'Start with passages whose review date has arrived.',
                                ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (_due.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          ..._due.take(6).map((item) {
                            final surah = item['surah'] as int;
                            final ayah = item['ayah'] as int;
                            final name = item['surah_name'] as String;
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.event_repeat_rounded),
                              title: Text('$name · الآية $ayah'),
                              trailing: IconButton(
                                tooltip: _t(
                                  context,
                                  'ابدأ التسميع',
                                  'Start Tasmi',
                                ),
                                onPressed: () => _openTasmi(surah, ayah, name),
                                icon: const Icon(
                                  Icons.play_circle_outline_rounded,
                                ),
                              ),
                              onTap: () => _openTasmi(surah, ayah, name),
                            );
                          }),
                          if (_due.length > 6)
                            Text(
                              _t(
                                context,
                                'و ${_due.length - 6} مراجعات أخرى…',
                                'and ${_due.length - 6} more…',
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _t(context, 'خريطة المحفوظ', 'Memorization map'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  _t(
                    context,
                    '$recorded آية لها حالة محفوظة من $total',
                    '$recorded ayahs tracked out of $total',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                ..._map.map((row) {
                  final surah = row['surah'] as int;
                  final name = row['name'] as String;
                  final count = row['ayah_count'] as int;
                  final stable = row['stable'] as int? ?? 0;
                  final learning = row['learning'] as int? ?? 0;
                  final revision = row['needs_revision'] as int? ?? 0;
                  final recordedCount = row['recorded'] as int? ?? 0;
                  final expanded = _expandedSurah == surah;
                  final statuses =
                      _ayahStatuses[surah] ?? const <int, String>{};
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        ListTile(
                          onTap: () => _expandSurah(surah),
                          title: Text('$surah · $name'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 7),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  height: 7,
                                  child: Row(
                                    children: [
                                      if (stable > 0)
                                        Expanded(
                                          flex: stable,
                                          child: Container(
                                            color: const Color(0xFF28745B),
                                          ),
                                        ),
                                      if (learning > 0)
                                        Expanded(
                                          flex: learning,
                                          child: Container(
                                            color: const Color(0xFF2F6FA8),
                                          ),
                                        ),
                                      if (revision > 0)
                                        Expanded(
                                          flex: revision,
                                          child: Container(
                                            color: const Color(0xFFC28A2C),
                                          ),
                                        ),
                                      if (count > recordedCount)
                                        Expanded(
                                          flex: count - recordedCount,
                                          child: Container(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$recordedCount / $count · مستقر $stable · قيد الحفظ $learning · مراجعة $revision',
                              ),
                            ],
                          ),
                          trailing: Icon(
                            expanded ? Icons.expand_less : Icons.expand_more,
                          ),
                        ),
                        if (expanded)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: count,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 7,
                                    mainAxisSpacing: 6,
                                    crossAxisSpacing: 6,
                                    childAspectRatio: 1,
                                  ),
                              itemBuilder: (context, index) {
                                final ayah = index + 1;
                                final status = statuses[ayah] ?? 'not_started';
                                return InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => context.push<void>(
                                    '/quran/mushaf?surah=$surah&ayah=$ayah',
                                  ),
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _statusColor(context, status)
                                          .withValues(
                                            alpha: status == 'not_started'
                                                ? 0.08
                                                : 0.18,
                                          ),
                                      border: Border.all(
                                        color: _statusColor(
                                          context,
                                          status,
                                        ).withValues(alpha: 0.55),
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '$ayah',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 16),
                Text(
                  _t(context, 'أخطائي المؤكدة', 'My confirmed mistakes'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  _t(
                    context,
                    'تظهر هنا الاختلافات التي أكّدتها بنفسك بعد جلسة التسميع فقط.',
                    'Only differences you explicitly confirmed after Tasmi appear here.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (_mistakes.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _t(
                          context,
                          'لا توجد أخطاء مؤكدة محفوظة بعد.',
                          'No confirmed mistakes saved yet.',
                        ),
                      ),
                    ),
                  )
                else
                  ..._mistakes.map((mistake) {
                    final name = mistake['surah_name'] as String;
                    final ayah = mistake['ayah'] as int;
                    final expected = mistake['expected'] as String;
                    final recognized = mistake['recognized'] as String;
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.history_rounded,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: Text('$name · الآية $ayah'),
                        subtitle: Text(
                          expected.isEmpty
                              ? 'كلمة زائدة: $recognized'
                              : recognized.isEmpty
                              ? expected
                              : '$expected ← $recognized',
                          textDirection: TextDirection.rtl,
                        ),
                        trailing: IconButton(
                          tooltip: _t(context, 'راجع الموضع', 'Review passage'),
                          onPressed: () =>
                              _openTasmi(mistake['surah'] as int, ayah, name),
                          icon: const Icon(Icons.replay_rounded),
                        ),
                      ),
                    );
                  }),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class PersonalImpactScreen extends ConsumerWidget {
  const PersonalImpactScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: const AthaarBackButton(),
      title: Text(_t(context, 'أثري الشخصي', 'My personal impact')),
    ),
    body: FutureBuilder<Map<String, int>>(
      future: ref.read(athaarFeatureStoreProvider).personalImpactSummary(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final values = snapshot.data!;
        final labels = {
          'bookmarks': _t(context, 'مواضع محفوظة', 'Bookmarks'),
          'notes': _t(context, 'ملاحظات خاصة', 'Private notes'),
          'sessions': _t(context, 'جلسات مراجعة', 'Revision sessions'),
          'tasmi_sessions': _t(
            context,
            'جلسات تسميع مسجلة',
            'Tasmi practice sessions',
          ),
          'adhkar_counts': _t(context, 'مرات الذكر المسجلة', 'Dhikr counts'),
          'stable_ayahs': _t(
            context,
            'آيات صنّفتها مستقرة',
            'Ayahs marked stable',
          ),
          'learning_ayahs': _t(context, 'آيات قيد الحفظ', 'Ayahs in progress'),
        };
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.stars_rounded,
                  color: Color(0xFFB58A35),
                ),
                title: const Text('نقاط النشاط'),
                subtitle: const Text(
                  'نقاط القراءة وجلسات الحفظ المسجلة، وليست تقييماً لصحة التلاوة.',
                ),
                trailing: FutureBuilder<Map<String, int>>(
                  future: ref
                      .read(athaarFeatureStoreProvider)
                      .activityPointsSummary(),
                  builder: (context, pointsSnapshot) => Text(
                    '${pointsSnapshot.data?['points'] ?? 0}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                final points = await ref
                    .read(athaarFeatureStoreProvider)
                    .activityPointsSummary();
                await const AthaarShareCardService().share(
                  title: 'إنجازي في أثَر',
                  subtitle: 'رحلة قراءة وتسميع وحفظ ومراجعة',
                  body:
                      'إجمالي النقاط: ${points['points'] ?? 0}\nنقاط القراءة: ${points['reading_points'] ?? 0} من ${points['reading_events'] ?? 0} مواضع\nنقاط التسميع: ${points['tasmi_points'] ?? 0} من ${points['tasmi_events'] ?? 0} جلسات تدريبية\nنقاط الحفظ: ${points['memorization_points'] ?? 0} من ${points['memorization_events'] ?? 0} جلسات مراجعة\nكل خطوة صغيرة تقرّبني من الاستمرار.',
                  footer: 'النقاط للنشاط المسجل فقط · لا تمثل حكماً على جودة التلاوة',
                );
              },
              icon: const Icon(Icons.share_outlined),
              label: const Text('مشاركة إنجازي ونقاطي'),
            ),
            const SizedBox(height: 8),
            ...labels.entries.map(
              (e) => Card(
                child: ListTile(
                  title: Text(e.value),
                  trailing: Text(
                    '${values[e.key] ?? 0}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
