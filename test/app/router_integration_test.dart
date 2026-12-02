import 'package:athaar/app/router/app_router.dart';
import 'package:athaar/core/content/content_distribution_manifest.dart';
import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/athaar_theme.dart';
import 'package:athaar/core/design_system/text_scale_controller.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/features/adhkar/presentation/adhkar_library_screen.dart';
import 'package:athaar/features/backup/presentation/backup_restore_screen.dart';
import 'package:athaar/features/home/presentation/home_screen.dart';
import 'package:athaar/features/mvp/presentation/mvp_screens.dart';
import 'package:athaar/features/notifications/presentation/notifications_screen.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
import 'package:athaar/features/reminders/presentation/local_reminders_screen.dart';
import 'package:athaar/features/settings/presentation/about_screen.dart';
import 'package:athaar/features/settings/presentation/settings_screen.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TestReminderScheduler implements ReminderScheduler {
  @override
  bool get isSchedulingSupported => true;

  @override
  bool get supportsBootReschedule => true;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    int? weekday,
  }) async {}
}

void main() {
  Future<({AppDatabase db, ProviderContainer container})> pumpRouterApp(
    WidgetTester tester, {
    ThemeData? theme,
    Locale locale = const Locale('ar'),
  }) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        reminderSchedulerProvider.overrideWithValue(_TestReminderScheduler()),
        localeProvider.overrideWith(
          () => LocaleController(initialLocale: locale),
        ),
        themeModeProvider.overrideWith(
          () => ThemeModeController(initialThemeMode: ThemeMode.light),
        ),
        textScaleProvider.overrideWith(TextScaleController.new),
      ],
    );

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: theme ?? AthaarTheme.light,
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (db: db, container: container);
  }

  testWidgets('navigates from Home -> Settings -> Reminders, Backup, About, and Notifications', (
    tester,
  ) async {
    final env = await pumpRouterApp(tester);
    addTearDown(() async {
      env.container.dispose();
      await env.db.close();
    });

    expect(find.byType(HomeScreen), findsOneWidget);

    // Open Settings from Home AppBar.
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Navigate to Local Reminders from Settings.
    final remindersTile = find.text('التذكيرات المحلية للأذكار والورد');
    await tester.scrollUntilVisible(remindersTile, 200);
    await tester.tap(remindersTile);
    await tester.pumpAndSettle();
    expect(find.byType(LocalRemindersScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Navigate to Backup & Restore from Settings.
    final backupTile = find.text('النسخ الاحتياطي والاستعادة');
    await tester.scrollUntilVisible(backupTile, 200);
    await tester.tap(backupTile);
    await tester.pumpAndSettle();
    expect(find.byType(BackupRestoreScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Navigate to Notifications & open Local Reminders from NotificationsScreen.
    final notificationsTile = find.text('الإشعارات والتنبيهات');
    await tester.scrollUntilVisible(notificationsTile, 200);
    await tester.tap(notificationsTile);
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('open_local_reminders_tile')));
    await tester.pumpAndSettle();
    expect(find.byType(LocalRemindersScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Navigate to AboutScreen from Settings and verify distribution manifest cards.
    final aboutTile = find.text('حول التطبيق والمصادر');
    await tester.scrollUntilVisible(aboutTile, 200);
    await tester.tap(aboutTile);
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);

    for (final resource in kAthaarContentResources) {
      final cardFinder = find.byKey(ValueKey('about_source_${resource.id}'));
      await tester.scrollUntilVisible(cardFinder, 250);
      expect(cardFinder, findsOneWidget);
    }
    expect(find.textContaining('مضمّن دون إنترنت'), findsWidgets);
    expect(find.textContaining('تنزيل يطلبه المستخدم'), findsWidgets);
    expect(find.textContaining('محجوب للتوزيع العام'), findsWidgets);
  });

  testWidgets('navigates across bottom-bar destinations cleanly', (
    tester,
  ) async {
    final env = await pumpRouterApp(tester);
    addTearDown(() async {
      env.container.dispose();
      await env.db.close();
    });

    final router = env.container.read(appRouterProvider);
    router.go('/quran');
    await tester.pumpAndSettle();
    expect(find.byType(QuranScreen), findsOneWidget);

    router.go('/adhkar');
    await tester.pumpAndSettle();
    expect(find.byType(AdhkarLibraryScreen), findsOneWidget);

    router.go('/memorization');
    await tester.pumpAndSettle();
    expect(find.byType(MemorizationScreen), findsOneWidget);

    router.go('/impact');
    await tester.pumpAndSettle();
    expect(find.byType(PersonalImpactScreen), findsOneWidget);
  });
}
