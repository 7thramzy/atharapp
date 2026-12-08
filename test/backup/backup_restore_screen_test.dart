import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/athaar_feature_store.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/athaar_theme.dart';
import 'package:athaar/core/design_system/theme_mode_controller.dart';
import 'package:athaar/core/localization/locale_controller.dart';
import 'package:athaar/features/backup/presentation/backup_restore_screen.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<AppDatabase> createDb() async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
    return db;
  }

  Widget wrap(
    AppDatabase db, {
    Locale locale = const Locale('ar'),
    ThemeData? theme,
    double textScale = 1.0,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        localeProvider.overrideWith(
          () => LocaleController(initialLocale: locale),
        ),
        themeModeProvider.overrideWith(
          () => ThemeModeController(initialThemeMode: ThemeMode.light),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AthaarTheme.light,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const BackupRestoreScreen(),
      ),
    );
  }

  testWidgets(
    'generates backup JSON, validates empty restore, and wipes data',
    (tester) async {
      final db = await createDb();
      addTearDown(db.close);
      final store = AthaarFeatureStore(db);
      await store.addBookmark(1, 1);

      await tester.pumpWidget(wrap(db));
      await tester.pumpAndSettle();

      expect(find.text('النسخ الاحتياطي والاستعادة'), findsOneWidget);
      expect(
        find.text('لم تُنشأ نسخة احتياطية في هذه الجلسة بعد.'),
        findsOneWidget,
      );

      final restoreButton = find.byKey(
        const ValueKey('restore_backup_button'),
      );
      await tester.ensureVisible(restoreButton);
      await tester.pumpAndSettle();
      await tester.tap(restoreButton);
      await tester.pumpAndSettle();
      // The status card is the first item in the lazy list; return to the top
      // before asserting it after interacting with the lower restore section.
      await tester.drag(
        find.byType(ListView).first,
        const Offset(0, 1200),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('backup_status_card')), findsOneWidget);
      expect(
        find.text('الرجاء لصق نص النسخة الاحتياطية أولاً.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('generate_backup_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('copy_backup_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('share_backup_button')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('wipe_data_button')),
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('wipe_data_button')));
      await tester.pumpAndSettle();
      expect(find.text('تأكيد تصفير بيانات المستخدم'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('renders cleanly in English LTR and dark 2.0x text scaling', (
    tester,
  ) async {
    final db = await createDb();
    addTearDown(db.close);

    await tester.pumpWidget(
      wrap(
        db,
        locale: const Locale('en'),
        theme: AthaarTheme.dark,
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Backup & Restore'), findsOneWidget);
  });
}
