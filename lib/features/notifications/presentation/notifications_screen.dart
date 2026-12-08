import 'dart:async';
import 'dart:convert';

import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:athaar/core/notifications/athaar_push_notifications.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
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
  bool _loading = true;
  bool _adminBroadcastsEnabled = false;
  bool _pushReady = false;
  bool _busy = false;
  bool _permissionDenied = false;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
    unawaited(_initializePush());
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadPreferences(), _loadLocalReminders()]);
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadLocalReminders() async {
    try {
      final list = await ref
          .read(localRemindersRepositoryProvider)
          .loadReminders();
      if (mounted) {
        setState(() => _reminders = list);
      }
    } catch (_) {
      // Keep empty list fallback if metadata is unavailable.
    }
  }

  Future<void> _initializePush() async {
    final ready = await AthaarPushNotifications.initialize();
    if (mounted) {
      setState(() => _pushReady = ready);
      if (ready && _adminBroadcastsEnabled) {
        unawaited(AthaarPushNotifications.registerIfPermissionGranted());
      } else if (ready) {
        // Reconcile a previously saved opt-out after an offline session.
        unawaited(AthaarPushNotifications.setBroadcastEnabledDetailed(false));
      }
    }
  }

  Future<void> _loadPreferences() async {
    try {
      final raw = await ref
          .read(appDatabaseProvider)
          .readMetadata('notifications.preferences.v1');
      if (raw == null || !mounted) {
        return;
      }
      final value = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        _adminBroadcastsEnabled = value['adminBroadcastsEnabled'] == true;
      });
      if (_adminBroadcastsEnabled &&
          _pushReady &&
          !AthaarPushNotifications.isBroadcastEnabled) {
        unawaited(AthaarPushNotifications.registerIfPermissionGranted());
      }
    } catch (_) {
      // Invalid local preference data is ignored; defaults remain safe.
    }
  }

  Future<void> _openAppSettings() async {
    final opened = await AthaarNotifications.openAppSettings();
    if (!opened && mounted) {
      setState(() {
        _isError = true;
        _message = 'تعذر فتح إعدادات الجهاز تلقائياً. افتح إعدادات النظام لتفعيل الإشعارات.';
      });
    }
  }

  Future<void> _applyBroadcastSettings() async {
    setState(() {
      _busy = true;
      _permissionDenied = false;
      _message = null;
      _isError = false;
    });
    try {
      // Remove any legacy pre-repository daily reminder IDs (4101/4102) to
      // avoid duplicate notifications alongside LocalRemindersRepository.
      await AthaarNotifications.cancel(4101);
      await AthaarNotifications.cancel(4102);

      Map<String, dynamic> preferences = <String, dynamic>{};
      final existingRaw = await ref
          .read(appDatabaseProvider)
          .readMetadata('notifications.preferences.v1');
      if (existingRaw != null && existingRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(existingRaw);
          if (decoded is Map) {
            preferences = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
      preferences['adminBroadcastsEnabled'] = _adminBroadcastsEnabled;
      await ref
          .read(appDatabaseProvider)
          .saveMetadata(
            key: 'notifications.preferences.v1',
            value: jsonEncode(preferences),
          );

      var resultMessage = 'تم حفظ تفضيلات استقبال إعلانات الإدارة.';
      var resultError = false;
      if (_adminBroadcastsEnabled) {
        if (!_pushReady) {
          resultMessage = 'تم حفظ التفضيل، وخدمة الإعلانات السحابية غير مهيأة لهذا الإصدار بعد.';
        } else {
          final status =
              await AthaarPushNotifications.setBroadcastEnabledDetailed(true);
          if (status == PushBroadcastUpdateStatus.permissionDenied) {
            if (mounted) {
              setState(() => _permissionDenied = true);
            }
            resultMessage =
                'إذن استقبال الإشعارات غير ممنوح في إعدادات الجهاز.';
            resultError = true;
          } else if (status == PushBroadcastUpdateStatus.unavailable) {
            resultMessage = 'تم حفظ التفضيل، وتعذّرت مزامنة إشعارات الإدارة حالياً لعدم توفر الاتصال.';
          }
        }
      } else if (_pushReady) {
        final status =
            await AthaarPushNotifications.setBroadcastEnabledDetailed(false);
        if (status == PushBroadcastUpdateStatus.unavailable) {
          resultMessage = 'تم حفظ الإيقاف محلياً؛ سيُستكمل إلغاء اشتراك FCM عند توفر الاتصال.';
        }
      }

      if (mounted) {
        setState(() {
          _message = resultMessage;
          _isError = resultError;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isError = true;
          _message = 'تعذر تحديث إعدادات الإشعارات: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openLocalReminders() async {
    await context.push('/reminders');
    await _loadLocalReminders();
  }

  @override
  Widget build(BuildContext context) {
    final enabledCount = _reminders.where((item) => item.enabled).length;
    final reminderSummary = _loading
        ? 'جارٍ التحقق من التذكيرات المحلية...'
        : enabledCount == 0
        ? 'لا توجد تذكيرات مفعّلة بعد — اضغط لتحديد الأوقات والأيام'
        : 'مفعّل حالياً: $enabledCount من ${_reminders.length} تذكيرات';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: const Text('الإشعارات والتذكيرات'),
      ),
      body: AthaarPageBody(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const AthaarSectionHeader(
              title: 'تذكيرات الأذكار والورد على هذا الجهاز',
              subtitle: 'تعمل محلياً دون إنترنت مع تحديد الوقت وأيام الأسبوع وإعادة الجدولة.',
            ),
            AthaarActionTile(
              key: const ValueKey('open_local_reminders_tile'),
              icon: Icons.alarm_rounded,
              title: 'إدارة التذكيرات المحلية للأذكار والورد',
              subtitle: reminderSummary,
              onTap: _openLocalReminders,
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            const AthaarSectionHeader(
              title: 'إشعارات إدارة أثَر',
              subtitle: 'اختيارية ومنفصلة عن تذكيراتك الشخصية.',
            ),
            SwitchListTile(
              key: const ValueKey('admin_broadcasts_switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('استقبال إعلانات وتنبيهات الإدارة'),
              subtitle: Text(
                _pushReady
                    ? 'اختياري ويمكن إيقافه في أي وقت. تصل الإعلانات عند توفر الإنترنت.'
                    : 'بانتظار ربط إعدادات مشروع Firebase بهذا التطبيق.',
              ),
              value: _adminBroadcastsEnabled,
              onChanged: _busy || !_pushReady
                  ? null
                  : (value) => setState(() => _adminBroadcastsEnabled = value),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const ValueKey('save_notifications_button'),
              onPressed: _busy ? null : _applyBroadcastSettings,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('حفظ إعدادات الإشعارات'),
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              AthaarMessageCard(message: _message!, isError: _isError),
            ],
            if (_permissionDenied) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _openAppSettings,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('فتح إعدادات الإشعارات'),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'تستخدم الإعلانات المباشرة خدمة Firebase Cloud Messaging ومعرّفاً تقنياً للتطبيق واشتراكاً في قناة بث مشتركة بعد موافقتك. لا ينشئ أثَر حساباً للمستخدم ولا يربط ذلك بنشاط القراءة أو بيانات التقدم. يمكنك إيقاف الاستقبال في أي وقت.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
