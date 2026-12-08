import 'package:athaar/core/design_system/athaar_theme.dart';
import 'package:athaar/features/notifications/presentation/admin_notifications_screen.dart';
import 'package:athaar/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAdminGateway implements AdminNotificationsGateway {
  bool firebaseInitialized = true;
  AdminSessionState? session;
  bool allowSignInAsAdmin = true;
  bool allowSignInAsManager = false;
  int signOutCalls = 0;

  final List<Map<String, dynamic>> campaigns = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> recipients = <Map<String, dynamic>>[
    {'uid': 'user-1', 'label': 'Ahmed (user-1)'},
  ];
  int _nextId = 1;

  @override
  Future<bool> initializeFirebase() async => firebaseInitialized;

  @override
  Future<AdminSessionState?> currentSession() async => session;

  @override
  Future<AdminSessionState> signIn({
    required String email,
    required String password,
  }) async {
    if (!allowSignInAsAdmin && !allowSignInAsManager) {
      await signOut();
      throw StateError('هذا الحساب لا يملك صلاحية إدارة الإشعارات.');
    }
    session = AdminSessionState(
      uid: 'admin-uid-1',
      canManage: true,
      isAdmin: allowSignInAsAdmin,
    );
    return session!;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    session = null;
  }

  @override
  Future<List<Map<String, dynamic>>> loadCampaigns() async =>
      List<Map<String, dynamic>>.from(campaigns);

  @override
  Future<List<Map<String, dynamic>>> loadRecipients() async =>
      List<Map<String, dynamic>>.from(recipients);

  @override
  Future<void> createCampaign({
    required String title,
    required String body,
    required Map<String, dynamic> audience,
    required String status,
    required String createdBy,
    DateTime? scheduledFor,
  }) async {
    campaigns.insert(0, <String, dynamic>{
      'id': 'camp-${_nextId++}',
      'title': title,
      'body': body,
      'audience': audience,
      'status': status,
      'createdBy': createdBy,
      'targetCount': 0,
      'acceptedByFcm': 0,
      'failedAtFcm': 0,
      'scheduledFor': ?scheduledFor,
    });
  }

  @override
  Future<void> updateDraftCampaign({
    required String id,
    required String title,
    required String body,
    required Map<String, dynamic> audience,
    required String status,
    DateTime? scheduledFor,
  }) async {
    final idx = campaigns.indexWhere((c) => c['id'] == id);
    if (idx == -1) return;
    campaigns[idx] = <String, dynamic>{
      ...campaigns[idx],
      'title': title,
      'body': body,
      'audience': audience,
      'status': status,
      'scheduledFor': scheduledFor,
    };
  }

  @override
  Future<void> cancelCampaign(String id) async {
    final idx = campaigns.indexWhere((c) => c['id'] == id);
    if (idx == -1) return;
    campaigns[idx] = <String, dynamic>{
      ...campaigns[idx],
      'status': 'cancelled',
    };
  }
}

void main() {
  Widget wrap(_FakeAdminGateway gateway, {DateTime Function()? clock}) {
    return MaterialApp(
      theme: AthaarTheme.light,
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: AdminNotificationsScreen(
        gateway: gateway,
        supportedOverride: true,
        clock: clock,
      ),
    );
  }

  testWidgets('blocks regular non-admin accounts and keeps composer hidden', (
    tester,
  ) async {
    final gateway = _FakeAdminGateway()
      ..allowSignInAsAdmin = false
      ..allowSignInAsManager = false;

    await tester.pumpWidget(wrap(gateway));
    await tester.pumpAndSettle();

    expect(find.text('دخول فريق الإدارة'), findsOneWidget);
    expect(find.byKey(const ValueKey('publish_campaign_button')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('admin_email_field')),
      'regular@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const ValueKey('admin_login_button')));
    await tester.pumpAndSettle();

    expect(gateway.signOutCalls, greaterThanOrEqualTo(1));
    expect(find.byKey(const ValueKey('admin_error_card')), findsOneWidget);
    expect(
      find.text('هذا الحساب لا يملك صلاحية إدارة الإشعارات.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('publish_campaign_button')), findsNothing);
  });

  testWidgets(
    'restricts single-user targeting to admin role (notification_manager sees all_opted_in only)',
    (tester) async {
      final gateway = _FakeAdminGateway()
        ..session = const AdminSessionState(
          uid: 'manager-1',
          canManage: true,
          isAdmin: false,
        );

      await tester.pumpWidget(wrap(gateway));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('admin_audience_dropdown')));
      await tester.pumpAndSettle();

      expect(find.text('كل الأجهزة التي وافقت على الاستقبال'), findsWidgets);
      expect(find.text('مستخدم محدد'), findsNothing);
    },
  );

  testWidgets(
    'supports live preview, draft edit/publish, scheduling, status filter, error codes, and cancellation',
    (tester) async {
      var now = DateTime(2026, 12, 2, 12, 0);
      final gateway = _FakeAdminGateway()
        ..session = const AdminSessionState(
          uid: 'admin-1',
          canManage: true,
          isAdmin: false,
        )
        ..campaigns.addAll([
          {
            'id': 'camp-existing-completed',
            'title': 'إشعار مكتمل',
            'body': 'وصلت الحملة',
            'status': 'completed',
            'targetCount': 12,
            'acceptedByFcm': 11,
            'failedAtFcm': 1,
          },
          {
            'id': 'camp-existing-failed',
            'title': 'حملة فاشلة',
            'body': 'تجاوز الحد',
            'status': 'failed',
            'targetCount': 5,
            'acceptedByFcm': 0,
            'failedAtFcm': 5,
            'errorCode': 'ADMIN_DAILY_LIMIT_EXCEEDED',
          },
          {
            'id': 'camp-past-draft',
            'title': 'مسودة قديمة',
            'body': 'بموعد قديم',
            'status': 'draft',
            'audience': {'type': 'all_opted_in'},
            'scheduledFor': DateTime(2026, 12, 2, 11, 0),
          },
        ]);

      await tester.pumpWidget(wrap(gateway, clock: () => now));
      await tester.pumpAndSettle();

      final listScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;

      // Verify delivery breakdown & errorCode rendering after scrolling to cards.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('campaign_card_camp-existing-completed')),
        200,
        scrollable: listScrollable,
      );
      expect(find.textContaining('قبلها FCM: 11'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('campaign_card_camp-existing-failed')),
        200,
        scrollable: listScrollable,
      );
      expect(find.textContaining('ADMIN_DAILY_LIMIT_EXCEEDED'), findsOneWidget);

      // Verify the compact status dropdown hides non-matching campaigns.
      final statusFilter = find.widgetWithText(
        DropdownButtonFormField<String>,
        'تصفية حسب حالة الإرسال',
      );
      await tester.scrollUntilVisible(
        statusFilter,
        -200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(statusFilter);
      await tester.tap(statusFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('مسودة').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('campaign_card_camp-existing-completed')),
        findsNothing,
      );
      final pastDraftCard = find.byKey(
        const ValueKey('campaign_card_camp-past-draft'),
      );
      final publishPastButton = find.descendant(
        of: pastDraftCard,
        matching: find.widgetWithText(FilledButton, 'نشر'),
      );
      await tester.scrollUntilVisible(
        publishPastButton,
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(publishPastButton);
      expect(pastDraftCard, findsOneWidget);

      // Attempting to publish a draft whose scheduled time is in the past fails.
      await tester.tap(publishPastButton);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_error_card')),
        -250,
        scrollable: listScrollable,
      );
      expect(find.byKey(const ValueKey('admin_error_card')), findsOneWidget);
      expect(
        gateway.campaigns.firstWhere(
          (c) => c['id'] == 'camp-past-draft',
        )['status'],
        'draft',
      );

      await tester.scrollUntilVisible(
        statusFilter,
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(statusFilter);
      await tester.tap(statusFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('الكل').last);
      await tester.pumpAndSettle();

      // Scroll back to composer, enter title & body, and toggle preview.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_title_field')),
        -250,
        scrollable: listScrollable,
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin_title_field')),
        'تذكير صيام الإثنين',
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin_body_field')),
        'تقبل الله طاعتكم',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_preview_toggle_button')),
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('admin_preview_toggle_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('admin_preview_toggle_button')),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_notification_preview_card')),
        200,
        scrollable: listScrollable,
      );
      expect(
        find.byKey(const ValueKey('admin_notification_preview_card')),
        findsOneWidget,
      );
      expect(find.text('معاينة الإشعار · أثَر'), findsOneWidget);
      expect(find.text('تذكير صيام الإثنين'), findsWidgets);

      // Save as draft first, then edit and publish.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('save_draft_button')),
        -150,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('save_draft_button')),
      );
      await tester.tap(find.byKey(const ValueKey('save_draft_button')));
      await tester.pumpAndSettle();
      expect(gateway.campaigns.first['status'], 'draft');

      final newDraftCard = find.byKey(
        ValueKey('campaign_card_${gateway.campaigns.first['id']}'),
      );
      final editNewDraftButton = find.descendant(
        of: newDraftCard,
        matching: find.widgetWithText(OutlinedButton, 'تعديل'),
      );
      await tester.scrollUntilVisible(
        editNewDraftButton,
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(editNewDraftButton);
      await tester.tap(editNewDraftButton);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_title_field')),
        -250,
        scrollable: listScrollable,
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin_title_field')),
        'تذكير صيام الإثنين المحدّث',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('publish_campaign_button')),
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('publish_campaign_button')),
      );
      await tester.tap(find.byKey(const ValueKey('publish_campaign_button')));
      await tester.pumpAndSettle();
      expect(gateway.campaigns.first['status'], 'queued');
      expect(gateway.campaigns.first['title'], 'تذكير صيام الإثنين المحدّث');

      // Schedule a new campaign (defaults to +1h in the future).
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_title_field')),
        -250,
        scrollable: listScrollable,
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin_title_field')),
        'حملة مجدولة',
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin_body_field')),
        'نص مجدول للمستقبل',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin_schedule_switch')),
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('admin_schedule_switch')),
      );
      await tester.tap(find.byKey(const ValueKey('admin_schedule_switch')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('publish_campaign_button')),
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('publish_campaign_button')),
      );
      await tester.tap(find.byKey(const ValueKey('publish_campaign_button')));
      await tester.pumpAndSettle();

      expect(gateway.campaigns.first['status'], 'scheduled');
      expect(gateway.campaigns.first['scheduledFor'], isA<DateTime>());

      // Cancel the scheduled campaign via confirmation dialog.
      final scheduledCard = find.byKey(
        ValueKey('campaign_card_${gateway.campaigns.first['id']}'),
      );
      final cancelScheduledButton = find.descendant(
        of: scheduledCard,
        matching: find.widgetWithText(OutlinedButton, 'إلغاء الحملة'),
      );
      await tester.scrollUntilVisible(
        cancelScheduledButton,
        200,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(cancelScheduledButton);
      await tester.tap(cancelScheduledButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'إلغاء الحملة'));
      await tester.pumpAndSettle();
      expect(gateway.campaigns.first['status'], 'cancelled');
    },
  );
  testWidgets(
    'shows uncertain FCM outcomes in completed filter with manual review note',
    (tester) async {
      final gateway = _FakeAdminGateway()
        ..session = const AdminSessionState(
          uid: 'manager-1',
          canManage: true,
          isAdmin: false,
        )
        ..campaigns.add({
          'id': 'camp-uncertain',
          'title': 'إعلان تجريبي',
          'body': 'نص الإعلان',
          'status': 'delivery_unknown',
          'targetCount': 0,
          'acceptedByFcm': 0,
          'failedAtFcm': 0,
          'errorCode': 'FCM_TIMEOUT',
          'resultNote':
              'تعذر تأكيد نتيجة الإرسال. يلزم تحقق إداري قبل إعادة الإرسال.',
        });

      await tester.pumpWidget(wrap(gateway));
      await tester.pumpAndSettle();

      final campaignCard = find.byKey(
        const ValueKey('campaign_card_camp-uncertain'),
      );
      final adminScrollable = find
          .descendant(
            of: find.byKey(const ValueKey('admin_notifications_list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        campaignCard,
        240,
        scrollable: adminScrollable,
      );
      await tester.ensureVisible(campaignCard);
      await tester.pumpAndSettle();

      expect(find.text('نتيجة الإرسال غير مؤكدة'), findsOneWidget);
      expect(
        find.textContaining('يلزم تحقق إداري قبل إعادة الإرسال'),
        findsOneWidget,
      );

      final completedFilter = find.widgetWithText(
        DropdownButtonFormField<String>,
        'تصفية حسب حالة الإرسال',
      );
      await tester.ensureVisible(completedFilter);
      await tester.tap(completedFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('مكتمل/منتهٍ').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(campaignCard);
      await tester.pumpAndSettle();
      expect(campaignCard, findsOneWidget);
    },
  );
}
