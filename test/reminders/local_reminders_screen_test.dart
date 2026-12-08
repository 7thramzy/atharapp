import 'package:athaar/core/database/app_database.dart';
import 'package:athaar/core/database/database_providers.dart';
import 'package:athaar/core/design_system/athaar_theme.dart';
import 'package:athaar/features/reminders/data/local_reminders_repository.dart';
import 'package:athaar/features/reminders/presentation/local_reminders_screen.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _WidgetFakeScheduler implements ReminderScheduler {
  bool permissionGranted = false;
  bool grantOnRequest = true;
  int requestCalls = 0;
  final List<int> scheduledIds = <int>[];
  final List<int> cancelledIds = <int>[];

  @override
  bool get isSchedulingSupported => true;

  @override
  bool get supportsBootReschedule => true;

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    permissionGranted = grantOnRequest;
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
    scheduledIds.add(id);
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
  }
}

void main() {
  late AppDatabase database;
  late _WidgetFakeScheduler scheduler;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.initializeDefaults();
    scheduler = _WidgetFakeScheduler();
  });

  tearDown(() async {
    await database.close();
  });

  Widget buildTestApp({
    Locale locale = const Locale('ar'),
    ThemeData? theme,
    double textScale = 1.0,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        reminderSchedulerProvider.overrideWithValue(scheduler),
      ],
      child: MaterialApp(
        locale: locale,
        theme: theme ?? AthaarTheme.light,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const LocalRemindersScreen(),
      ),
    );
  }

  testWidgets('renders Arabic RTL reminders and permission controls', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(locale: const Locale('ar')));
    await tester.pumpAndSettle();

    expect(find.text('التذكيرات المحلية'), findsOneWidget);
    expect(find.text('غير ممنوح'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('request_permission_button')),
      findsOneWidget,
    );
    expect(find.text('أذكار الصباح'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('أذكار المساء'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أذكار المساء'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ورد القرآن اليومي'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ورد القرآن اليومي'), findsOneWidget);
  });

  testWidgets('renders English LTR reminders and permission controls', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(locale: const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Local Reminders'), findsOneWidget);
    expect(find.text('Not granted'), findsOneWidget);
    expect(find.text('Request permission'), findsOneWidget);
    expect(find.text('Morning Adhkar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Evening Adhkar'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Evening Adhkar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Daily Quran Wird'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Daily Quran Wird'), findsOneWidget);
  });

  testWidgets('requests permission and allows toggling reminder cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(locale: const Locale('ar')));
    await tester.pumpAndSettle();

    // Toggling while denied shows feedback without crashing or scheduling.
    await tester.tap(
      find.byKey(const ValueKey('reminder_switch_morning_adhkar')),
    );
    await tester.pumpAndSettle();
    expect(scheduler.scheduledIds, isEmpty);
    expect(
      find.byKey(const ValueKey('reminders_feedback_card')),
      findsOneWidget,
    );

    // Request permission and verify granted status updates.
    await tester.tap(find.byKey(const ValueKey('request_permission_button')));
    await tester.pumpAndSettle();
    expect(scheduler.requestCalls, 1);
    expect(find.text('مسموح'), findsOneWidget);

    // Toggling now schedules the reminder.
    await tester.tap(
      find.byKey(const ValueKey('reminder_switch_morning_adhkar')),
    );
    await tester.pumpAndSettle();
    expect(scheduler.scheduledIds, [4201]);

    // Unselecting Friday schedules the remaining 6 weekday slots.
    scheduler.scheduledIds.clear();
    final fridayChip = find.byKey(
      const ValueKey('reminder_day_morning_adhkar_${DateTime.friday}'),
    );
    await tester.ensureVisible(fridayChip);
    await tester.pumpAndSettle();
    await tester.tap(fridayChip);
    await tester.pumpAndSettle();
    expect(scheduler.scheduledIds, hasLength(6));
    expect(scheduler.scheduledIds, isNot(contains(42015)));
  });

  testWidgets('creates and deletes a custom local reminder', (tester) async {
    await tester.pumpWidget(buildTestApp(locale: const Locale('ar')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add_custom_reminder_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ورد المراجعة');
    await tester.enterText(find.byType(TextField).at(1), 'حان وقت المراجعة');
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();

    final timePicker = find.byType(TimePickerDialog);
    expect(timePicker, findsOneWidget);
    await tester.tap(
      find.descendant(of: timePicker, matching: find.byType(TextButton)).last,
    );
    await tester.pumpAndSettle();

    final customCard = find.byKey(const ValueKey('reminder_card_custom_4204'));
    await tester.scrollUntilVisible(
      customCard,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(customCard, findsOneWidget);
    expect(find.text('ورد المراجعة'), findsOneWidget);

    await tester.tap(find.byTooltip('حذف'));
    await tester.pumpAndSettle();
    expect(find.text('حذف التذكير المخصص؟'), findsOneWidget);
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();

    expect(customCard, findsNothing);
    expect(find.text('ورد المراجعة'), findsNothing);
  });

  testWidgets(
    'renders in light and dark themes at 2.0x text scale without overflow',
    (tester) async {
      for (final theme in [AthaarTheme.light, AthaarTheme.dark]) {
        await tester.pumpWidget(
          buildTestApp(
            locale: const Locale('ar'),
            theme: theme,
            textScale: 2.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
