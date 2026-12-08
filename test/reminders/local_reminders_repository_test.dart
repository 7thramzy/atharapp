import 'dart:io';

import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeReminderScheduler implements ReminderScheduler {
  bool permissionGranted = true;
  bool requestPermissionResult = true;
  bool throwUnsupportedOnSchedule = false;
  bool schedulingSupported = true;
  bool bootRescheduleSupported = true;

  int hasPermissionCalls = 0;
  int requestPermissionCalls = 0;
  final List<String> callLog = <String>[];
  final Map<
    int,
    ({String title, String body, int hour, int minute, int? weekday})
  >
  activeSchedules =
      <
        int,
        ({String title, String body, int hour, int minute, int? weekday})
      >{};

  @override
  bool get isSchedulingSupported => schedulingSupported;

  @override
  bool get supportsBootReschedule => bootRescheduleSupported;

  @override
  Future<bool> hasPermission() async {
    hasPermissionCalls++;
    callLog.add('hasPermission');
    return permissionGranted;
  }

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    callLog.add('requestPermission');
    permissionGranted = requestPermissionResult;
    return permissionGranted;
  }

  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    int? weekday,
  }) async {
    callLog.add(
      weekday == null
          ? 'scheduleDaily:$id@$hour:$minute'
          : 'scheduleDaily:$id@$hour:$minute/w$weekday',
    );
    if (throwUnsupportedOnSchedule) {
      throw UnsupportedError('Unsupported test platform');
    }
    activeSchedules[id] = (
      title: title,
      body: body,
      hour: hour,
      minute: minute,
      weekday: weekday,
    );
  }

  @override
  Future<void> cancel(int id) async {
    callLog.add('cancel:$id');
    activeSchedules.remove(id);
  }
}

void main() {
  group('LocalRemindersRepository', () {
    late AppDatabase database;
    late _FakeReminderScheduler scheduler;
    late LocalRemindersRepository repository;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      await database.initializeDefaults();
      scheduler = _FakeReminderScheduler();
      repository = LocalRemindersRepository(database, scheduler: scheduler);
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'returns default offline reminders with stable notification IDs',
      () async {
        final reminders = await repository.loadReminders();

        expect(reminders, hasLength(3));
        expect(reminders.map((r) => r.id).toList(), [
          'morning_adhkar',
          'evening_adhkar',
          'quran_wird',
        ]);
        expect(reminders[0].titleAr, 'أذكار الصباح');
        expect(reminders[0].hour, 6);
        expect(reminders[0].minute, 0);
        expect(reminders[0].enabled, isFalse);

        expect(reminders[1].titleAr, 'أذكار المساء');
        expect(reminders[1].hour, 17);
        expect(reminders[1].minute, 30);
        expect(reminders[1].enabled, isFalse);

        expect(reminders[2].titleAr, 'ورد القرآن اليومي');
        expect(reminders[2].hour, 20);
        expect(reminders[2].minute, 0);
        expect(reminders[2].enabled, isFalse);

        expect(reminders.map((r) => r.notificationId).toSet(), hasLength(3));
      },
    );

    test(
      'creates, persists, enables and deletes a custom reminder offline',
      () async {
        final added = await repository.addCustomReminder(
          titleAr: 'ورد المراجعة',
          bodyAr: 'حان وقت المراجعة',
          hour: 19,
          minute: 15,
          daysOfWeek: const {DateTime.monday, DateTime.friday},
        );
        expect(added.isSuccess, isTrue);
        final custom = added.reminders.singleWhere(
          (reminder) => reminder.id.startsWith('custom_'),
        );
        expect(custom.enabled, isFalse);
        expect(custom.hour, 19);
        expect(custom.minute, 15);
        expect(custom.daysOfWeek, {DateTime.monday, DateTime.friday});

        final reopened = LocalRemindersRepository(
          database,
          scheduler: scheduler,
        );
        expect(
          (await reopened.loadReminders()).any((item) => item.id == custom.id),
          isTrue,
        );

        final enabled = await reopened.setReminderEnabled(
          id: custom.id,
          enabled: true,
        );
        expect(enabled.isSuccess, isTrue);
        expect(scheduler.activeSchedules.keys.toSet(), {
          custom.notificationId * 10 + DateTime.monday,
          custom.notificationId * 10 + DateTime.friday,
        });

        final deleted = await reopened.deleteCustomReminder(id: custom.id);
        expect(deleted.isSuccess, isTrue);
        expect(deleted.reminders, hasLength(3));
        expect(deleted.reminders.any((item) => item.id == custom.id), isFalse);
        expect(
          scheduler.activeSchedules.keys.any(
            (id) =>
                id == custom.notificationId ||
                id == custom.notificationId * 10 + DateTime.monday ||
                id == custom.notificationId * 10 + DateTime.friday,
          ),
          isFalse,
        );
      },
    );

    test(
      'rejects empty custom reminder content and protects built-in reminders',
      () async {
        await expectLater(
          repository.addCustomReminder(
            titleAr: ' ',
            bodyAr: 'نص',
            hour: 8,
            minute: 0,
          ),
          throwsA(isA<ArgumentError>()),
        );
        await expectLater(
          repository.deleteCustomReminder(id: 'morning_adhkar'),
          throwsA(isA<ArgumentError>()),
        );
      },
    );

    test('saves and restores settings in Drift in-memory DB across repository re-instantiation without network', () async {
      await repository.setReminderEnabled(id: 'morning_adhkar', enabled: true);
      await repository.updateReminderTime(
        id: 'morning_adhkar',
        hour: 5,
        minute: 45,
      );
      await repository.setReminderEnabled(id: 'quran_wird', enabled: true);

      final rawMetadata = await database.readMetadata(
        LocalRemindersRepository.metadataKey,
      );
      expect(rawMetadata, isNotNull);
      expect(rawMetadata, contains('morning_adhkar'));

      // Re-create repository against the same Drift in-memory DB.
      final reopenedRepo = LocalRemindersRepository(
        database,
        scheduler: _FakeReminderScheduler(),
      );
      final restored = await reopenedRepo.loadReminders();

      final morning = restored.firstWhere((r) => r.id == 'morning_adhkar');
      final evening = restored.firstWhere((r) => r.id == 'evening_adhkar');
      final quran = restored.firstWhere((r) => r.id == 'quran_wird');

      expect(morning.enabled, isTrue);
      expect(morning.hour, 5);
      expect(morning.minute, 45);
      expect(evening.enabled, isFalse);
      expect(quran.enabled, isTrue);
      expect(quran.hour, 20);
      expect(quran.minute, 0);
    });

    test(
      'persists reminder configs across AppDatabase close and reopen offline',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'athaar_reminders_reopen_',
        );
        final dbFile = File('${tempDir.path}/reminders.sqlite');

        final firstDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        try {
          await firstDb.initializeDefaults();
          final firstRepo = LocalRemindersRepository(
            firstDb,
            scheduler: _FakeReminderScheduler(),
          );
          await firstRepo.setReminderEnabled(
            id: 'evening_adhkar',
            enabled: true,
          );
          await firstRepo.updateReminderTime(
            id: 'evening_adhkar',
            hour: 18,
            minute: 15,
          );
        } finally {
          await firstDb.close();
        }

        final reopenedDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        try {
          await reopenedDb.initializeDefaults();
          final reopenedRepo = LocalRemindersRepository(
            reopenedDb,
            scheduler: _FakeReminderScheduler(),
          );
          final restored = await reopenedRepo.loadReminders();
          final evening = restored.firstWhere((r) => r.id == 'evening_adhkar');

          expect(evening.enabled, isTrue);
          expect(evening.hour, 18);
          expect(evening.minute, 15);
        } finally {
          await reopenedDb.close();
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        }
      },
    );

    test('calls cancel before scheduleDaily on enable and time updates to prevent duplicate schedules', () async {
      final enableResult = await repository.setReminderEnabled(
        id: 'morning_adhkar',
        enabled: true,
      );
      expect(enableResult.isSuccess, isTrue);

      final morningId = enableResult.reminders
          .firstWhere((r) => r.id == 'morning_adhkar')
          .notificationId;

      final firstCancelIndex = scheduler.callLog.indexOf('cancel:$morningId');
      final firstScheduleIndex = scheduler.callLog.indexOf(
        'scheduleDaily:$morningId@6:0',
      );
      expect(firstCancelIndex, isNonNegative);
      expect(firstScheduleIndex, greaterThan(firstCancelIndex));
      expect(scheduler.activeSchedules.keys.toList(), [morningId]);

      scheduler.callLog.clear();

      final timeResult = await repository.updateReminderTime(
        id: 'morning_adhkar',
        hour: 6,
        minute: 25,
      );
      expect(timeResult.isSuccess, isTrue);

      final secondCancelIndex = scheduler.callLog.indexOf('cancel:$morningId');
      final secondScheduleIndex = scheduler.callLog.indexOf(
        'scheduleDaily:$morningId@6:25',
      );
      expect(secondCancelIndex, isNonNegative);
      expect(secondScheduleIndex, greaterThan(secondCancelIndex));
      expect(scheduler.activeSchedules.keys.toList(), [morningId]);
      expect(scheduler.activeSchedules[morningId]?.hour, 6);
      expect(scheduler.activeSchedules[morningId]?.minute, 25);

      scheduler.callLog.clear();
      await repository.rescheduleEnabled();
      final thirdCancelIndex = scheduler.callLog.indexOf('cancel:$morningId');
      final thirdScheduleIndex = scheduler.callLog.indexOf(
        'scheduleDaily:$morningId@6:25',
      );
      expect(thirdCancelIndex, isNonNegative);
      expect(thirdScheduleIndex, greaterThan(thirdCancelIndex));
      expect(scheduler.activeSchedules, hasLength(1));
    });

    test(
      'calls cancel without scheduleDaily when disabling a reminder',
      () async {
        final enabled = await repository.setReminderEnabled(
          id: 'quran_wird',
          enabled: true,
        );
        final quranId = enabled.reminders
            .firstWhere((r) => r.id == 'quran_wird')
            .notificationId;
        expect(scheduler.activeSchedules.containsKey(quranId), isTrue);

        scheduler.callLog.clear();
        final disabled = await repository.setReminderEnabled(
          id: 'quran_wird',
          enabled: false,
        );

        expect(disabled.isSuccess, isTrue);
        expect(
          disabled.reminders.firstWhere((r) => r.id == 'quran_wird').enabled,
          isFalse,
        );
        expect(scheduler.callLog, contains('cancel:$quranId'));
        expect(
          scheduler.callLog.where(
            (entry) => entry.startsWith('scheduleDaily:'),
          ),
          isEmpty,
        );
        expect(scheduler.activeSchedules.containsKey(quranId), isFalse);
      },
    );

    test(
      'handles permissionDenied gracefully without crashing or scheduling',
      () async {
        scheduler.permissionGranted = false;
        scheduler.requestPermissionResult = false;

        final result = await repository.setReminderEnabled(
          id: 'morning_adhkar',
          enabled: true,
        );

        expect(result.status, ReminderScheduleStatus.permissionDenied);
        expect(result.permissionDenied, isTrue);
        expect(result.isSuccess, isFalse);
        expect(
          scheduler.callLog.where(
            (entry) => entry.startsWith('scheduleDaily:'),
          ),
          isEmpty,
        );
        expect(scheduler.activeSchedules, isEmpty);

        final persisted = await repository.loadReminders();
        expect(
          persisted.firstWhere((r) => r.id == 'morning_adhkar').enabled,
          isFalse,
        );

        // Permission denied on request does not throw.
        expect(await repository.requestPermission(), isFalse);
        expect(scheduler.requestPermissionCalls, 1);

        // Granting permission later allows scheduling cleanly.
        scheduler.requestPermissionResult = true;
        expect(await repository.requestPermission(), isTrue);

        final retryResult = await repository.setReminderEnabled(
          id: 'morning_adhkar',
          enabled: true,
        );
        expect(retryResult.isSuccess, isTrue);
        expect(scheduler.activeSchedules, hasLength(1));
      },
    );

    test('handles UnsupportedError from scheduler without crashing', () async {
      scheduler.permissionGranted = true;
      scheduler.throwUnsupportedOnSchedule = true;

      final result = await repository.setReminderEnabled(
        id: 'morning_adhkar',
        enabled: true,
      );

      expect(result.status, ReminderScheduleStatus.unsupportedPlatform);
      expect(result.isUnsupported, isTrue);
      expect(
        result.reminders.firstWhere((r) => r.id == 'morning_adhkar').enabled,
        isFalse,
      );
    });

    test('validates hour (0..23) and minute (0..59) bounds', () async {
      final minBoundary = await repository.updateReminderTime(
        id: 'morning_adhkar',
        hour: 0,
        minute: 0,
      );
      expect(minBoundary.isSuccess, isTrue);
      expect(
        minBoundary.reminders.firstWhere((r) => r.id == 'morning_adhkar').hour,
        0,
      );
      expect(
        minBoundary.reminders
            .firstWhere((r) => r.id == 'morning_adhkar')
            .minute,
        0,
      );

      final maxBoundary = await repository.updateReminderTime(
        id: 'morning_adhkar',
        hour: 23,
        minute: 59,
      );
      expect(maxBoundary.isSuccess, isTrue);
      expect(
        maxBoundary.reminders.firstWhere((r) => r.id == 'morning_adhkar').hour,
        23,
      );
      expect(
        maxBoundary.reminders
            .firstWhere((r) => r.id == 'morning_adhkar')
            .minute,
        59,
      );

      for (final invalid in [
        (hour: -1, minute: 0),
        (hour: 24, minute: 0),
        (hour: 99, minute: 30),
        (hour: 12, minute: -1),
        (hour: 12, minute: 60),
        (hour: 12, minute: 120),
      ]) {
        expect(
          () => LocalReminderConfig(
            id: 'test_id',
            notificationId: 9999,
            titleAr: 'اختبار',
            bodyAr: 'نص',
            hour: invalid.hour,
            minute: invalid.minute,
            enabled: false,
          ),
          throwsA(isA<RangeError>()),
        );

        await expectLater(
          repository.updateReminderTime(
            id: 'morning_adhkar',
            hour: invalid.hour,
            minute: invalid.minute,
          ),
          throwsA(isA<RangeError>()),
        );
      }

      // Previous valid persisted value remains intact.
      final persisted = await repository.loadReminders();
      final morning = persisted.firstWhere((r) => r.id == 'morning_adhkar');
      expect(morning.hour, 23);
      expect(morning.minute, 59);
    });

    test(
      'falls back to defaults when stored metadata JSON is corrupted',
      () async {
        await database.saveMetadata(
          key: LocalRemindersRepository.metadataKey,
          value: '{corrupted-json',
        );

        final reminders = await repository.loadReminders();
        expect(reminders, LocalRemindersRepository.defaultReminders());
      },
    );

    test('schedules per-weekday slots for day subsets and cleans up stale slots when switching back to daily', () async {
      await repository.setReminderEnabled(id: 'morning_adhkar', enabled: true);
      expect(scheduler.activeSchedules.keys.toList(), [4201]);

      final subsetResult = await repository.updateReminderDays(
        id: 'morning_adhkar',
        daysOfWeek: const {DateTime.monday, DateTime.thursday},
      );
      expect(subsetResult.isSuccess, isTrue);
      expect(scheduler.activeSchedules.containsKey(4201), isFalse);
      expect(scheduler.activeSchedules.keys.toSet(), {42011, 42014});
      expect(scheduler.activeSchedules[42011]?.weekday, DateTime.monday);
      expect(scheduler.activeSchedules[42014]?.weekday, DateTime.thursday);

      // Persisted days survive reopen and rescheduleEnabled restores the exact weekday slots.
      final reopenedRepo = LocalRemindersRepository(
        database,
        scheduler: scheduler,
      );
      final loaded = await reopenedRepo.loadReminders();
      final morning = loaded.firstWhere((r) => r.id == 'morning_adhkar');
      expect(morning.daysOfWeek, {DateTime.monday, DateTime.thursday});

      scheduler.activeSchedules.clear();
      await reopenedRepo.rescheduleEnabled();
      expect(scheduler.activeSchedules.keys.toSet(), {42011, 42014});

      // Switching back to every day cancels weekday slots and schedules base daily ID.
      await reopenedRepo.updateReminderDays(
        id: 'morning_adhkar',
        daysOfWeek: LocalReminderConfig.allWeekdays,
      );
      expect(scheduler.activeSchedules.keys.toList(), [4201]);
    });

    test('rejects empty or out-of-range weekday selections', () async {
      expect(
        () => LocalReminderConfig.normalizeDaysOfWeek(<int>{}),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => LocalReminderConfig.normalizeDaysOfWeek(<int>{0}),
        throwsA(isA<RangeError>()),
      );
      expect(
        () => LocalReminderConfig.normalizeDaysOfWeek(<int>{8}),
        throwsA(isA<RangeError>()),
      );
    });
  });
}
