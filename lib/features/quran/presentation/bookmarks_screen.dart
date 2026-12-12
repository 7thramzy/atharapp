import 'dart:async';

import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  List<Map<String, Object?>> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final items = await ref.read(athaarFeatureStoreProvider).listBookmarks();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: const AthaarBackButton(),
      title: const Text('علاماتي'),
    ),
    body: AthaarPageBody(
      maxWidth: 760,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? const Center(
              child: Text(
                'لم تحفظ أي علامات بعد. يمكنك حفظ علامة من المصحف لتظهر هنا.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = _items[index];
                final surah = item['surah'] as int;
                final ayah = item['ayah'] as int;
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.bookmark_rounded),
                    title: Text('${item['name']} · الآية $ayah'),
                    subtitle: Text('السورة $surah'),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => context.push<void>(
                      '/quran/mushaf?surah=$surah&ayah=$ayah',
                    ),
                  ),
                );
              },
            ),
    ),
  );
}
