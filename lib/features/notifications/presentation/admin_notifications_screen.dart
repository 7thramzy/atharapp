import 'dart:async';

import 'package:athaar/core/design_system/athaar_components.dart';
import 'package:athaar/core/firebase/athaar_firebase.dart';
import 'package:athaar/core/notifications/notification_admin_access.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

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
  List<Map<String, dynamic>> _recipients = [];

  String _audience = 'all_opted_in';
  bool _checking = true;
  bool _authorized = false;
  bool _isAdmin = false;
  bool _busy = false;
  bool _supported = true;
  bool _configurationMissing = false;
  String? _error;
  List<Map<String, dynamic>> _campaigns = [];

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

  Future<({bool canManage, bool isAdmin})> _fetchRoles(User user) async {
    final token = await user.getIdTokenResult(true);
    final claims = token.claims;
    final roles = claims?['roles'];
    final isAdmin = roles is List && roles.contains('admin');
    return (canManage: canManageNotificationUi(claims), isAdmin: isAdmin);
  }

  Future<void> _checkSession() async {
    final supported =
        kIsWeb ||
        [
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform);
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
      final firebaseReady = await AthaarFirebase.initialize();
      if (!firebaseReady) {
        if (mounted) {
          setState(() {
            _configurationMissing = true;
            _checking = false;
          });
        }
        return;
      }
      final user = FirebaseAuth.instance.currentUser;
      final roles = user != null && !user.isAnonymous
          ? await _fetchRoles(user)
          : (canManage: false, isAdmin: false);
      if (!mounted) {
        return;
      }

      setState(() {
        _authorized = roles.canManage;
        _isAdmin = roles.isAdmin;
        if (!_isAdmin && _audience == 'user') {
          _audience = 'all_opted_in';
        }
        _checking = false;
      });
      if (roles.canManage) {
        await _loadCampaigns();
        if (roles.isAdmin) {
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
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final roles = await _fetchRoles(credential.user!);
      if (!roles.canManage) {
        await FirebaseAuth.instance.signOut();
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
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _error = _authError(error.code));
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

  String _authError(String code) => switch (code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'بيانات الدخول غير صحيحة.',
    'too-many-requests' => 'محاولات كثيرة. حاول لاحقاً.',
    'network-request-failed' => 'تحقق من اتصال الإنترنت.',
    _ => 'تعذر تسجيل الدخول ($code).',
  };

  Future<void> _loadCampaigns() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('notificationCampaigns')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();
      final rows = snapshot.docs
          .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
          .toList();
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
      final snapshot = await FirebaseFirestore.instance
          .collection('notificationRecipients')
          .orderBy('label')
          .limit(500)
          .get();
      if (!mounted) {
        return;
      }
      setState(
        () => _recipients = snapshot.docs
            .map((doc) => <String, dynamic>{'uid': doc.id, ...doc.data()})
            .toList(),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'تعذر تحميل قائمة المستخدمين: $error');
      }
    }
  }

  Future<void> _cancelCampaign(Map<String, dynamic> campaign) async {
    final id = campaign['id']?.toString();
    if (id == null || campaign['status'] != 'queued') {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الحملة؟'),
        content: const Text('لن تُرسل هذه الحملة إذا بقيت في قائمة الانتظار.'),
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
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) {
        throw StateError('انتهت جلسة الإدارة. سجّل الدخول مجدداً.');
      }
      final roles = await _fetchRoles(user);
      if (!roles.canManage) {
        throw StateError('انتهت صلاحية إدارة الإشعارات لهذا الحساب.');
      }
      await FirebaseFirestore.instance
          .collection('notificationCampaigns')
          .doc(id)
          .update({
            'status': 'cancelled',
            'cancelledAt': FieldValue.serverTimestamp(),
          });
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

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      setState(() => _error = 'أدخل عنوان الإشعار ونصه.');
      return;
    }
    if (_audience == 'user' && (_targetUid == null || _targetUid!.isEmpty)) {
      setState(() => _error = 'أدخل معرّف المستخدم المستهدف.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) {
        throw StateError('انتهت جلسة الإدارة. سجّل الدخول مجدداً.');
      }
      final roles = await _fetchRoles(user);
      if (!roles.canManage) {
        throw StateError('انتهت صلاحية إدارة الإشعارات لهذا الحساب.');
      }
      if (_audience == 'user' && !roles.isAdmin) {
        throw StateError('استهداف مستخدم محدد متاح للمشرف العام فقط.');
      }
      final audience = _audience == 'user'
          ? {'type': 'user', 'uid': _targetUid!}
          : {'type': 'all_opted_in'};
      await FirebaseFirestore.instance.collection('notificationCampaigns').add({
        'title': _title.text.trim(),
        'body': _body.text.trim(),
        'audience': audience,
        'status': 'queued',
        'createdBy': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
        'acceptedByFcm': 0,
        'failedAtFcm': 0,
        'targetCount': 0,
        'resultNote': 'قبول FCM لا يثبت وصول الإشعار إلى الجهاز أو قراءته.',
      });
      _title.clear();
      _body.clear();
      _targetUid = null;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل الإشعار في قائمة الإرسال.')),
        );
        await _loadCampaigns();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'تعذر إنشاء الإشعار: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  String _status(String? value) => switch (value) {
    'queued' => 'قيد الانتظار',
    'sending' => 'جارٍ الإرسال',
    'completed' => 'اكتمل قبول الإرسال',
    'completed_with_errors' => 'اكتمل مع أخطاء',
    'failed' => 'فشل',
    'cancelled' => 'أُلغيت',
    _ => value ?? 'غير معروف',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('إدارة إشعارات أثَر'),
      actions: [
        if (_authorized)
          IconButton(
            tooltip: 'تسجيل الخروج',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (mounted) {
                setState(() {
                  _authorized = false;
                  _campaigns = [];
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
          ? const AthaarLoadingState()
          : !_supported
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'لوحة إدارة الإشعارات متاحة على الويب وAndroid وiOS.',
                ),
              ),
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
        'إعداد Firebase Web غير مكتمل',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      SizedBox(height: 12),
      Text(
        'أضف إعدادات تطبيق Firebase Web إلى متغيرات البناء '
        'FIREBASE_API_KEY وFIREBASE_APP_ID و'
        'FIREBASE_MESSAGING_SENDER_ID وFIREBASE_PROJECT_ID '
        'وFIREBASE_AUTH_DOMAIN، ثم أعد بناء الموقع.',
        textAlign: TextAlign.center,
      ),
    ],
  );

  Widget _loginView() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Icon(Icons.admin_panel_settings_outlined, size: 54),
      const SizedBox(height: 12),
      const Text(
        'دخول فريق الإدارة',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      const Text(
        'هذه الواجهة مخصصة للحسابات التي مُنحت صلاحية إدارية من الخادم.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(
          labelText: 'البريد الإلكتروني',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _password,
        obscureText: true,
        decoration: const InputDecoration(
          labelText: 'كلمة المرور',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : _login,
        child: _busy
            ? const CircularProgressIndicator()
            : const Text('تسجيل الدخول'),
      ),
      if (_error != null) _errorText(),
    ],
  );

  Widget _adminView() => RefreshIndicator(
    onRefresh: _loadCampaigns,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'إنشاء إشعار جديد',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _title,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'عنوان الإشعار',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _body,
          maxLength: 500,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'نص الإشعار',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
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
              const DropdownMenuItem(value: 'user', child: Text('مستخدم محدد')),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() => _audience = value ?? 'all_opted_in'),
        ),
        if (_audience == 'user') ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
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
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : _send,
          icon: const Icon(Icons.send_rounded),
          label: Text(_busy ? 'جارٍ المعالجة...' : 'إرسال الإشعار'),
        ),
        const SizedBox(height: 8),
        const Text(
          'حالة «اكتمل» تعني قبول FCM للرسائل، ولا تثبت وصولها أو قراءتها على الأجهزة.',
          style: TextStyle(fontSize: 12),
        ),
        if (_error != null) _errorText(),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(
              child: Text(
                'سجل الإشعارات',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: _loadCampaigns,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (_campaigns.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'لا توجد حملات إشعار مسجلة بعد.',
              textAlign: TextAlign.center,
            ),
          ),
        ..._campaigns.map(
          (item) => Card(
            child: ListTile(
              title: Text(item['title']?.toString() ?? 'إشعار'),
              subtitle: Text(
                '${_status(item['status']?.toString())}\n'
                'الأجهزة: ${item['targetCount'] ?? 0} · '
                'قبلها FCM: ${item['acceptedByFcm'] ?? 0} · '
                'أخفق: ${item['failedAtFcm'] ?? 0}',
              ),
              isThreeLine: true,
              trailing: item['status'] == 'queued'
                  ? IconButton(
                      tooltip: 'إلغاء الحملة',
                      onPressed: () => _cancelCampaign(item),
                      icon: const Icon(Icons.cancel_outlined),
                    )
                  : const Icon(Icons.notifications_active_outlined),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _errorText() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      _error!,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
