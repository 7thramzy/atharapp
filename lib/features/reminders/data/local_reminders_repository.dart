import 'dart:convert';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/notifications/athaar_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstraction over local OS notification scheduling and permissions.
abstract interface class ReminderScheduler {
  bool get isSchedulingSupported;

  bool get supportsBootReschedule;

  Future<bool> hasPermission();

  Future<bool> requestPermission();

  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    int? weekday,
  });

  Future<void> cancel(int id);
}

/// Default [ReminderScheduler] backed by [AthaarNotifications] (offline-only).
class AthaarReminderScheduler implements ReminderScheduler {
  const AthaarReminderScheduler();

  @override
  bool get isSchedulingSupported => AthaarNotifications.isSchedulingSupported;

  @override
  bool get supportsBootReschedule => AthaarNotifications.supportsBootReschedule;

  @override
  Future<bool> hasPermission() => AthaarNotifications.hasPermission();

  @override
  Future<bool> requestPermission() => AthaarNotifications.requestPermission();

  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    int? weekday,
  }) => AthaarNotifications.scheduleDaily(
    id: id,
    title: title,
    body: body,
    hour: hour,
    minute: minute,
    weekday: weekday,
  );

  @override
  Future<void> cancel(int id) => AthaarNotifications.cancel(id);
}

/// Persisted configuration for a local adhkar or Quran reading reminder.
class LocalReminderConfig {
  LocalReminderConfig({
    required this.id,
    required this.notificationId,
    required this.titleAr,
    required this.bodyAr,
    this.titleEn = '',
    this.bodyEn = '',
    required this.hour,
    required this.minute,
    required this.enabled,
    Set<int>? daysOfWeek,
  }) : daysOfWeek = Set<int>.unmodifiable(
         normalizeDaysOfWeek(daysOfWeek ?? allWeekdays),
       ) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Reminder id must not be empty.');
    }
    if (notificationId <= 0) {
      throw RangeError.value(
        notificationId,
        'notificationId',
        'must be a positive integer',
      );
    }
    validateTime(hour: hour, minute: minute);
  }

  /// ISO weekdays: 1 = Monday .. 7 = Sunday.
  static const Set<int> allWeekdays = <int>{1, 2, 3, 4, 5, 6, 7};

  final String id;
  final int notificationId;
  final String titleAr;
  final String bodyAr;
  final String titleEn;
  final String bodyEn;
  final int hour;
  final int minute;
  final bool enabled;
  final Set<int> daysOfWeek;

  bool get isEveryDay => daysOfWeek.length == allWeekdays.length;

  /// Validates that [hour] is in 0..23 and [minute] is in 0..59.
  static void validateTime({required int hour, required int minute}) {
    if (hour < 0 || hour > 23) {
      throw RangeError.range(hour, 0, 23, 'hour');
    }
    if (minute < 0 || minute > 59) {
      throw RangeError.range(minute, 0, 59, 'minute');
    }
  }

  /// Validates that [days] is non-empty and contains only ISO weekdays 1..7.
  static Set<int> normalizeDaysOfWeek(Set<int> days) {
    if (days.isEmpty) {
      throw ArgumentError.value(
        days,
        'daysOfWeek',
        'Must select at least 1 day.',
      );
    }
    for (final day in days) {
      if (day < DateTime.monday || day > DateTime.sunday) {
        throw RangeError.range(
          day,
          DateTime.monday,
          DateTime.sunday,
          'weekday',
        );
      }
    }
    final sorted = days.toList()..sort();
    return sorted.toSet();
  }

  String titleForLocale(String languageCode) {
    if (languageCode == 'en' && titleEn.trim().isNotEmpty) {
      return titleEn;
    }
    return titleAr;
  }

  String bodyForLocale(String languageCode) {
    if (languageCode == 'en' && bodyEn.trim().isNotEmpty) {
      return bodyEn;
    }
    return bodyAr;
  }

  String get formattedTime {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  LocalReminderConfig copyWith({
    String? titleAr,
    String? bodyAr,
    String? titleEn,
    String? bodyEn,
    int? hour,
    int? minute,
    bool? enabled,
    Set<int>? daysOfWeek,
  }) {
    return LocalReminderConfig(
      id: id,
      notificationId: notificationId,
      titleAr: titleAr ?? this.titleAr,
      bodyAr: bodyAr ?? this.bodyAr,
      titleEn: titleEn ?? this.titleEn,
      bodyEn: bodyEn ?? this.bodyEn,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      enabled: enabled ?? this.enabled,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'notificationId': notificationId,
    'titleAr': titleAr,
    'bodyAr': bodyAr,
    'titleEn': titleEn,
    'bodyEn': bodyEn,
    'hour': hour,
    'minute': minute,
    'enabled': enabled,
    'daysOfWeek': (daysOfWeek.toList()..sort()),
  };

  static LocalReminderConfig? tryFromJson(
    Map<String, Object?> json, {
    LocalReminderConfig? fallback,
  }) {
    final rawId = json['id'];
    final rawNotificationId = json['notificationId'];
    final rawTitleAr = json['titleAr'];
    final rawBodyAr = json['bodyAr'];
    final rawTitleEn = json['titleEn'];
    final rawBodyEn = json['bodyEn'];
    final rawHour = json['hour'];
    final rawMinute = json['minute'];
    final rawEnabled = json['enabled'];
    final rawDays = json['daysOfWeek'];

    if (rawId is! String || rawId.trim().isEmpty) {
      return null;
    }
    final resolvedNotificationId = rawNotificationId is int
        ? rawNotificationId
        : fallback?.notificationId;
    final resolvedTitleAr = rawTitleAr is String && rawTitleAr.isNotEmpty
        ? rawTitleAr
        : fallback?.titleAr;
    final resolvedBodyAr = rawBodyAr is String && rawBodyAr.isNotEmpty
        ? rawBodyAr
        : fallback?.bodyAr;

    if (resolvedNotificationId == null ||
        resolvedNotificationId <= 0 ||
        resolvedTitleAr == null ||
        resolvedBodyAr == null) {
      return null;
    }
    if (rawHour is! int || rawMinute is! int || rawEnabled is! bool) {
      return null;
    }
    if (rawHour < 0 || rawHour > 23 || rawMinute < 0 || rawMinute > 59) {
      return null;
    }

    Set<int> resolvedDays = fallback?.daysOfWeek ?? allWeekdays;
    if (rawDays is List<Object?>) {
      final parsedDays = <int>{};
      for (final d in rawDays) {
        if (d is int && d >= DateTime.monday && d <= DateTime.sunday) {
          parsedDays.add(d);
        }
      }
      if (parsedDays.isNotEmpty) {
        resolvedDays = parsedDays;
      }
    }

    return LocalReminderConfig(
      id: rawId,
      notificationId: resolvedNotificationId,
      titleAr: resolvedTitleAr,
      bodyAr: resolvedBodyAr,
      titleEn: rawTitleEn is String && rawTitleEn.isNotEmpty
          ? rawTitleEn
          : (fallback?.titleEn ?? ''),
      bodyEn: rawBodyEn is String && rawBodyEn.isNotEmpty
          ? rawBodyEn
          : (fallback?.bodyEn ?? ''),
      hour: rawHour,
      minute: rawMinute,
      enabled: rawEnabled,
      daysOfWeek: resolvedDays,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalReminderConfig &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          notificationId == other.notificationId &&
          titleAr == other.titleAr &&
          bodyAr == other.bodyAr &&
          titleEn == other.titleEn &&
          bodyEn == other.bodyEn &&
          hour == other.hour &&
          minute == other.minute &&
          enabled == other.enabled &&
          setEquals(daysOfWeek, other.daysOfWeek);

  @override
  int get hashCode => Object.hash(
    id,
    notificationId,
    titleAr,
    bodyAr,
    titleEn,
    bodyEn,
    hour,
    minute,
    enabled,
    Object.hashAllUnordered(daysOfWeek),
  );
}

enum ReminderScheduleStatus { applied, permissionDenied, unsupportedPlatform }

class ReminderApplyResult {
  const ReminderApplyResult({required this.status, required this.reminders});

  final ReminderScheduleStatus status;
  final List<LocalReminderConfig> reminders;

  bool get isSuccess => status == ReminderScheduleStatus.applied;
  bool get permissionDenied =>
      status == ReminderScheduleStatus.permissionDenied;
  bool get isUnsupported =>
      status == ReminderScheduleStatus.unsupportedPlatform;
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const AthaarReminderScheduler(),
);

final localRemindersRepositoryProvider = Provider<LocalRemindersRepository>((
  ref,
) {
  return LocalRemindersRepository(
    ref.watch(appDatabaseProvider),
    scheduler: ref.watch(reminderSchedulerProvider),
  );
});

/// Offline-first repository for personal adhkar and Quran reading reminders.
class LocalRemindersRepository {
  LocalRemindersRepository(
    this._database, {
    this.scheduler = const AthaarReminderScheduler(),
  });

  static const String metadataKey = 'reminders.local.configs.v1';

  final AppDatabase _database;
  final ReminderScheduler scheduler;

  /// Deterministic notification ID for a specific weekday slot (`1..7`).
  static int weekdaySlotId(int baseId, int weekday) => baseId * 10 + weekday;

  bool get isSchedulingSupported => scheduler.isSchedulingSupported;

  bool get supportsBootReschedule => scheduler.supportsBootReschedule;

  static List<LocalReminderConfig> defaultReminders() => <LocalReminderConfig>[
    LocalReminderConfig(
      id: 'morning_adhkar',
      notificationId: 4201,
      titleAr: 'أذكار الصباح',
      bodyAr: 'حان وقت أذكار الصباح. ابدأ يومك بذكر الله.',
      titleEn: 'Morning Adhkar',
      bodyEn: 'Time for your morning adhkar. Start your day with remembrance.',
      hour: 6,
      minute: 0,
      enabled: false,
    ),
    LocalReminderConfig(
      id: 'evening_adhkar',
      notificationId: 4202,
      titleAr: 'أذكار المساء',
      bodyAr: 'حان وقت أذكار المساء. خصص دقائق للذكر والطمأنينة.',
      titleEn: 'Evening Adhkar',
      bodyEn:
          'Time for your evening adhkar. Take a calm moment for remembrance.',
      hour: 17,
      minute: 30,
      enabled: false,
    ),
    LocalReminderConfig(
      id: 'quran_wird',
      notificationId: 4203,
      titleAr: 'ورد القرآن اليومي',
      bodyAr: 'حان وقت وردك اليومي من القرآن الكريم.',
      titleEn: 'Daily Quran Wird',
      bodyEn: 'Time for your daily Quran reading portion.',
      hour: 20,
      minute: 0,
      enabled: false,
    ),
  ];

  Future<bool> hasPermission() => scheduler.hasPermission();

  Future<bool> requestPermission() => scheduler.requestPermission();

  Future<void> _cancelAllSlots(int baseId) async {
    await scheduler.cancel(baseId);
    for (var weekday = DateTime.monday; weekday <= DateTime.sunday; weekday++) {
      await scheduler.cancel(weekdaySlotId(baseId, weekday));
    }
  }

  /// Loads reminder configs from Drift `app_metadata`, falling back safely to defaults.
  Future<List<LocalReminderConfig>> loadReminders() async {
    final defaults = defaultReminders();
    final defaultsById = <String, LocalReminderConfig>{
      for (final item in defaults) item.id: item,
    };

    try {
      final raw = await _database.readMetadata(metadataKey);
      if (raw == null || raw.trim().isEmpty) {
        return defaults;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        return defaults;
      }

      final parsedById = <String, LocalReminderConfig>{};
      final extras = <LocalReminderConfig>[];
      for (final entry in decoded) {
        if (entry is! Map<Object?, Object?>) {
          continue;
        }
        final map = Map<String, Object?>.from(entry);
        final rawId = map['id'];
        final fallback = rawId is String ? defaultsById[rawId] : null;
        final config = LocalReminderConfig.tryFromJson(map, fallback: fallback);
        if (config == null) {
          continue;
        }
        if (defaultsById.containsKey(config.id)) {
          parsedById[config.id] = config;
        } else if (!parsedById.containsKey(config.id)) {
          parsedById[config.id] = config;
          extras.add(config);
        }
      }

      if (parsedById.isEmpty) {
        return defaults;
      }

      return <LocalReminderConfig>[
        for (final item in defaults) parsedById[item.id] ?? item,
        ...extras,
      ];
    } catch (_) {
      return defaults;
    }
  }

  /// Adds a user-defined reminder. It starts disabled so the user explicitly
  /// chooses when to request notification permission and enable scheduling.
  Future<ReminderApplyResult> addCustomReminder({
    required String titleAr,
    required String bodyAr,
    required int hour,
    required int minute,
    Set<int>? daysOfWeek,
    String localeCode = 'ar',
  }) async {
    final title = titleAr.trim();
    final body = bodyAr.trim();
    if (title.isEmpty || body.isEmpty) {
      throw ArgumentError('Custom reminder title and message are required.');
    }
    LocalReminderConfig.validateTime(hour: hour, minute: minute);
    final current = await loadReminders();
    final nextNotificationId =
        current.fold<int>(
          4200,
          (highest, reminder) => reminder.notificationId > highest
              ? reminder.notificationId
              : highest,
        ) +
        1;
    final reminder = LocalReminderConfig(
      id: 'custom_$nextNotificationId',
      notificationId: nextNotificationId,
      titleAr: title,
      bodyAr: body,
      hour: hour,
      minute: minute,
      enabled: false,
      daysOfWeek: daysOfWeek ?? LocalReminderConfig.allWeekdays,
    );
    return saveReminders(<LocalReminderConfig>[
      ...current,
      reminder,
    ], localeCode: localeCode);
  }

  /// Deletes only user-created reminders; built-in reminders remain protected.
  Future<ReminderApplyResult> deleteCustomReminder({
    required String id,
    String localeCode = 'ar',
  }) async {
    if (!id.startsWith('custom_')) {
      throw ArgumentError.value(
        id,
        'id',
        'Only custom reminders can be deleted.',
      );
    }
    final current = await loadReminders();
    final index = current.indexWhere((reminder) => reminder.id == id);
    if (index < 0) {
      throw ArgumentError.value(id, 'id', 'Unknown custom reminder id.');
    }
    final removed = current[index];
    // The removed reminder is absent from the updated list, so cancel its
    // persisted OS notification slots explicitly before saving the remainder.
    await _cancelAllSlots(removed.notificationId);
    final updated = List<LocalReminderConfig>.of(current)..removeAt(index);
    return saveReminders(updated, localeCode: localeCode);
  }

  Future<ReminderApplyResult> setReminderEnabled({
    required String id,
    required bool enabled,
    String localeCode = 'ar',
  }) async {
    final current = await loadReminders();
    final index = current.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw ArgumentError.value(id, 'id', 'Unknown local reminder id.');
    }
    final updated = List<LocalReminderConfig>.of(current);
    updated[index] = current[index].copyWith(enabled: enabled);
    return saveReminders(updated, localeCode: localeCode);
  }

  Future<ReminderApplyResult> updateReminderTime({
    required String id,
    required int hour,
    required int minute,
    String localeCode = 'ar',
  }) async {
    LocalReminderConfig.validateTime(hour: hour, minute: minute);
    final current = await loadReminders();
    final index = current.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw ArgumentError.value(id, 'id', 'Unknown local reminder id.');
    }
    final updated = List<LocalReminderConfig>.of(current);
    updated[index] = current[index].copyWith(hour: hour, minute: minute);
    return saveReminders(updated, localeCode: localeCode);
  }

  Future<ReminderApplyResult> updateReminderDays({
    required String id,
    required Set<int> daysOfWeek,
    String localeCode = 'ar',
  }) async {
    final normalized = LocalReminderConfig.normalizeDaysOfWeek(daysOfWeek);
    final current = await loadReminders();
    final index = current.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw ArgumentError.value(id, 'id', 'Unknown local reminder id.');
    }
    final updated = List<LocalReminderConfig>.of(current);
    updated[index] = current[index].copyWith(daysOfWeek: normalized);
    return saveReminders(updated, localeCode: localeCode);
  }

  /// Validates, schedules/cancels via [ReminderScheduler], and persists to Drift.
  /// Always cancels all slots (daily + weekday) before scheduling to prevent duplicates.
  Future<ReminderApplyResult> saveReminders(
    List<LocalReminderConfig> reminders, {
    String localeCode = 'ar',
  }) async {
    final seenIds = <String>{};
    final seenNotificationIds = <int>{};
    for (final reminder in reminders) {
      LocalReminderConfig.validateTime(
        hour: reminder.hour,
        minute: reminder.minute,
      );
      LocalReminderConfig.normalizeDaysOfWeek(reminder.daysOfWeek);
      if (!seenIds.add(reminder.id)) {
        throw ArgumentError.value(
          reminder.id,
          'reminders',
          'Duplicate reminder id.',
        );
      }
      if (!seenNotificationIds.add(reminder.notificationId)) {
        throw ArgumentError.value(
          reminder.notificationId,
          'reminders',
          'Duplicate notificationId.',
        );
      }
    }

    final anyEnabled = reminders.any((item) => item.enabled);
    if (anyEnabled) {
      final granted = await scheduler.hasPermission();
      if (!granted) {
        final disabledList = <LocalReminderConfig>[];
        for (final reminder in reminders) {
          await _cancelAllSlots(reminder.notificationId);
          disabledList.add(reminder.copyWith(enabled: false));
        }
        await _persistReminders(disabledList);
        return ReminderApplyResult(
          status: ReminderScheduleStatus.permissionDenied,
          reminders: List<LocalReminderConfig>.unmodifiable(disabledList),
        );
      }
    }

    final appliedList = <LocalReminderConfig>[];
    var unsupported = false;
    for (final reminder in reminders) {
      // Cancel all daily/weekday slots first so no stale alarms remain.
      await _cancelAllSlots(reminder.notificationId);
      if (reminder.enabled) {
        try {
          if (reminder.isEveryDay) {
            await scheduler.scheduleDaily(
              id: reminder.notificationId,
              title: reminder.titleForLocale(localeCode),
              body: reminder.bodyForLocale(localeCode),
              hour: reminder.hour,
              minute: reminder.minute,
            );
          } else {
            final sortedDays = reminder.daysOfWeek.toList()..sort();
            for (final weekday in sortedDays) {
              await scheduler.scheduleDaily(
                id: weekdaySlotId(reminder.notificationId, weekday),
                title: reminder.titleForLocale(localeCode),
                body: reminder.bodyForLocale(localeCode),
                hour: reminder.hour,
                minute: reminder.minute,
                weekday: weekday,
              );
            }
          }
          appliedList.add(reminder);
        } on UnsupportedError {
          unsupported = true;
          appliedList.add(reminder.copyWith(enabled: false));
        }
      } else {
        appliedList.add(reminder);
      }
    }

    await _persistReminders(appliedList);
    return ReminderApplyResult(
      status: unsupported
          ? ReminderScheduleStatus.unsupportedPlatform
          : ReminderScheduleStatus.applied,
      reminders: List<LocalReminderConfig>.unmodifiable(appliedList),
    );
  }

  /// Re-applies persisted reminders (e.g., on app launch or after device reboot).
  Future<ReminderApplyResult> rescheduleEnabled({
    String localeCode = 'ar',
  }) async {
    final current = await loadReminders();
    return saveReminders(current, localeCode: localeCode);
  }

  Future<void> resetToDefaults() async {
    final current = await loadReminders();
    for (final reminder in current) {
      await _cancelAllSlots(reminder.notificationId);
    }
    final defaults = defaultReminders();
    await _persistReminders(defaults);
  }

  Future<void> _persistReminders(List<LocalReminderConfig> reminders) {
    final encoded = jsonEncode(
      reminders.map((item) => item.toJson()).toList(growable: false),
    );
    return _database.saveMetadata(key: metadataKey, value: encoded);
  }
}
