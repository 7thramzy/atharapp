import 'dart:async';

import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Offline-first screen for managing local daily adhkar and Quran reminders.
class LocalRemindersScreen extends ConsumerStatefulWidget {
  const LocalRemindersScreen({super.key});

  @override
  ConsumerState<LocalRemindersScreen> createState() =>
      _LocalRemindersScreenState();
}

class _LocalRemindersScreenState extends ConsumerState<LocalRemindersScreen> {
  List<LocalReminderConfig> _reminders = const [];
  bool _loading = true;
  bool _busy = false;
  bool _hasPermission = false;
  String? _feedbackMessage;
  bool _feedbackIsError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  _RemindersStrings _stringsFor(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    final isArabic =
        locale?.languageCode == 'ar' ||
        Directionality.of(context) == TextDirection.rtl;
    return _RemindersStrings(isArabic: isArabic);
  }

  Future<void> _load() async {
    try {
      final repository = ref.read(localRemindersRepositoryProvider);
      final reminders = await repository.loadReminders();
      final permission = await repository.hasPermission();
      if (!mounted) {
        return;
      }
      setState(() {
        _reminders = reminders;
        _hasPermission = permission;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      final strings = _stringsFor(context);
      setState(() {
        _loading = false;
        _feedbackMessage = strings.loadError(error.toString());
        _feedbackIsError = true;
      });
    }
  }

  Future<void> _requestPermission() async {
    if (_busy) {
      return;
    }
    final strings = _stringsFor(context);
    setState(() {
      _busy = true;
      _feedbackMessage = null;
      _feedbackIsError = false;
    });
    try {
      final repository = ref.read(localRemindersRepositoryProvider);
      final granted = await repository.requestPermission();
      if (!mounted) {
        return;
      }
      setState(() {
        _hasPermission = granted;
        _feedbackMessage = granted
            ? strings.permissionGrantedFeedback
            : strings.permissionDeniedFeedback;
        _feedbackIsError = !granted;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _hasPermission = false;
        _feedbackMessage = strings.permissionDeniedFeedback;
        _feedbackIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _applyReminderUpdate({
    required _RemindersStrings strings,
    required Future<ReminderApplyResult> Function(
      LocalRemindersRepository repository,
    )
    action,
    required String successMessage,
  }) async {
    setState(() {
      _busy = true;
      _feedbackMessage = null;
      _feedbackIsError = false;
    });
    try {
      final repository = ref.read(localRemindersRepositoryProvider);
      final result = await action(repository);
      final permission = await repository.hasPermission();
      if (!mounted) {
        return;
      }
      setState(() {
        _reminders = result.reminders;
        _hasPermission = permission;
        if (result.permissionDenied) {
          _feedbackMessage = strings.permissionDeniedFeedback;
          _feedbackIsError = true;
        } else if (result.isUnsupported) {
          _feedbackMessage = strings.unsupportedPlatformFeedback;
          _feedbackIsError = true;
        } else {
          _feedbackMessage = successMessage;
          _feedbackIsError = false;
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _feedbackMessage = strings.saveError(error.toString());
        _feedbackIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _toggleReminder(
    LocalReminderConfig reminder,
    bool enabled,
  ) async {
    if (_busy) {
      return;
    }
    final strings = _stringsFor(context);
    final title = reminder.titleForLocale(strings.languageCode);
    await _applyReminderUpdate(
      strings: strings,
      action: (repository) => repository.setReminderEnabled(
        id: reminder.id,
        enabled: enabled,
        localeCode: strings.languageCode,
      ),
      successMessage: enabled
          ? strings.reminderEnabledFeedback(title)
          : strings.reminderDisabledFeedback(title),
    );
  }

  Future<void> _editReminderTime(LocalReminderConfig reminder) async {
    if (_busy) {
      return;
    }
    final strings = _stringsFor(context);
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: reminder.hour, minute: reminder.minute),
    );
    if (selected == null || !mounted) {
      return;
    }
    final title = reminder.titleForLocale(strings.languageCode);
    await _applyReminderUpdate(
      strings: strings,
      action: (repository) => repository.updateReminderTime(
        id: reminder.id,
        hour: selected.hour,
        minute: selected.minute,
        localeCode: strings.languageCode,
      ),
      successMessage: strings.timeUpdatedFeedback(title),
    );
  }

  Future<void> _toggleWeekday(
    LocalReminderConfig reminder,
    int weekday,
    bool selected,
  ) async {
    if (_busy) {
      return;
    }
    final strings = _stringsFor(context);
    final nextDays = Set<int>.of(reminder.daysOfWeek);
    if (selected) {
      nextDays.add(weekday);
    } else {
      if (nextDays.length <= 1) {
        setState(() {
          _feedbackMessage = strings.atLeastOneDayFeedback;
          _feedbackIsError = true;
        });
        return;
      }
      nextDays.remove(weekday);
    }
    final title = reminder.titleForLocale(strings.languageCode);
    await _applyReminderUpdate(
      strings: strings,
      action: (repository) => repository.updateReminderDays(
        id: reminder.id,
        daysOfWeek: nextDays,
        localeCode: strings.languageCode,
      ),
      successMessage: strings.daysUpdatedFeedback(title),
    );
  }

  Future<void> _selectAllWeekdays(LocalReminderConfig reminder) async {
    if (_busy || reminder.isEveryDay) {
      return;
    }
    final strings = _stringsFor(context);
    final title = reminder.titleForLocale(strings.languageCode);
    await _applyReminderUpdate(
      strings: strings,
      action: (repository) => repository.updateReminderDays(
        id: reminder.id,
        daysOfWeek: LocalReminderConfig.allWeekdays,
        localeCode: strings.languageCode,
      ),
      successMessage: strings.daysUpdatedFeedback(title),
    );
  }

  Future<void> _addCustomReminder() async {
    if (_busy) return;
    final strings = _stringsFor(context);
    final details = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => _CustomReminderDialog(strings: strings),
    );
    if (!mounted || details == null) return;
    if (details.length != 2 || details.any((value) => value.trim().isEmpty)) {
      setState(() {
        _feedbackMessage = strings.customReminderFieldsRequired;
        _feedbackIsError = true;
      });
      return;
    }
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (!mounted || selectedTime == null) return;
    await _applyReminderUpdate(
      strings: strings,
      action: (repository) => repository.addCustomReminder(
        titleAr: details[0],
        bodyAr: details[1],
        hour: selectedTime.hour,
        minute: selectedTime.minute,
        localeCode: strings.languageCode,
      ),
      successMessage: strings.customReminderAdded,
    );
  }

  Future<void> _deleteCustomReminder(LocalReminderConfig reminder) async {
    if (_busy || !reminder.id.startsWith('custom_')) return;
    final strings = _stringsFor(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteCustomReminderTitle),
        content: Text(strings.deleteCustomReminderBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _applyReminderUpdate(
      strings: strings,
      action: (repository) => repository.deleteCustomReminder(
        id: reminder.id,
        localeCode: strings.languageCode,
      ),
      successMessage: strings.customReminderDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = _stringsFor(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final statusColor = _hasPermission
        ? (isDark ? AthaarColors.darkSuccess : AthaarColors.success)
        : (isDark ? AthaarColors.darkWarning : AthaarColors.warning);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AthaarBackButton(),
        title: Text(strings.screenTitle),
      ),
      body: AthaarPageBody(
        maxWidth: 760,
        child: _loading
            ? AthaarLoadingState(label: strings.loadingLabel)
            : ListView(
                padding: const EdgeInsets.all(AthaarSpacing.page),
                children: [
                  AthaarSectionHeader(
                    title: strings.sectionTitle,
                    subtitle: strings.sectionSubtitle,
                  ),
                  Card(
                    key: const ValueKey('permission_status_card'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  _hasPermission
                                      ? Icons.notifications_active_outlined
                                      : Icons.notifications_off_outlined,
                                  color: statusColor,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      strings.permissionStatusTitle,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _hasPermission
                                          ? strings.permissionGrantedLabel
                                          : strings.permissionDeniedLabel,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: statusColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _hasPermission
                                          ? strings.permissionGrantedHint
                                          : strings.permissionDeniedHint,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (!_hasPermission) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FilledButton.icon(
                                key: const ValueKey(
                                  'request_permission_button',
                                ),
                                onPressed: _busy ? null : _requestPermission,
                                icon: _busy
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.notifications_none_rounded,
                                      ),
                                label: Text(strings.requestPermissionButton),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (_feedbackMessage != null) ...[
                    const SizedBox(height: 12),
                    AthaarMessageCard(
                      key: const ValueKey('reminders_feedback_card'),
                      message: _feedbackMessage!,
                      isError: _feedbackIsError,
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('add_custom_reminder_button'),
                    onPressed: _busy ? null : _addCustomReminder,
                    icon: const Icon(Icons.add_alarm_rounded),
                    label: Text(strings.addCustomReminderButton),
                  ),
                  const SizedBox(height: 10),
                  for (final reminder in _reminders) ...[
                    _ReminderCard(
                      reminder: reminder,
                      strings: strings,
                      busy: _busy,
                      colors: colors,
                      canDelete: reminder.id.startsWith('custom_'),
                      onDelete: () => _deleteCustomReminder(reminder),
                      onToggle: (value) => _toggleReminder(reminder, value),
                      onEditTime: () => _editReminderTime(reminder),
                      onToggleDay: (day, selected) =>
                          _toggleWeekday(reminder, day, selected),
                      onSelectAllDays: () => _selectAllWeekdays(reminder),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    strings.offlineGuaranteeNote,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.start,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ref
                            .read(localRemindersRepositoryProvider)
                            .supportsBootReschedule
                        ? strings.rebootRescheduleSupportedNote
                        : strings.rebootRescheduleUnsupportedNote,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.start,
                  ),
                ],
              ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminder,
    required this.strings,
    required this.busy,
    required this.colors,
    required this.canDelete,
    required this.onDelete,
    required this.onToggle,
    required this.onEditTime,
    required this.onToggleDay,
    required this.onSelectAllDays,
  });

  final LocalReminderConfig reminder;
  final _RemindersStrings strings;
  final bool busy;
  final ColorScheme colors;
  final bool canDelete;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEditTime;
  final void Function(int weekday, bool selected) onToggleDay;
  final VoidCallback onSelectAllDays;

  static const List<int> _orderedWeekdays = <int>[
    DateTime.saturday,
    DateTime.sunday,
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedTime = TimeOfDay(
      hour: reminder.hour,
      minute: reminder.minute,
    ).format(context);

    return Card(
      key: ValueKey('reminder_card_${reminder.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: ValueKey('reminder_switch_${reminder.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                reminder.titleForLocale(strings.languageCode),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(reminder.bodyForLocale(strings.languageCode)),
              secondary: canDelete
                  ? IconButton(
                      tooltip: strings.deleteLabel,
                      onPressed: busy ? null : onDelete,
                      icon: const Icon(Icons.delete_outline_rounded),
                    )
                  : null,
              value: reminder.enabled,
              onChanged: busy ? null : onToggle,
            ),
            const Divider(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.access_time_rounded,
                        size: 18,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        strings.scheduledTimeLabel(formattedTime),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  key: ValueKey('reminder_time_${reminder.id}'),
                  onPressed: busy ? null : onEditTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(strings.editTimeButton),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              strings.daysLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                FilterChip(
                  key: ValueKey('reminder_day_all_${reminder.id}'),
                  label: Text(strings.everyDayLabel),
                  selected: reminder.isEveryDay,
                  onSelected: busy ? null : (_) => onSelectAllDays(),
                ),
                for (final weekday in _orderedWeekdays)
                  FilterChip(
                    key: ValueKey('reminder_day_${reminder.id}_$weekday'),
                    label: Text(strings.weekdayLabel(weekday)),
                    selected: reminder.daysOfWeek.contains(weekday),
                    onSelected: busy
                        ? null
                        : (selected) => onToggleDay(weekday, selected),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RemindersStrings {
  const _RemindersStrings({required this.isArabic});

  final bool isArabic;

  String get languageCode => isArabic ? 'ar' : 'en';

  String get screenTitle => isArabic ? 'التذكيرات المحلية' : 'Local Reminders';

  String get addCustomReminderButton =>
      isArabic ? 'إضافة تذكير مخصص' : 'Add custom reminder';
  String get addCustomReminderTitle => isArabic ? 'تذكير جديد' : 'New reminder';
  String get customTitleLabel => isArabic ? 'عنوان التذكير' : 'Reminder title';
  String get customBodyLabel => isArabic ? 'نص التذكير' : 'Reminder message';
  String get customReminderFieldsRequired => isArabic
      ? 'أدخل عنوان التذكير ونصه.'
      : 'Enter a reminder title and message.';
  String get customReminderAdded => isArabic
      ? 'تمت إضافة التذكير. يمكنك تفعيله عند رغبتك.'
      : 'Reminder added. Enable it whenever you are ready.';
  String get customReminderDeleted =>
      isArabic ? 'تم حذف التذكير المخصص.' : 'Custom reminder deleted.';
  String get deleteCustomReminderTitle =>
      isArabic ? 'حذف التذكير المخصص؟' : 'Delete custom reminder?';
  String get deleteCustomReminderBody => isArabic
      ? 'سيتم حذف هذا التذكير وإلغاء جدوله المحلي.'
      : 'This reminder and its local schedule will be removed.';
  String get addLabel => isArabic ? 'إضافة' : 'Add';
  String get cancelLabel => isArabic ? 'إلغاء' : 'Cancel';
  String get deleteLabel => isArabic ? 'حذف' : 'Delete';

  String get loadingLabel =>
      isArabic ? 'جاري تحميل التذكيرات...' : 'Loading reminders...';

  String get sectionTitle => isArabic
      ? 'تذكيرات الأذكار والورد اليومي'
      : 'Daily Adhkar & Wird Reminders';

  String get sectionSubtitle => isArabic
      ? 'تُحفظ وتُجدول محلياً على جهازك دون إنترنت أو حساب.'
      : 'Saved and scheduled locally on your device without internet or account.';

  String get permissionStatusTitle =>
      isArabic ? 'حالة إذن الإشعارات' : 'Notification Permission';

  String get permissionGrantedLabel => isArabic ? 'مسموح' : 'Granted';

  String get permissionDeniedLabel => isArabic ? 'غير ممنوح' : 'Not granted';

  String get permissionGrantedHint => isArabic
      ? 'يمكنك تفعيل أي تذكير أو تعديل وقته مباشرة.'
      : 'You can enable reminders or edit their times directly.';

  String get permissionDeniedHint => isArabic
      ? 'امنح إذن الإشعارات لتشغيل التذكيرات اليومية على هذا الجهاز.'
      : 'Grant notification permission to run daily reminders on this device.';

  String get requestPermissionButton =>
      isArabic ? 'طلب إذن الإشعارات' : 'Request permission';

  String get permissionGrantedFeedback => isArabic
      ? 'تم منح إذن الإشعارات بنجاح.'
      : 'Notification permission granted.';

  String get permissionDeniedFeedback => isArabic
      ? 'إذن الإشعارات غير ممنوح. تم حفظ الإعداد محلياً دون جدولة.'
      : 'Notification permission denied. Settings were kept locally without scheduling.';

  String get unsupportedPlatformFeedback => isArabic
      ? 'تم حفظ الإعدادات محلياً، والجدولة التلقائية مدعومة على Android وApple.'
      : 'Settings saved locally. OS scheduling is supported on Android and Apple devices.';

  String reminderEnabledFeedback(String title) =>
      isArabic ? 'تم تفعيل تذكير "$title".' : 'Enabled "$title" reminder.';

  String reminderDisabledFeedback(String title) =>
      isArabic ? 'تم إيقاف تذكير "$title".' : 'Disabled "$title" reminder.';

  String timeUpdatedFeedback(String title) =>
      isArabic ? 'تم تحديث وقت "$title".' : 'Updated time for "$title".';

  String scheduledTimeLabel(String time) =>
      isArabic ? 'الوقت: $time' : 'Time: $time';

  String get editTimeButton => isArabic ? 'تعديل الوقت' : 'Edit time';

  String get daysLabel => isArabic ? 'أيام التكرار' : 'Repeat days';

  String get everyDayLabel => isArabic ? 'كل يوم' : 'Every day';

  String get atLeastOneDayFeedback => isArabic
      ? 'يجب اختيار يوم واحد على الأقل للتذكير.'
      : 'Select at least one day for the reminder.';

  String daysUpdatedFeedback(String title) => isArabic
      ? 'تم تحديث أيام "$title".'
      : 'Updated repeat days for "$title".';

  String weekdayLabel(int weekday) {
    if (isArabic) {
      return switch (weekday) {
        DateTime.saturday => 'السبت',
        DateTime.sunday => 'الأحد',
        DateTime.monday => 'الاثنين',
        DateTime.tuesday => 'الثلاثاء',
        DateTime.wednesday => 'الأربعاء',
        DateTime.thursday => 'الخميس',
        DateTime.friday => 'الجمعة',
        _ => '',
      };
    }
    return switch (weekday) {
      DateTime.saturday => 'Sat',
      DateTime.sunday => 'Sun',
      DateTime.monday => 'Mon',
      DateTime.tuesday => 'Tue',
      DateTime.wednesday => 'Wed',
      DateTime.thursday => 'Thu',
      DateTime.friday => 'Fri',
      _ => '',
    };
  }

  String loadError(String error) => isArabic
      ? 'تعذر تحميل التذكيرات: $error'
      : 'Failed to load reminders: $error';

  String saveError(String error) => isArabic
      ? 'تعذر تحديث التذكير: $error'
      : 'Failed to update reminder: $error';

  String get offlineGuaranteeNote => isArabic
      ? 'تعمل جميع التذكيرات الشخصية دون اتصال بالشبكة وتبقى بياناتها داخل جهازك فقط.'
      : 'All personal reminders work completely offline and stay on your device.';

  String get rebootRescheduleSupportedNote => isArabic
      ? 'على Android وApple: تُعاد جدولة التذكيرات المفعّلة بعد إعادة تشغيل الجهاز وعند فتح التطبيق.'
      : 'On Android and Apple devices, enabled reminders are rescheduled after reboot and on app launch.';

  String get rebootRescheduleUnsupportedNote => isArabic
      ? 'الجدولة على مستوى النظام غير مدعومة على هذه المنصة؛ تُحفظ اختياراتك محلياً فقط.'
      : 'OS-level scheduled alarms are not supported on this platform; preferences are stored locally.';
}

/// Owns its text controllers for the full dialog route lifetime, including
/// the reverse transition after the user confirms or cancels.
class _CustomReminderDialog extends StatefulWidget {
  const _CustomReminderDialog({required this.strings});

  final _RemindersStrings strings;

  @override
  State<_CustomReminderDialog> createState() => _CustomReminderDialogState();
}

class _CustomReminderDialogState extends State<_CustomReminderDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _bodyController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      title: Text(strings.addCustomReminderTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            maxLength: 50,
            decoration: InputDecoration(labelText: strings.customTitleLabel),
          ),
          TextField(
            controller: _bodyController,
            maxLength: 140,
            maxLines: 2,
            decoration: InputDecoration(labelText: strings.customBodyLabel),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context)
              .pop([_titleController.text.trim(), _bodyController.text.trim()]),
          child: Text(strings.addLabel),
        ),
      ],
    );
  }
}
