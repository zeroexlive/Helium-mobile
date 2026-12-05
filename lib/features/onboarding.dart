import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../core/format.dart';
import '../core/security.dart';
import '../core/strings.dart';
import '../data/repository.dart';
import '../widgets/common.dart';
import 'settings.dart' show restoreBackupFlow;

/// First-run setup wizard. Staged in memory only; the workspace is
/// created atomically on the review step. Fresh install contains no
/// business data and opens here, never the dashboard.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    // Reference: pages/on-welcome.html + screens/on-welcome.png
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const BrandHeader(),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: const LinearProgressIndicator(
                value: 0.14,
                minHeight: 6,
                backgroundColor: Color(0xFFDBE9E5),
                color: HeliumColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              tr(fa, 'به هلیوم خوش آمدید', 'Welcome to Helium'),
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                fa,
                'برای شروع، یک کسب‌وکار جدید بسازید یا نسخه پشتیبان خود را بازیابی کنید.',
                'To start, create a new business or restore your backup.',
              ),
              style: const TextStyle(color: HeliumColors.muted),
            ),
            const SizedBox(height: 15),
            NoticeBox(
              tr(
                fa,
                'تمام اطلاعات روی دستگاه شما باقی می‌ماند.',
                'All your data stays on this device.',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('welcome.new'),
              onPressed: () => context.push('/setup'),
              child: Text(tr(fa, 'راه‌اندازی کسب‌وکار', 'Set up a business')),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              key: const Key('welcome.restore'),
              onPressed: () => restoreBackupFlow(context),
              child: Text(tr(fa, 'بازیابی نسخه پشتیبان', 'Restore a backup')),
            ),
          ],
        ),
      ),
    );
  }
}

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  int _step = 0;
  bool _busy = false;
  String _error = '';

  final _bizName = TextEditingController();
  final _owner = TextEditingController();
  final _tax = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _fiscalStart = TextEditingController(
    text: '${DateTime.now().year}-01-01',
  );
  final _fiscalEnd = TextEditingController(
    text: '${DateTime.now().year}-12-31',
  );
  String _displayUnit = 'toman';
  final _warehouse = TextEditingController();
  final _cash = TextEditingController();
  final _adminName = TextEditingController();
  final _username = TextEditingController();
  bool _protected = false;
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  String _recoveryKey = '';
  bool _recoveryAck = false;
  bool _backupAuto = false;
  String _themeMode = 'system';
  String _language = 'fa';
  bool _reviewAck = false;
  bool _created = false;

  @override
  void dispose() {
    for (final c in [
      _bizName,
      _owner,
      _tax,
      _phone,
      _address,
      _fiscalStart,
      _fiscalEnd,
      _warehouse,
      _cash,
      _adminName,
      _username,
      _pw,
      _pw2,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // Steps: 0 business, 1 fiscal, 2 warehouse, 3 admin,
  // 4 recovery (protected only), 5 backup/appearance, 6 review, 7 success
  List<int> get _steps => [0, 1, 2, 3, if (_protected) 4, 5, 6, 7];

  String _title(bool fa) => switch (_step) {
    0 => tr(fa, 'اطلاعات کسب‌وکار', 'Business information'),
    1 => tr(fa, 'دوره مالی و واحد پول', 'Fiscal period & currency'),
    2 => tr(fa, 'انبار و صندوق اولیه', 'Warehouse & cash'),
    3 => tr(fa, 'حساب مدیر محلی', 'Local admin account'),
    4 => tr(fa, 'کلید اضطراری آفلاین', 'Offline recovery key'),
    5 => tr(fa, 'پشتیبان‌گیری و ظاهر', 'Backup & appearance'),
    6 => tr(fa, 'بازبینی و ایجاد کسب‌وکار', 'Review & create'),
    _ => tr(fa, 'هلیوم آماده استفاده است', 'Helium is ready'),
  };

  bool _validateStep(bool fa) {
    _error = '';
    switch (_step) {
      case 0:
        if (_bizName.text.trim().isEmpty) {
          _error = tr(
            fa,
            'نام کسب‌وکار الزامی است.',
            'Business name is required.',
          );
        }
      case 1:
        if (!isValidIsoDate(_fiscalStart.text.trim()) ||
            !isValidIsoDate(_fiscalEnd.text.trim()) ||
            _fiscalEnd.text.compareTo(_fiscalStart.text) < 0) {
          _error = tr(
            fa,
            'تاریخ‌های دوره مالی معتبر نیستند (YYYY-MM-DD).',
            'Invalid fiscal dates (YYYY-MM-DD).',
          );
        }
      case 2:
        if (_warehouse.text.trim().isEmpty || _cash.text.trim().isEmpty) {
          _error = tr(
            fa,
            'نام انبار و صندوق الزامی است.',
            'Warehouse and cash names are required.',
          );
        }
      case 3:
        if (_adminName.text.trim().isEmpty || _username.text.trim().isEmpty) {
          _error = tr(
            fa,
            'نام نمایشی و نام کاربری الزامی است.',
            'Display name and username are required.',
          );
        } else if (_protected &&
            (_pw.text.length < 12 || _pw.text.length > 128)) {
          _error = tr(
            fa,
            'رمز عبور باید ۱۲ تا ۱۲۸ نویسه باشد.',
            'Password must be 12–128 characters.',
          );
        } else if (_protected && _pw.text != _pw2.text) {
          _error = tr(
            fa,
            'رمز عبور و تکرار آن یکسان نیست.',
            'Passwords do not match.',
          );
        }
      case 4:
        if (!_recoveryAck) {
          _error = tr(
            fa,
            'ذخیره کلید اضطراری را تأیید کنید.',
            'Confirm you saved the recovery key.',
          );
        }
      case 6:
        if (!_reviewAck) {
          _error = tr(
            fa,
            'اطلاعات را بررسی و تأیید کنید.',
            'Review and confirm the details.',
          );
        }
    }
    setState(() {});
    return _error.isEmpty;
  }

  Future<void> _next() async {
    final fa = context.fa;
    if (!_validateStep(fa)) return;
    if (_step == 3 && _protected && _recoveryKey.isEmpty) {
      _recoveryKey = generateRecoveryKey();
    }
    if (_step == 6) {
      await _create();
      return;
    }
    final steps = _steps;
    final idx = steps.indexOf(_step);
    if (idx < steps.length - 1) {
      setState(() => _step = steps[idx + 1]);
    }
  }

  void _back() {
    final steps = _steps;
    final idx = steps.indexOf(_step);
    if (idx <= 0) {
      context.pop();
    } else {
      if (_step == 4) {
        // Abandoning the recovery step discards the staged key.
        _recoveryKey = '';
        _recoveryAck = false;
      }
      setState(() => _step = steps[idx - 1]);
    }
  }

  Future<void> _create() async {
    final app = context.app;
    setState(() => _busy = true);
    try {
      await app.repo.createWorkspace(
        SetupInput(
          businessName: _bizName.text,
          owner: _owner.text,
          taxId: _tax.text,
          phone: _phone.text,
          address: _address.text,
          fiscalStart: _fiscalStart.text.trim(),
          fiscalEnd: _fiscalEnd.text.trim(),
          displayUnit: _displayUnit,
          warehouseName: _warehouse.text,
          cashName: _cash.text,
          adminName: _adminName.text,
          username: _username.text,
          password: _protected ? _pw.text : null,
          recoveryKey: _protected ? _recoveryKey : null,
          themeMode: _themeMode,
          language: _language,
          backupAuto: _backupAuto,
        ),
      );
      _pw.clear();
      _pw2.clear();
      _recoveryKey = '';
      _created = true;
      setState(() => _step = 7);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    final app = context.app;
    final users = await app.repo.users();
    if (users.isNotEmpty) await app.afterSetup(users.first);
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final steps = _steps;
    final progress = (steps.indexOf(_step) + 1) / steps.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_title(fa)),
        leading: _created
            ? const SizedBox.shrink()
            : IconButton(
                key: const Key('setup.back'),
                icon: KitIcon('back'),
                onPressed: _back,
              ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: progress),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_error.isNotEmpty)
                    Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(_error),
                      ),
                    ),
                  ..._stepBody(fa),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: _step == 7
                  ? FilledButton(
                      key: const Key('success.start'),
                      onPressed: _finish,
                      child: Text(tr(fa, 'شروع استفاده', 'Start using Helium')),
                    )
                  : FilledButton(
                      key: Key(_step == 6 ? 'review.create' : 'setup.next'),
                      onPressed: _busy ? null : _next,
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _step == 6
                                  ? tr(fa, 'ایجاد و شروع', 'Create & start')
                                  : tr(fa, 'ادامه', 'Continue'),
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _stepBody(bool fa) {
    switch (_step) {
      case 0:
        return [
          TextFieldX(
            key: const Key('business.name'),
            controller: _bizName,
            labelFa: 'نام کسب‌وکار *',
            labelEn: 'Business name *',
          ),
          TextFieldX(
            key: const Key('business.owner'),
            controller: _owner,
            labelFa: 'نام مالک',
            labelEn: 'Owner name',
          ),
          TextFieldX(
            key: const Key('business.tax'),
            controller: _tax,
            labelFa: 'کد اقتصادی',
            labelEn: 'Tax / economic code',
          ),
          TextFieldX(
            key: const Key('business.phone'),
            controller: _phone,
            labelFa: 'شماره تماس',
            labelEn: 'Phone',
            keyboardType: TextInputType.phone,
          ),
          TextFieldX(
            key: const Key('business.address'),
            controller: _address,
            labelFa: 'نشانی',
            labelEn: 'Address',
            maxLines: 2,
          ),
        ];
      case 1:
        return [
          TextFieldX(
            key: const Key('fiscal.start'),
            controller: _fiscalStart,
            labelFa: 'شروع سال مالی (YYYY-MM-DD) *',
            labelEn: 'Fiscal year start (YYYY-MM-DD) *',
            textDirection: TextDirection.ltr,
          ),
          TextFieldX(
            key: const Key('fiscal.end'),
            controller: _fiscalEnd,
            labelFa: 'پایان سال مالی (YYYY-MM-DD) *',
            labelEn: 'Fiscal year end (YYYY-MM-DD) *',
            textDirection: TextDirection.ltr,
          ),
          Text(tr(fa, 'نمایش مبلغ', 'Amount display')),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            key: const Key('fiscal.display'),
            segments: [
              ButtonSegment(
                value: 'toman',
                label: Text(tr(fa, 'تومان', 'Toman')),
              ),
              ButtonSegment(value: 'rial', label: Text(tr(fa, 'ریال', 'Rial'))),
            ],
            selected: {_displayUnit},
            onSelectionChanged: (s) => setState(() => _displayUnit = s.first),
          ),
          const SizedBox(height: 12),
          Text(
            tr(
              fa,
              'مبالغ به‌صورت دقیق با واحد پایه ریال ذخیره می‌شوند؛ '
                  'نمایش تومان فقط تبدیل نمایشی است.',
              'Amounts are stored exactly in IRR; Toman is display only.',
            ),
          ),
        ];
      case 2:
        return [
          TextFieldX(
            key: const Key('warehouse.warehouse'),
            controller: _warehouse,
            labelFa: 'نام انبار *',
            labelEn: 'Warehouse name *',
          ),
          TextFieldX(
            key: const Key('warehouse.cash'),
            controller: _cash,
            labelFa: 'نام صندوق *',
            labelEn: 'Cash account name *',
          ),
          Text(
            tr(
              fa,
              'هر دو با موجودی صفر ایجاد می‌شوند.',
              'Both start with zero balance.',
            ),
          ),
        ];
      case 3:
        return [
          TextFieldX(
            key: const Key('admin.name'),
            controller: _adminName,
            labelFa: 'نام نمایشی *',
            labelEn: 'Display name *',
          ),
          TextFieldX(
            key: const Key('admin.username'),
            controller: _username,
            labelFa: 'نام کاربری *',
            labelEn: 'Username *',
            textDirection: TextDirection.ltr,
          ),
          SwitchListTile(
            key: const Key('admin.mode'),
            title: Text(tr(fa, 'محافظت با رمز عبور', 'Password protection')),
            subtitle: Text(
              tr(
                fa,
                'بدون رمز، برنامه مستقیم باز می‌شود. قفل برنامه '
                    'رمزنگاری پایگاه داده نیست.',
                'Without a password the app opens directly. App lock '
                    'is not database encryption.',
              ),
            ),
            value: _protected,
            onChanged: (v) => setState(() {
              _protected = v;
              if (!v) {
                _pw.clear();
                _pw2.clear();
                _recoveryKey = '';
              }
            }),
          ),
          if (_protected) ...[
            PasswordField(
              key: const Key('admin.password'),
              controller: _pw,
              labelFa: 'رمز عبور (۱۲ تا ۱۲۸ نویسه)',
              labelEn: 'Password (12–128 characters)',
              actionId: 'admin.password',
            ),
            PasswordField(
              key: const Key('admin.confirm'),
              controller: _pw2,
              labelFa: 'تکرار رمز عبور',
              labelEn: 'Repeat password',
              actionId: 'admin.confirm',
            ),
          ],
        ];
      case 4:
        return [
          Text(
            tr(
              fa,
              'کلید را در مکانی امن خارج از دستگاه نگه دارید. این کلید '
                  'فقط یک بار نشان داده می‌شود و برای حذف رمز عبور لازم است.',
              'Keep this key somewhere safe outside the device. It is '
                  'shown once and is required to remove the password.',
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SelectableText(
                _recoveryKey,
                key: const Key('recovery-key.key'),
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          OutlinedButton.icon(
            key: const Key('recovery-key.copy'),
            icon: KitIcon('share'),
            label: Text(tr(fa, 'کپی کلید', 'Copy key')),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _recoveryKey));
              if (mounted) {
                showOk(
                  context,
                  'کلید کپی شد؛ مراقب حافظه موقت باشید.',
                  'Key copied; mind the clipboard.',
                );
              }
            },
          ),
          CheckboxListTile(
            key: const Key('recovery-key.ack'),
            title: Text(
              tr(
                fa,
                'کلید را در جای امن ذخیره کرده‌ام',
                'I saved the key somewhere safe',
              ),
            ),
            value: _recoveryAck,
            onChanged: (v) => setState(() => _recoveryAck = v ?? false),
          ),
        ];
      case 5:
        return [
          SwitchListTile(
            key: const Key('backup.auto'),
            title: Text(
              tr(
                fa,
                'پشتیبان خودکار هنگام اجرای برنامه',
                'Automatic backup while the app runs',
              ),
            ),
            value: _backupAuto,
            onChanged: (v) => setState(() => _backupAuto = v),
          ),
          const SizedBox(height: 12),
          Text(tr(fa, 'پوسته', 'Theme')),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            key: const Key('backup.theme'),
            segments: [
              ButtonSegment(
                value: 'system',
                label: Text(tr(fa, 'سیستم', 'System')),
              ),
              ButtonSegment(
                value: 'light',
                label: Text(tr(fa, 'روشن', 'Light')),
              ),
              ButtonSegment(value: 'dark', label: Text(tr(fa, 'تیره', 'Dark'))),
            ],
            selected: {_themeMode},
            onSelectionChanged: (s) => setState(() => _themeMode = s.first),
          ),
          const SizedBox(height: 16),
          Text(tr(fa, 'زبان', 'Language')),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            key: const Key('backup.language'),
            segments: const [
              ButtonSegment(value: 'fa', label: Text('فارسی')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {_language},
            onSelectionChanged: (s) {
              setState(() => _language = s.first);
              context.app.previewPrefs(fa: _language == 'fa');
            },
          ),
        ];
      case 6:
        final rows = <(String, String)>[
          (tr(fa, 'کسب‌وکار', 'Business'), _bizName.text.trim()),
          (
            tr(fa, 'دوره مالی', 'Fiscal period'),
            '${_fiscalStart.text.trim()} — ${_fiscalEnd.text.trim()}',
          ),
          (tr(fa, 'انبار', 'Warehouse'), _warehouse.text.trim()),
          (tr(fa, 'صندوق', 'Cash'), _cash.text.trim()),
          (
            tr(fa, 'مدیر', 'Admin'),
            '${_adminName.text.trim()} (${_username.text.trim()})',
          ),
          (
            tr(fa, 'محافظت', 'Protection'),
            _protected
                ? tr(fa, 'رمز عبور + کلید اضطراری', 'Password + recovery key')
                : tr(fa, 'بدون رمز', 'No password'),
          ),
        ];
        return [
          Card(
            child: Column(
              children: rows
                  .map((r) => ListTile(title: Text(r.$1), subtitle: Text(r.$2)))
                  .toList(),
            ),
          ),
          CheckboxListTile(
            key: const Key('review.ack'),
            title: Text(
              tr(fa, 'اطلاعات را بررسی کردم', 'I reviewed this information'),
            ),
            value: _reviewAck,
            onChanged: (v) => setState(() => _reviewAck = v ?? false),
          ),
        ];
      default:
        return [
          const Center(
            child: KitImage('receipt-success', width: 160, height: 129),
          ),
          const SizedBox(height: 20),
          Text(
            tr(
              fa,
              'کسب‌وکار شما با موجودی صفر ایجاد شد.',
              'Your business was created with zero balances.',
            ),
            textAlign: TextAlign.center,
          ),
        ];
    }
  }
}
