import 'package:athaar/app/athaar_app.dart';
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
  testWidgets('renders the refreshed Arabic home screen on startup', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AthaarApp()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('أهلاً بك في أثَر'), findsOneWidget);
    expect(find.text('مسارك'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);
  });

  testWidgets(
    'does not expose stale test downloads before production signing',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: SettingsScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('تنزيل التطبيق'), findsOneWidget);
      expect(
        find.textContaining('روابط النسخ التجريبية أزيلت من واجهة المستخدم'),
        findsOneWidget,
      );

      // No temporary test release, expiring Actions run, or unpublished
      // platform package is presented as a distributable download.
      expect(find.text('Android — نسخة اختبار'), findsNothing);
      expect(find.text('Windows — مثبت تجريبي'), findsNothing);
      expect(find.text('iPhone و iPad'), findsNothing);
      expect(find.text('النسخة الخفيفة'), findsNothing);
      expect(find.textContaining('v0.2.1-test'), findsNothing);
      expect(find.textContaining('45697658826'), findsNothing);
    },
  );

  testWidgets(
    'navigates from Home -> Settings -> Reminders, Backup, Notifications, and About',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.initializeDefaults();

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reminderSchedulerProvider.overrideWithValue(_TestReminderScheduler()),
          localeProvider.overrideWith(
            () => LocaleController(initialLocale: const Locale('ar')),
          ),
          themeModeProvider.overrideWith(
            () => ThemeModeController(initialThemeMode: ThemeMode.light),
          ),
          textScaleProvider.overrideWith(TextScaleController.new),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final router = container.read(appRouterProvider);

      Future<void> tapFullyVisible(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();

        final targetRect = tester.getRect(target);
        final viewport =
            Offset.zero &
            (tester.view.physicalSize / tester.view.devicePixelRatio);
        expect(
          targetRect.left >= viewport.left &&
              targetRect.top >= viewport.top &&
              targetRect.right <= viewport.right &&
              targetRect.bottom <= viewport.bottom,
          isTrue,
          reason:
              'The target must be fully inside the test viewport before tapping: $targetRect / $viewport',
        );

        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AthaarTheme.light,
            locale: const Locale('ar'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      final remindersTile = find.text('التذكيرات المحلية للأذكار والورد');
      await tapFullyVisible(remindersTile);
      expect(find.byType(LocalRemindersScreen), findsOneWidget);
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();

      final backupTile = find.text('النسخ الاحتياطي والاستعادة');
      await tapFullyVisible(backupTile);
      expect(find.byType(BackupRestoreScreen), findsOneWidget);
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();

      final notificationsTile = find.text('الإشعارات والتذكيرات');
      await tapFullyVisible(notificationsTile);
      expect(find.byType(NotificationsScreen), findsOneWidget);

      await tapFullyVisible(
        find.byKey(const ValueKey('open_local_reminders_tile')),
      );
      expect(find.byType(LocalRemindersScreen), findsOneWidget);
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();

      final aboutTile = find.text('حول التطبيق والمصادر');
      await tapFullyVisible(aboutTile);
      expect(find.byType(AboutScreen), findsOneWidget);

      for (final resource in kAthaarContentResources) {
        final cardFinder = find.byKey(ValueKey('about_source_${resource.id}'));
        await tester.ensureVisible(cardFinder);
        await tester.pumpAndSettle();
        expect(cardFinder, findsOneWidget);

        final expectedBadge = switch (resource.distributionClass) {
          ContentDistributionClass.bundledOffline => 'مضمّن دون إنترنت',
          ContentDistributionClass.userDownloadedOffline =>
            'تنزيل يطلبه المستخدم (متاح دون إنترنت بعد التنزيل)',
          ContentDistributionClass.onlineOnly =>
            'عبر الإنترنت فقط — لا يوجد حفظ دون اتصال',
          ContentDistributionClass.onlineWithLocalCache =>
            'عبر الإنترنت مع حفظ مؤقت محدد',
          ContentDistributionClass.approvedNotIntegrated =>
            'الحقوق واضحة — لم يُدمج الملف بعد',
          ContentDistributionClass.blocked =>
            'محجوب للتوزيع العام / بانتظار توثيق الحقوق',
        };
        expect(
          find.descendant(of: cardFinder, matching: find.text(expectedBadge)),
          findsOneWidget,
          reason:
              'The About card for ${resource.id} must show its own policy badge.',
        );
      }

      // Verify core top-level routes resolve cleanly.
      router.go('/quran/index');
      await tester.pumpAndSettle();
      expect(find.byType(QuranScreen), findsOneWidget);

      // A completed search with no matches must not look like an untouched
      // index. Clearing it restores the surah list.
      await tester.enterText(
        find.byType(TextField).first,
        'athaar-no-matching-ayah-query-987654',
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('لا توجد نتائج لهذا البحث.'), findsOneWidget);
      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pumpAndSettle();
      expect(find.text('لا توجد نتائج لهذا البحث.'), findsNothing);

      router.go('/adhkar');
      await tester.pumpAndSettle();
      expect(find.byType(AdhkarLibraryScreen), findsOneWidget);

      router.go('/memorization');
      await tester.pumpAndSettle();
      expect(find.byType(MemorizationScreen), findsOneWidget);

      router.go('/impact');
      await tester.pumpAndSettle();
      expect(find.byType(PersonalImpactScreen), findsOneWidget);
    },
  );
}
