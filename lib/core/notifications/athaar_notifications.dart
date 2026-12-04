import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class AthaarNotifications {
  AthaarNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _settingsChannel = MethodChannel(
    'com.athaar.athaar/notification_settings',
  );
  static bool _initialized = false;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
        'athaar_reminders',
        'تذكيرات أثَر',
        channelDescription: 'تذكيرات القراءة والأذكار التي يحددها المستخدم',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );

  static const NotificationDetails _details = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  static Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform)) {
      _initialized = true;
      return;
    }
    tz_data.initializeTimeZones();
    final deviceZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(deviceZone.identifier));
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'athaar_reminders',
        'تذكيرات أثَر',
        description: 'تذكيرات القراءة والأذكار التي يحددها المستخدم',
        importance: Importance.defaultImportance,
      ),
    );
    // FCM uses this channel for background/terminated-state broadcasts too.
    // Create it during normal app initialization, not only after a foreground
    // message arrives, so Android can always display admin announcements.
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'athaar_announcements',
        'إعلانات وتنبيهات أثَر',
        description: 'الإعلانات والتنبيهات المرسلة من إدارة أثَر',
        importance: Importance.high,
      ),
    );
    _initialized = true;
  }

  /// Checks OS notification permission locally without requiring Firebase.
  static Future<bool> hasPermission() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform)) {
      return false;
    }
    try {
      await initialize();
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.areNotificationsEnabled() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final status = await ios?.checkPermissions();
        return status?.isEnabled ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macos = _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        final status = await macos?.checkPermissions();
        return status?.isEnabled ?? false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the OS notification settings for this app when supported.
  /// Returns false when unsupported or unavailable (e.g., desktop/tests).
  static Future<bool> openAppSettings() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return false;
    }
    try {
      final opened = await _settingsChannel.invokeMethod<bool>(
        'openNotificationSettings',
      );
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform)) {
      return false;
    }
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final androidGranted = await android?.requestNotificationsPermission();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final macos = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    final iosGranted = await ios?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    return androidGranted ??
        iosGranted ??
        await macos?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  /// Whether the current host platform supports local OS scheduled reminders.
  static bool get isSchedulingSupported =>
      !kIsWeb &&
      [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ].contains(defaultTargetPlatform);

  /// Whether scheduled reminders survive device reboots via OS receivers/APIs.
  static bool get supportsBootReschedule =>
      !kIsWeb &&
      [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ].contains(defaultTargetPlatform);

  /// Displays a foreground administrator broadcast using its own channel.
  static Future<void> showAdminBroadcast({
    required String title,
    required String body,
  }) async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return;
    }
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'athaar_announcements',
        'إعلانات وتنبيهات أثَر',
        channelDescription: 'الإعلانات والتنبيهات المرسلة من إدارة أثَر',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    final id = DateTime.now().microsecondsSinceEpoch.remainder(0x7fffffff);
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  static Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    int? weekday,
  }) async {
    if (!isSchedulingSupported) {
      throw UnsupportedError(
        'Local reminders are currently supported on Android and Apple devices.',
      );
    }
    await initialize();
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw RangeError('Invalid local reminder time.');
    }
    if (weekday != null &&
        (weekday < DateTime.monday || weekday > DateTime.sunday)) {
      throw RangeError.range(
        weekday,
        DateTime.monday,
        DateTime.sunday,
        'weekday',
      );
    }
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (weekday != null) {
      while (scheduled.weekday != weekday || !scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
    } else if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: weekday != null
          ? DateTimeComponents.dayOfWeekAndTime
          : DateTimeComponents.time,
    );
  }

  static Future<void> cancel(int id) async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform)) {
      return;
    }
    await initialize();
    await _plugin.cancel(id: id);
  }

  static Future<List<PendingNotificationRequest>> pending() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform)) {
      return const [];
    }
    await initialize();
    return _plugin.pendingNotificationRequests();
  }
}
