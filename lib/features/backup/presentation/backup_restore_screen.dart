import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/features/backup/data/local_backup_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Offline-first screen for exporting, restoring, and wiping local user data.
class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  final TextEditingController _restoreController = TextEditingController();

  String? _exportedJson;
  bool _busy = false;
  String? _statusMessage;
  bool _isErrorStatus = false;

  @override
  void dispose() {
    _restoreController.dispose();
    super.dispose();
  }

  bool get _isArabic {
    final providerLocale = ref.watch(localeProvider);
    final widgetLocale = Localizations.maybeLocaleOf(context);
    final code = widgetLocale?.languageCode ?? providerLocale.languageCode;
    return code != 'en';
  }

  String _t(String ar, String en) => _isArabic ? ar : en;

  void _setStatus(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _isErrorStatus = isError;
    });
  }

  Future<void> _exportBackup() async {
    setState(() => _busy = true);
    try {
      final json = await ref
          .read(localBackupServiceProvider)
          .exportBackupJson();
      if (!mounted) return;
      setState(() {
        _exportedJson = json;
      });
      _setStatus(
        _t(
          'تم إنشاء النسخة الاحتياطية المحلية بنجاح (لا تشمل نصوص القرآن أو الأذكار المرجعية).',
          'Local backup generated successfully (excludes Quran text and reference adhkar).',
        ),
      );
    } catch (e) {
      _setStatus(
        _t('تعذر إنشاء النسخة الاحتياطية: $e', 'Failed to export backup: $e'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyExportedJson() async {
    final json = _exportedJson;
    if (json == null || json.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: json));
      _setStatus(
        _t(
          'تم نسخ النسخة الاحتياطية إلى الحافظة.',
          'Backup JSON copied to clipboard.',
        ),
      );
    } catch (e) {
      _setStatus(
        _t('تعذر النسخ إلى الحافظة: $e', 'Failed to copy to clipboard: $e'),
        isError: true,
      );
    }
  }

  Future<void> _shareExportedJson() async {
    final json = _exportedJson;
    if (json == null || json.isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: json,
          subject: _t('نسخة أثَر الاحتياطية', 'Athaar Local Backup'),
        ),
      );
    } catch (e) {
      _setStatus(
        _t(
          'تعذر فتح مشاركة النظام: $e',
          'Unable to open system share sheet: $e',
        ),
        isError: true,
      );
    }
  }

  Future<void> _pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (!mounted) return;
      if (text.isEmpty) {
        _setStatus(_t('الحافظة فارغة.', 'Clipboard is empty.'), isError: true);
        return;
      }
      setState(() {
        _restoreController.text = text;
      });
    } catch (e) {
      _setStatus(
        _t('تعذر القراءة من الحافظة: $e', 'Failed to read clipboard: $e'),
        isError: true,
      );
    }
  }

  Future<void> _restoreBackup() async {
    final raw = _restoreController.text.trim();
    if (raw.isEmpty) {
      _setStatus(
        _t(
          'الرجاء لصق نص النسخة الاحتياطية أولاً.',
          'Please paste backup JSON first.',
        ),
        isError: true,
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final service = ref.read(localBackupServiceProvider);
      final summary = await service.restoreBackupJson(raw);

      final db = ref.read(appDatabaseProvider);
      final settings = await db.getLocalSettings();
      if (settings != null) {
        ref.read(localeProvider.notifier).setLocale(Locale(settings.locale));
        final restoredTheme = ThemeMode.values.firstWhere(
          (m) => m.name == settings.themeMode,
          orElse: () => ThemeMode.system,
        );
        ref.read(themeModeProvider.notifier).setThemeMode(restoredTheme);
      }

      _setStatus(
        _t(
          'تمت الاستعادة بنجاح: ${summary.bookmarksCount} إشارة، ${summary.notesCount} ملاحظة، ${summary.memorizationSessionsCount} جلسة حفظ، ${summary.activityPointsCount} سجل نقاط، ${summary.recitationSessionsCount} جلسة تسميع، ${summary.recitationMistakesCount} خطأ مؤكد، ${summary.reviewScheduleCount} مراجعة مجدولة.',
          'Restore completed: ${summary.bookmarksCount} bookmarks, ${summary.notesCount} notes, ${summary.memorizationSessionsCount} sessions, ${summary.activityPointsCount} point events, ${summary.recitationSessionsCount} recitation sessions, ${summary.recitationMistakesCount} confirmed mistakes, ${summary.reviewScheduleCount} scheduled reviews.',
        ),
      );
    } on FormatException catch (e) {
      _setStatus(
        _t(
          'ملف النسخة الاحتياطية غير صالح أو تالف: ${e.message}',
          'Invalid or corrupted backup file: ${e.message}',
        ),
        isError: true,
      );
    } catch (e) {
      _setStatus(
        _t('تعذرت الاستعادة: $e', 'Restore failed: $e'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndWipeUserData() async {
    final isArabic = _isArabic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(
            _t('تأكيد تصفير بيانات المستخدم', 'Confirm Wipe User Data'),
          ),
          content: Text(
            _t(
              'سيتم حذف الإشارات والملاحظات وتقدم الحفظ والأذكار المخصصة والنقاط، وإعادة تعيين اللغة والمظهر إلى الإعدادات الافتراضية.\n\nسيبقى النص القرآني والأذكار المرجعية كما هي.',
              'This will delete your bookmarks, notes, memorization progress, custom adhkar, and activity points, and reset language and theme to defaults.\n\nCanonical Quran text and reference adhkar will remain intact.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AthaarColors.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(_t('تصفير البيانات', 'Wipe Data')),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(localBackupServiceProvider).wipeUserData();
      ref.read(localeProvider.notifier).setLocale(const Locale('ar'));
      ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system);
      if (!mounted) return;
      setState(() {
        _exportedJson = null;
        _restoreController.clear();
      });
      _setStatus(
        _t(
          'تم تصفير بيانات المستخدم وإعادة الإعدادات الافتراضية مع الإبقاء على القرآن والمراجع.',
          'User data wiped and defaults restored while keeping Quran and reference content.',
        ),
      );
    } catch (e) {
      _setStatus(
        _t('تعذر تصفير البيانات: $e', 'Failed to wipe data: $e'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic;
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final errorAccent = dark ? const Color(0xFFFF8A80) : AthaarColors.error;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: const AthaarBackButton(),
          title: Text(
            _t('النسخ الاحتياطي والاستعادة', 'Backup & Restore'),
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        body: AthaarPageBody(
          maxWidth: 760,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              if (_busy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
              ],
              if (_statusMessage != null) ...[
                AthaarMessageCard(
                  key: const ValueKey('backup_status_card'),
                  message: _statusMessage!,
                  isError: _isErrorStatus,
                ),
                const SizedBox(height: 14),
              ],
              AthaarSectionCard(
                title: _t('تصدير البيانات المحلية', 'Export Local Data'),
                icon: Icons.upload_file_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _t(
                        'ينشئ نسخة JSON محمية ببصمة SHA-256 لبياناتك الشخصية فقط (الإعدادات، موضع القراءة، الإشارات، الملاحظات، الحفظ، الأذكار المخصصة، والنقاط) دون نصوص القرآن أو OpenDua.',
                        'Creates a SHA-256 verified JSON backup of your personal data only (settings, reading position, bookmarks, notes, memorization, custom adhkar, and points), excluding Quran text and OpenDua content.',
                      ),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const ValueKey('generate_backup_button'),
                      onPressed: _busy ? null : _exportBackup,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(_t('إنشاء نسخة احتياطية', 'Generate Backup')),
                    ),
                    if (_exportedJson == null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _t(
                          'لم تُنشأ نسخة احتياطية في هذه الجلسة بعد.',
                          'No backup has been generated in this session yet.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ] else ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: SelectableText(
                          _exportedJson!,
                          maxLines: 6,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            key: const ValueKey('copy_backup_button'),
                            onPressed: _busy ? null : _copyExportedJson,
                            icon: const Icon(Icons.copy_rounded),
                            label: Text(_t('نسخ JSON', 'Copy JSON')),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('share_backup_button'),
                            onPressed: _busy ? null : _shareExportedJson,
                            icon: const Icon(Icons.share_rounded),
                            label: Text(_t('مشاركة', 'Share')),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AthaarSectionCard(
                title: _t('استعادة نسخة احتياطية', 'Restore Backup'),
                icon: Icons.restore_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _t(
                        'الصق نص النسخة الاحتياطية هنا. سيتم التحقق من الإصدار وبصمة SHA-256 قبل الكتابة في قاعدة البيانات.',
                        'Paste your backup JSON here. Schema version and SHA-256 checksum are verified before writing to the database.',
                      ),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('restore_json_field'),
                      controller: _restoreController,
                      maxLines: 5,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        hintText: _t(
                          'الصق JSON النسخة الاحتياطية...',
                          'Paste backup JSON...',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const ValueKey('paste_backup_button'),
                          onPressed: _busy ? null : _pasteFromClipboard,
                          icon: const Icon(Icons.content_paste_rounded),
                          label: Text(_t('لصق من الحافظة', 'Paste')),
                        ),
                        FilledButton.icon(
                          key: const ValueKey('restore_backup_button'),
                          onPressed: _busy ? null : _restoreBackup,
                          icon: const Icon(
                            Icons.settings_backup_restore_rounded,
                          ),
                          label: Text(_t('استعادة الآن', 'Restore Now')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AthaarSectionCard(
                title: _t('تصفير بيانات المستخدم', 'Wipe User Data'),
                icon: Icons.delete_forever_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _t(
                        'يحذف كافة بياناتك الشخصية ويعيد الإعدادات إلى الوضع الافتراضي، مع الحفاظ على نص القرآن الكريم والأذكار المرجعية.',
                        'Deletes all personal user data and resets settings to defaults while preserving Quran text and reference adhkar.',
                      ),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const ValueKey('wipe_data_button'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: errorAccent,
                        side: BorderSide(color: errorAccent),
                      ),
                      onPressed: _busy ? null : _confirmAndWipeUserData,
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: Text(
                        _t('تصفير بيانات المستخدم', 'Wipe User Data'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
