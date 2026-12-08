import 'dart:async';

import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/firebase/athaar_firebase.dart';
import 'package:athaar/core/notifications/notification_admin_access.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Authenticated admin session state derived from verified server custom claims.
class AdminSessionState {
  const AdminSessionState({
    required this.uid,
    required this.canManage,
    required this.isAdmin,
  });

  final String uid;
  final bool canManage;
  final bool isAdmin;
}

/// Gateway abstraction for notification administration, enabling widget tests
/// without live Firebase services.
abstract interface class AdminNotificationsGateway {
  Future<bool> initializeFirebase();

  Future<AdminSessionState?> currentSession();

  Future<AdminSessionState> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<List<Map<String, dynamic>>> loadCampaigns();

  Future<List<Map<String, dynamic>>> loadRecipients();

  Future<void> createCampaign({
    required String title,
    required String body,
    required Map<String, dynamic> audience,
    required String status,
    required String createdBy,
    DateTime? scheduledFor,
  });

  Future<void> updateDraftCampaign({
    required String id,
    required String title,
    required String body,
    required Map<String, dynamic> audience,
    required String status,
    DateTime? scheduledFor,
  });

  Future<void> cancelCampaign(String id);
}

class FirebaseAdminNotificationsGateway implements AdminNotificationsGateway {
  const FirebaseAdminNotificationsGateway();

  Future<AdminSessionState> _fetchRoles(User user) async {
    final token = await user.getIdTokenResult(true);
    final claims = token.claims;
    // Individual-device targeting is intentionally disabled. Campaigns only
    // address the shared opt-in FCM topic, without a user/device directory.
    const isAdmin = false;
    return AdminSessionState(
      uid: user.uid,
      canManage: canManageNotificationUi(claims),
      isAdmin: isAdmin,
    );
  }

  @override
  Future<bool> initializeFirebase() => AthaarFirebase.initialize();

  @override
  Future<AdminSessionState?> currentSession() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return null;
    }
    return _fetchRoles(user);
  }

  @override
  Future<AdminSessionState> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final roles = await _fetchRoles(credential.user!);
      if (!roles.canManage) {
        await FirebaseAuth.instance.signOut();
        throw StateError('هذا الحساب لا يملك صلاحية إدارة الإشعارات.');
      }
      return roles;
    } on FirebaseAuthException catch (error) {
      throw StateError(_authError(error.code));
    }
  }

  String _authError(String code) => switch (code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'بيانات الدخول غير صحيحة.',
    'too-many-requests' => 'محاولات كثيرة. حاول لاحقاً.',
    'network-request-failed' => 'تحقق من اتصال الإنترنت.',
    _ => 'تعذر تسجيل الدخول ($code).',
  };

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<List<Map<String, dynamic>>> loadCampaigns() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('notificationCampaigns')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snapshot.docs
        .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> loadRecipients() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('notificationRecipients')
        .orderBy('label')
        .limit(500)
        .get();
    return snapshot.docs
        .map((doc) => <String, dynamic>{'uid': doc.id, ...doc.data()})
        .toList();
  }

  @override
  Future<void> createCampaign({
    required String title,
    required String body,
    required Map<String, dynamic> audience,
    required String status,
    required String createdBy,
    DateTime? scheduledFor,
  }) async {
    await FirebaseFirestore.instance.collection('notificationCampaigns').add({
      'title': title,
      'body': body,
      'audience': audience,
      'status': status,
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
      'acceptedByFcm': 0,
      'failedAtFcm': 0,
      'targetCount': 0,
      'resultNote': 'قبول FCM لا يثبت وصول الإشعار إلى الجهاز أو قراءته.',
      if (scheduledFor != null)
        'scheduledFor': Timestamp.fromDate(scheduledFor.toUtc()),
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
    await FirebaseFirestore.instance
        .collection('notificationCampaigns')
        .doc(id)
        .update({
          'title': title,
          'body': body,
          'audience': audience,
          'status': status,
          'scheduledFor': scheduledFor != null
              ? Timestamp.fromDate(scheduledFor.toUtc())
              : null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  @override
  Future<void> cancelCampaign(String id) async {
    await FirebaseFirestore.instance
        .collection('notificationCampaigns')
        .doc(id)
        .update({
          'status': 'cancelled',
          'cancelledAt': FieldValue.serverTimestamp(),
        });
  }
}

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({
    super.key,
    this.gateway = const FirebaseAdminNotificationsGateway(),
    this.supportedOverride,
    this.clock,
  });

  final AdminNotificationsGateway gateway;
  final bool? supportedOverride;
  final DateTime Function()? clock;

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _title = TextEditingController();
  final _body = TextEditingController();

  String? _targetUid;
  String? _editingDraftId;
  List<Map<String, dynamic>> _recipients = [];
  List<Map<String, dynamic>> _campaigns = [];

  String _audience = 'all_opted_in';
  String _statusFilter = 'all';
  bool _scheduleEnabled = false;
  DateTime? _scheduledFor;
  bool _showPreview = false;

  bool _checking = true;
  bool _authorized = false;
  bool _isAdmin = false;
  bool _busy = false;
  bool _supported = true;
  bool _configurationMissing = false;
  String? _error;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    unawaited(_checkSession());
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _checkSession() async {
    final supported =
        widget.supportedOverride ??
        (kIsWeb ||
            [
              TargetPlatform.android,
              TargetPlatform.iOS,
            ].contains(defaultTargetPlatform));
    if (!supported) {
      if (mounted) {
        setState(() {
          _supported = false;
          _checking = false;
        });
      }
      return;
    }

    try {
      final firebaseReady = await widget.gateway.initializeFirebase();
      if (!firebaseReady) {
        if (mounted) {
          setState(() {
            _configurationMissing = true;
            _checking = false;
          });
        }
        return;
      }
      final session = await widget.gateway.currentSession();
      final canManage = session?.canManage ?? false;
      final isAdmin = session?.isAdmin ?? false;
      if (!mounted) {
        return;
      }

      setState(() {
        _authorized = canManage;
        _isAdmin = isAdmin;
        if (!_isAdmin && _audience == 'user') {
          _audience = 'all_opted_in';
        }
        _checking = false;
      });
      if (canManage) {
        await _loadCampaigns();
        if (isAdmin) {
          await _loadRecipients();
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _authorized = false;
          _checking = false;
        });
      }
    }
  }

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final roles = await widget.gateway.signIn(
        email: _email.text.trim(),
        password: _password.text,
      );
      if (!roles.canManage) {
        await widget.gateway.signOut();
        throw StateError('هذا الحساب لا يملك صلاحية إدارة الإشعارات.');
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _authorized = true;
        _isAdmin = roles.isAdmin;
        if (!_isAdmin && _audience == 'user') {
          _audience = 'all_opted_in';
        }
      });
      await _loadCampaigns();
      if (roles.isAdmin) {
        await _loadRecipients();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Bad state: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _loadCampaigns() async {
    try {
      final rows = await widget.gateway.loadCampaigns();
      if (mounted) {
        setState(() => _campaigns = rows);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'تعذر تحميل سجل الإشعارات: $error');
      }
    }
  }

  Future<void> _loadRecipients() async {
    try {
      final rows = await widget.gateway.loadRecipients();
      if (!mounted) {
        return;
      }
      setState(() => _recipients = rows);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'تعذر تحميل قائمة المستخدمين: $error');
      }
    }
  }

  Future<void> _pickScheduleDateTime() async {
    final now = _now;
    final initial = _scheduledFor != null && _scheduledFor!.isAfter(now)
        ? _scheduledFor!
        : now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      _scheduledFor = combined;
      _error = null;
    });
  }

  String? _validateForm({required bool asDraft}) {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      return 'أدخل عنوان الإشعار ونصه.';
    }
    if (_audience == 'user' && (_targetUid == null || _targetUid!.isEmpty)) {
      return 'اختر المستخدم المستهدف.';
    }
    if (_scheduleEnabled) {
      if (_scheduledFor == null) {
        return 'اختر تاريخ ووقت الجدولة.';
      }
      if (!asDraft && !_scheduledFor!.isAfter(_now)) {
        return 'وقت الجدولة يجب أن يكون في المستقبل.';
      }
    }
    return null;
  }

  Future<void> _submit({required bool asDraft}) async {
    final validationError = _validateForm(asDraft: asDraft);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await widget.gateway.currentSession();
      if (session == null || !session.canManage) {
        throw StateError('انتهت صلاحية إدارة الإشعارات لهذا الحساب.');
      }
      if (_audience == 'user' && !session.isAdmin) {
        throw StateError('استهداف مستخدم محدد متاح للمشرف العام فقط.');
      }
      final audience = _audience == 'user'
          ? <String, dynamic>{'type': 'user', 'uid': _targetUid!}
          : <String, dynamic>{'type': 'all_opted_in'};

      final targetStatus = asDraft
          ? 'draft'
          : (_scheduleEnabled ? 'scheduled' : 'queued');
      final scheduledDate = _scheduleEnabled ? _scheduledFor : null;

      if (_editingDraftId != null) {
        await widget.gateway.updateDraftCampaign(
          id: _editingDraftId!,
          title: _title.text.trim(),
          body: _body.text.trim(),
          audience: audience,
          status: targetStatus,
          scheduledFor: scheduledDate,
        );
      } else {
        await widget.gateway.createCampaign(
          title: _title.text.trim(),
          body: _body.text.trim(),
          audience: audience,
          status: targetStatus,
          createdBy: session.uid,
          scheduledFor: scheduledDate,
        );
      }

      _resetComposer();
      if (mounted) {
        final msg = switch (targetStatus) {
          'draft' => 'تم حفظ الإشعار كمسودة.',
          'scheduled' => 'تمت جدولة الإشعار بنجاح.',
          _ => 'تم نشر الإشعار وإضافته إلى قائمة الإرسال.',
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
        await _loadCampaigns();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Bad state: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _resetComposer() {
    _title.clear();
    _body.clear();
    _targetUid = null;
    _editingDraftId = null;
    _scheduleEnabled = false;
    _scheduledFor = null;
    _showPreview = false;
  }

  void _loadDraftIntoEditor(Map<String, dynamic> campaign) {
    final audience = campaign['audience'];
    final audienceMap = audience is Map
        ? Map<String, dynamic>.from(audience)
        : <String, dynamic>{};
    final scheduledAt = _parseDateTime(campaign['scheduledFor']);
    setState(() {
      _editingDraftId = campaign['id']?.toString();
      _title.text = campaign['title']?.toString() ?? '';
      _body.text = campaign['body']?.toString() ?? '';
      if (audienceMap['type'] == 'user' && _isAdmin) {
        _audience = 'user';
        _targetUid = audienceMap['uid']?.toString();
      } else {
        _audience = 'all_opted_in';
        _targetUid = null;
      }
      _scheduleEnabled = scheduledAt != null;
      _scheduledFor = scheduledAt;
      _showPreview = true;
      _error = null;
    });
  }

  Future<void> _publishDraft(Map<String, dynamic> campaign) async {
    final id = campaign['id']?.toString();
    if (id == null || campaign['status'] != 'draft') return;
    final title = campaign['title']?.toString().trim() ?? '';
    final body = campaign['body']?.toString().trim() ?? '';
    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = 'المسودة ناقصة العنوان أو النص.');
      return;
    }
    final scheduledAt = _parseDateTime(campaign['scheduledFor']);
    if (scheduledAt != null && !scheduledAt.isAfter(_now)) {
      setState(
        () => _error =
            'وقت جدولة المسودة قد مضى؛ حرّر المسودة وحدد موعداً مستقبلياً.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await widget.gateway.currentSession();
      if (session == null || !session.canManage) {
        throw StateError('انتهت صلاحية إدارة الإشعارات لهذا الحساب.');
      }
      final rawAudience = campaign['audience'];
      final audience = rawAudience is Map
          ? Map<String, dynamic>.from(rawAudience)
          : <String, dynamic>{'type': 'all_opted_in'};
      if (audience['type'] == 'user' && !session.isAdmin) {
        throw StateError('استهداف مستخدم محدد متاح للمشرف العام فقط.');
      }
      final nextStatus = scheduledAt != null ? 'scheduled' : 'queued';
      await widget.gateway.updateDraftCampaign(
        id: id,
        title: title,
        body: body,
        audience: audience,
        status: nextStatus,
        scheduledFor: scheduledAt,
      );
      await _loadCampaigns();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextStatus == 'scheduled'
                  ? 'تمت جدولة المسودة للإرسال.'
                  : 'تم نشر المسودة وإضافتها لقائمة الإرسال.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Bad state: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _cancelCampaign(Map<String, dynamic> campaign) async {
    final id = campaign['id']?.toString();
    final status = campaign['status']?.toString();
    if (id == null || (status != 'queued' && status != 'scheduled')) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الحملة؟'),
        content: const Text('لن تُرسل هذه الحملة إذا بقيت قبل بدء الإرسال.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إلغاء الحملة'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      final session = await widget.gateway.currentSession();
      if (session == null || !session.canManage) {
        throw StateError('انتهت صلاحية إدارة الإشعارات لهذا الحساب.');
      }
      await widget.gateway.cancelCampaign(id);
      await _loadCampaigns();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إلغاء الحملة قبل بدء إرسالها.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'تعذر إلغاء الحملة: $error');
      }
    }
  }

  DateTime? _parseDateTime(Object? raw) {
    if (raw is Timestamp) return raw.toDate().toLocal();
    if (raw is DateTime) return raw.toLocal();
    if (raw is String) return DateTime.tryParse(raw)?.toLocal();
    return null;
  }

  String _formatDateTime(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d $hh:$mm';
  }

  String _status(String? value) => switch (value) {
    'draft' => 'مسودة',
    'scheduled' => 'مجدول',
    'queued' => 'قيد الانتظار',
    'sending' => 'جارٍ الإرسال',
    'delivery_unknown' => 'نتيجة الإرسال غير مؤكدة',
    'completed' => 'اكتمل قبول الإرسال',
    'completed_with_errors' => 'اكتمل مع أخطاء',
    'failed' => 'فشل',
    'cancelled' => 'أُلغيت',
    _ => value ?? 'غير معروف',
  };

  Color _statusColor(String? value, {required bool dark}) => switch (value) {
    'completed' => dark ? AthaarColors.darkSuccess : AthaarColors.success,
    'completed_with_errors' || 'delivery_unknown' =>
      dark ? AthaarColors.darkWarning : AthaarColors.warning,
    'failed' => dark ? const Color(0xFFFF8A80) : AthaarColors.error,
    'scheduled' ||
    'queued' ||
    'sending' => Theme.of(context).colorScheme.primary,
    _ => Theme.of(context).colorScheme.onSurfaceVariant,
  };

  String _audienceSummary() {
    if (_audience == 'user' && _targetUid != null) {
      final match = _recipients.where((r) => r['uid'] == _targetUid);
      if (match.isNotEmpty) {
        return 'مستخدم محدد: ${match.first['label'] ?? _targetUid}';
      }
      return 'مستخدم محدد: $_targetUid';
    }
    return 'كل الأجهزة التي وافقت على الاستقبال';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: const AthaarBackButton(),
      title: const Text('إدارة إشعارات أثَر'),
      actions: [
        if (_authorized)
          IconButton(
            key: const ValueKey('admin_logout_button'),
            tooltip: 'تسجيل الخروج',
            onPressed: () async {
              await widget.gateway.signOut();
              if (mounted) {
                setState(() {
                  _authorized = false;
                  _isAdmin = false;
                  _campaigns = [];
                  _recipients = [];
                  _resetComposer();
                });
              }
            },
            icon: const Icon(Icons.logout_rounded),
          ),
      ],
    ),
    body: AthaarPageBody(
      maxWidth: 760,
      child: _checking
          ? const AthaarLoadingState(label: 'جارٍ التحقق من صلاحية الإدارة...')
          : !_supported
          ? const AthaarEmptyState(
              title: 'المنصة غير مدعومة',
              message: 'لوحة إدارة الإشعارات متاحة على الويب وAndroid وiOS.',
              icon: Icons.devices_other_outlined,
            )
          : _configurationMissing
          ? _configurationView()
          : !_authorized
          ? _loginView()
          : _adminView(),
    ),
  );

  Widget _configurationView() => ListView(
    padding: const EdgeInsets.all(24),
    children: const [
      Icon(Icons.cloud_off_outlined, size: 52),
      SizedBox(height: 16),
      Text(
        'إعداد Firebase غير مكتمل',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      SizedBox(height: 12),
      Text(
        'أضف إعدادات مشروع Firebase إلى متغيرات البناء '
        'FIREBASE_API_KEY وFIREBASE_APP_ID و'
        'FIREBASE_MESSAGING_SENDER_ID وFIREBASE_PROJECT_ID '
        'وFIREBASE_AUTH_DOMAIN، ثم أعد البناء.',
        textAlign: TextAlign.center,
      ),
    ],
  );

  Widget _loginView() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const ExcludeSemantics(
        child: Icon(Icons.admin_panel_settings_outlined, size: 54),
      ),
      const SizedBox(height: 12),
      const Text(
        'دخول فريق الإدارة',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      const Text(
        'هذه الواجهة مخصصة للحسابات التي مُنحت صلاحية إدارية من الخادم، ولا يُسمح للمستخدم العادي بإرسال إشعارات إدارية.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      TextField(
        key: const ValueKey('admin_email_field'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(
          labelText: 'البريد الإلكتروني',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('admin_password_field'),
        controller: _password,
        obscureText: true,
        decoration: const InputDecoration(
          labelText: 'كلمة المرور',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey('admin_login_button'),
        onPressed: _busy ? null : _login,
        child: Text(_busy ? 'جارٍ التحقق...' : 'دخول'),
      ),
      if (_error != null) _errorText(),
    ],
  );

  Widget _adminView() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final filteredCampaigns = _campaigns.where((item) {
      final st = item['status']?.toString();
      return switch (_statusFilter) {
        'draft' => st == 'draft',
        'scheduled' => st == 'scheduled',
        'queued' => st == 'queued' || st == 'sending',
        'done' =>
          st == 'completed' ||
              st == 'completed_with_errors' ||
              st == 'delivery_unknown' ||
              st == 'failed' ||
              st == 'cancelled',
        _ => true,
      };
    }).toList();

    return ListView(
      key: const ValueKey('admin_notifications_list'),
      padding: const EdgeInsets.all(16),
      children: [
        AthaarSectionCard(
          title: _editingDraftId == null ? 'إعداد إشعار جديد' : 'تعديل المسودة',
          icon: Icons.edit_notifications_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('admin_title_field'),
                controller: _title,
                maxLength: 80,
                onChanged: (_) {
                  if (_showPreview) setState(() {});
                },
                decoration: const InputDecoration(
                  labelText: 'عنوان الإشعار',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('admin_body_field'),
                controller: _body,
                maxLength: 500,
                maxLines: 4,
                onChanged: (_) {
                  if (_showPreview) setState(() {});
                },
                decoration: const InputDecoration(
                  labelText: 'نص الإشعار',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: const ValueKey('admin_audience_dropdown'),
                initialValue: _audience,
                decoration: const InputDecoration(
                  labelText: 'الجمهور',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'all_opted_in',
                    child: Text('كل الأجهزة التي وافقت على الاستقبال'),
                  ),
                  if (_isAdmin)
                    const DropdownMenuItem(
                      value: 'user',
                      child: Text('مستخدم محدد'),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) =>
                          setState(() => _audience = value ?? 'all_opted_in'),
              ),
              if (_audience == 'user') ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const ValueKey('admin_recipient_dropdown'),
                  initialValue: _targetUid,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'اختر المستخدم',
                    border: OutlineInputBorder(),
                  ),
                  items: _recipients.map((recipient) {
                    final uid = recipient['uid'] as String;
                    return DropdownMenuItem(
                      value: uid,
                      child: Text(
                        recipient['label']?.toString() ?? uid,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _targetUid = value),
                ),
                if (_recipients.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'لا توجد حسابات لديها أجهزة وافقت على استقبال الإشعارات بعد.',
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                key: const ValueKey('admin_schedule_switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('جدولة الإرسال لموعد لاحق'),
                subtitle: Text(
                  _scheduleEnabled && _scheduledFor != null
                      ? 'الموعد المختار: ${_formatDateTime(_scheduledFor!)}'
                      : 'عند الإيقاف يُنشر الإشعار للإرسال في أقرب دورة.',
                ),
                value: _scheduleEnabled,
                onChanged: _busy
                    ? null
                    : (val) => setState(() {
                        _scheduleEnabled = val;
                        if (val && _scheduledFor == null) {
                          _scheduledFor = _now.add(const Duration(hours: 1));
                        }
                      }),
              ),
              if (_scheduleEnabled) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const ValueKey('admin_pick_schedule_button'),
                    onPressed: _busy ? null : _pickScheduleDateTime,
                    icon: const Icon(Icons.event_available_outlined),
                    label: Text(
                      _scheduledFor == null
                          ? 'تحديد التاريخ والوقت'
                          : 'تغيير الموعد (${_formatDateTime(_scheduledFor!)})',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('admin_preview_toggle_button'),
                    onPressed: _busy
                        ? null
                        : () => setState(() => _showPreview = !_showPreview),
                    icon: Icon(
                      _showPreview
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    label: Text(
                      _showPreview ? 'إخفاء المعاينة' : 'معاينة الإشعار',
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('save_draft_button'),
                    onPressed: _busy ? null : () => _submit(asDraft: true),
                    icon: const Icon(Icons.save_as_outlined),
                    label: Text(
                      _editingDraftId == null ? 'حفظ كمسودة' : 'تحديث المسودة',
                    ),
                  ),
                  if (_editingDraftId != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _resetComposer()),
                      child: const Text('إلغاء التعديل'),
                    ),
                  FilledButton.icon(
                    key: const ValueKey('publish_campaign_button'),
                    onPressed: _busy ? null : () => _submit(asDraft: false),
                    icon: Icon(
                      _scheduleEnabled
                          ? Icons.schedule_send_outlined
                          : Icons.send_rounded,
                    ),
                    label: Text(
                      _busy
                          ? 'جارٍ المعالجة...'
                          : _scheduleEnabled
                          ? 'جدولة الإشعار'
                          : 'نشر وإرسال الآن',
                    ),
                  ),
                ],
              ),
              if (_showPreview) ...[
                const SizedBox(height: 12),
                _NotificationPreviewCard(
                  title: _title.text.trim().isEmpty
                      ? 'عنوان الإشعار'
                      : _title.text.trim(),
                  body: _body.text.trim().isEmpty
                      ? 'سيظهر نص الإشعار هنا كما سيراه المستلم.'
                      : _body.text.trim(),
                  audienceLabel: _audienceSummary(),
                  deliveryLabel: _scheduleEnabled && _scheduledFor != null
                      ? 'مجدول: ${_formatDateTime(_scheduledFor!)}'
                      : 'نشر فوري في قائمة الإرسال',
                ),
              ],
              const SizedBox(height: 10),
              const Text(
                'حالة «اكتمل قبول الإرسال» تعني قبول خادم FCM للرسائل، ولا تثبت وصولها أو قراءتها على الأجهزة.',
                style: TextStyle(fontSize: 12),
              ),
              if (_error != null) _errorText(),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: Text(
                'سجل الإشعارات وحالة الإرسال',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'تحديث السجل',
              onPressed: _loadCampaigns,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        DropdownButtonFormField<String>(
          initialValue: _statusFilter,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'تصفية حسب حالة الإرسال',
            prefixIcon: Icon(Icons.filter_list_rounded),
            border: OutlineInputBorder(),
          ),
          items:
              const <({String id, String label})>[
                    (id: 'all', label: 'الكل'),
                    (id: 'draft', label: 'مسودة'),
                    (id: 'scheduled', label: 'مجدول'),
                    (id: 'queued', label: 'قيد الانتظار'),
                    (id: 'done', label: 'مكتمل/منتهٍ'),
                  ]
                  .map(
                    (entry) => DropdownMenuItem<String>(
                      value: entry.id,
                      child: Text(entry.label),
                    ),
                  )
                  .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _statusFilter = value);
            }
          },
        ),
        const SizedBox(height: 10),
        if (filteredCampaigns.isEmpty)
          const AthaarEmptyState(
            title: 'لا توجد حملات مطابقة',
            message: 'لم تُنشأ حملات إشعار في هذا التصنيف بعد.',
            icon: Icons.notifications_none_rounded,
          ),
        ...filteredCampaigns.map((item) {
          final status = item['status']?.toString();
          final scheduledAt = _parseDateTime(item['scheduledFor']);
          final errorCode = item['errorCode']?.toString();
          final statusColor = _statusColor(status, dark: dark);

          return Card(
            key: ValueKey('campaign_card_${item['id']}'),
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item['title']?.toString() ?? 'إشعار',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Chip(
                        label: Text(
                          _status(status),
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if ((item['body']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item['body'].toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if ((item['resultNote']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item['resultNote'].toString(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: status == 'delivery_unknown'
                            ? statusColor
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    'الأجهزة: ${item['targetCount'] ?? 0} · '
                    'قبلها FCM: ${item['acceptedByFcm'] ?? 0} · '
                    'أخفق: ${item['failedAtFcm'] ?? 0}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (scheduledAt != null)
                    Text(
                      'موعد الجدولة: ${_formatDateTime(scheduledAt)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (errorCode != null && errorCode.isNotEmpty)
                    Text(
                      'رمز الخطأ: $errorCode',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (status == 'draft' ||
                      status == 'queued' ||
                      status == 'scheduled') ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (status == 'draft') ...[
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _loadDraftIntoEditor(item),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('تعديل'),
                          ),
                          FilledButton.icon(
                            onPressed: _busy ? null : () => _publishDraft(item),
                            icon: const Icon(Icons.publish_rounded, size: 18),
                            label: const Text('نشر'),
                          ),
                        ],
                        if (status == 'queued' || status == 'scheduled')
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _cancelCampaign(item),
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('إلغاء الحملة'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _errorText() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: AthaarMessageCard(
      key: const ValueKey('admin_error_card'),
      message: _error!,
      isError: true,
    ),
  );
}

class _NotificationPreviewCard extends StatelessWidget {
  const _NotificationPreviewCard({
    required this.title,
    required this.body,
    required this.audienceLabel,
    required this.deliveryLabel,
  });

  final String title;
  final String body;
  final String audienceLabel;
  final String deliveryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      key: const ValueKey('admin_notification_preview_card'),
      color: colors.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.notifications_active,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'معاينة الإشعار · أثَر',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(body, style: theme.textTheme.bodyMedium),
            const Divider(height: 16),
            Text(
              'الجمهور: $audienceLabel · $deliveryLabel',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
