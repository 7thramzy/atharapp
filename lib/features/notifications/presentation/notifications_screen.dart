import 'dart:async';

import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:athaar/features/notifications/data/bundled_announcements_repository.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<LocalReminderConfig> _reminders = const [];
  List<AdminAnnouncement> _announcements = const [];
  bool _loading = true;
  bool _permissionGranted = false;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
  }

  Future<void> _loadAll() async {
    try {
      final results = await Future.wait([
        ref.read(localRemindersRepositoryProvider).loadReminders(),
        BundledAnnouncementsRepository().load(),
        AthaarNotifications.hasPermission(),
      ]);
      if (!mounted) return;
      setState(() {
        _reminders = results[0] as List<LocalReminderConfig>;
        _announcements = results[1] as List<AdminAnnouncement>;
        _permissionGranted = results[2] as bool;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'تعذر تحميل بعض بيانات الإشعارات المحلية.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requestPermission() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final granted = await AthaarNotifications.requestPermission();
      if (!mounted) return;
      setState(() {
        _permissionGranted = granted;
        _message = granted
            ? 'تم تفعيل إذن الإشعارات المحلية على هذا الجهاز.'
            : 'لم يُمنح إذن الإشعارات. يمكنك تغييره من إعدادات الجهاز.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'تعذر طلب إذن الإشعارات المحلية.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLocalReminders() async {
    await context.push('/reminders');
    await _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final enabledCount = _reminders.where((item) => item.enabled).length;
    final reminderSummary = _loading
        ? 'جارٍ تحميل التذكيرات...'
        : enabledCount == 0
            ? 'لا توجد تذكيرات مفعّلة بعد — حدّد الأوقات والأيام'
            : 'مفعّل حالياً: $enabledCount من ${_reminders.length} تذكيرات';

    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات والتذكيرات')),
      body: AthaarPageBody(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const AthaarSectionHeader(
              title: 'تذكيراتك على هذا الجهاز',
              subtitle: 'تُجدول محلياً وتعمل دون حساب أو اتصال بالإنترنت.',
            ),
            AthaarActionTile(
              key: const ValueKey('open_local_reminders_tile'),
              icon: Icons.alarm_rounded,
              title: 'إدارة التذكيرات المحلية للأذكار والورد',
              subtitle: reminderSummary,
              onTap: _openLocalReminders,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                _permissionGranted
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: const Text('إذن إشعارات الجهاز'),
              subtitle: Text(
                _permissionGranted ? 'مسموح' : 'لم يتم تفعيل الإذن',
              ),
              trailing: FilledButton.tonal(
                onPressed: _busy || _permissionGranted
                    ? null
                    : _requestPermission,
                child: Text(_busy ? 'جارٍ الطلب...' : 'تفعيل'),
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const Divider(height: 28),
            const AthaarSectionHeader(
              title: 'إعلانات أثَر',
              subtitle:
                  'تُراجع الإعلانات وتُضمّن في تحديثات محتوى التطبيق؛ لا يوجد تتبع للأجهزة أو بث سحابي.',
            ),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_announcements.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'لا توجد إعلانات جديدة في إصدار المحتوى المثبت حالياً.',
                  ),
                ),
              )
            else
              ..._announcements.map(
                (announcement) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          announcement.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(announcement.body),
                        const SizedBox(height: 8),
                        Text(
                          announcement.publishedAt,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
