import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/security.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/kit_assets.dart';
import '../widgets/kit_ui.dart';

// ---------------------------------------------------------------------------
// Shared onboarding/auth building blocks (pages/on-*.html).
// Every on-* page is: .brand · .progress · h2.big · p · body · buttons,
// with no header.
// ---------------------------------------------------------------------------

/// The on-* page frame: brand block, progress bar, big title, paragraph,
/// then [children].
class OnbPage extends StatelessWidget {
  const OnbPage({
    super.key,
    required this.progress,
    required this.title,
    required this.subtitle,
    required this.children,
    this.art = false,
  });

  /// Shows the welcome illustration under the brand (on-welcome).
  final bool art;
  final double progress;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => KitPage(
    children: [
      const KitBrand(),
      if (art) const KitWelcomeArt(),
      KitProgress(progress),
      KitBigTitle(title),
      KitParagraph(subtitle),
      ...children,
    ],
  );
}

BoxDecoration _inputBox(BuildContext context) {
  final dark = Kit.dark(context);
  return BoxDecoration(
    color: dark ? Kit.dInput : Kit.inputFill,
    borderRadius: BorderRadius.circular(13),
    border: Border.all(color: dark ? Kit.dInputBorder : Kit.inputBorder),
  );
}

/// `label` + input-styled box holding a checkbox (or switch): the kit
/// draws acknowledgement controls as labelled input rows.
class OnbCheckField extends StatelessWidget {
  const OnbCheckField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.toggleKey,
    this.isSwitch = false,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key? toggleKey;
  final bool isSwitch;

  @override
  Widget build(BuildContext context) => KitLabel(
    label,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: toggleKey,
        borderRadius: BorderRadius.circular(13),
        onTap: () => onChanged(!value),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
          decoration: _inputBox(context),
          child: Row(
            children: [
              if (isSwitch)
                Switch(value: value, onChanged: onChanged)
              else
                Checkbox(
                  value: value,
                  activeColor: Kit.green,
                  onChanged: (v) => onChanged(v ?? false),
                ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 14, color: Kit.mutedOf(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// `label` + password `input` with a show/hide control.
class OnbPasswordField extends StatefulWidget {
  const OnbPasswordField({
    super.key,
    required this.label,
    required this.controller,
    required this.actionId,
  });
  final String label;
  final TextEditingController controller;
  final String actionId;

  @override
  State<OnbPasswordField> createState() => _OnbPasswordFieldState();
}

class _OnbPasswordFieldState extends State<OnbPasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => KitField(
    label: widget.label,
    controller: widget.controller,
    obscure: !_visible,
    ltr: true,
    suffix: IconButton(
      key: Key('${widget.actionId}.visibility'),
      icon: KitIcon(
        'eye',
        size: 20,
        color: _visible ? Kit.green : Kit.mutedOf(context),
      ),
      onPressed: () => setState(() => _visible = !_visible),
    ),
  );
}

/// `label` + read-only input-styled box with key/value summary rows.
class OnbSummaryField extends StatelessWidget {
  const OnbSummaryField({super.key, required this.label, required this.rows});
  final String label;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => KitLabel(
    label,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: _inputBox(context),
      child: Column(
        children: [for (final (k, v) in rows) KitKV(k, v.isEmpty ? '—' : v)],
      ),
    ),
  );
}

/// `label` + read-only recovery key input (LTR, selectable).
class OnbKeyField extends StatelessWidget {
  const OnbKeyField({
    super.key,
    required this.label,
    required this.value,
    this.fieldKey,
  });
  final String label;
  final String value;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) => KitLabel(
    label,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _inputBox(context),
      child: SelectableText(
        value,
        key: fieldKey,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: Kit.textOf(context),
        ),
      ),
    ),
  );
}

/// Error line in the kit's warning notice style.
Widget onbError(String text) =>
    text.isEmpty ? const SizedBox.shrink() : KitNotice(text, warning: true);

/// Copies a recovery key to the clipboard.
Future<void> copyRecoveryKey(BuildContext context, String key) async {
  await Clipboard.setData(ClipboardData(text: key));
  if (context.mounted) {
    showOk(
      context,
      'کلید کپی شد؛ مراقب حافظه موقت باشید.',
      'Key copied; mind the clipboard.',
    );
  }
}

/// Hands the recovery key to the system share sheet so the user can save
/// it outside the device (notes, files, print).
Future<void> saveRecoveryKey(BuildContext context, String key) async {
  final fa = context.fa;
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: key,
        subject: tr(fa, 'کلید اضطراری هلیوم', 'Helium recovery key'),
      ),
    );
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

// ---------------------------------------------------------------------------
// on-welcome
// ---------------------------------------------------------------------------

/// First-run setup wizard. Staged in memory only; the workspace is
/// created atomically on the review step. Fresh install contains no
/// business data and opens here, never the dashboard.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    // Reference: pages/on-welcome.html + screens/on-welcome.png
    return OnbPage(
      art: true,
      progress: 0.14,
      title: tr(fa, 'به هلیوم خوش آمدید', 'Welcome to Helium'),
      subtitle: tr(
        fa,
        'برای شروع، یک کسب‌وکار جدید بسازید یا نسخه پشتیبان خود را بازیابی کنید.',
        'To start, create a new business or restore your backup.',
      ),
      children: [
        KitNotice(
          tr(
            fa,
            'تمام اطلاعات روی دستگاه شما باقی می‌ماند.',
            'All your data stays on this device.',
          ),
        ),
        KitButton(
          tr(fa, 'راه‌اندازی کسب‌وکار', 'Set up a business'),
          key: const Key('welcome.new'),
          primary: true,
          onPressed: () => context.push('/setup'),
        ),
        KitButton(
          tr(fa, 'بازیابی نسخه پشتیبان', 'Restore a backup'),
          key: const Key('welcome.restore'),
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const RestorePage())),
        ),
        KitButton(
          tr(fa, 'خروج', 'Exit'),
          key: const Key('welcome.exit'),
          primary: true,
          onPressed: () => SystemNavigator.pop(),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Setup wizard: on-business · on-fiscal · on-warehouse · on-admin ·
// on-recovery-key · on-backup · on-review · on-success · on-cancel-setup
// ---------------------------------------------------------------------------

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  int _step = 0;
  bool _busy = false;
  bool _cancelling = false;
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
  String _currency = 'IRR';
  // 'toman' | 'rial' | 'base' (base unit = IRR = rial display).
  String _displayUnit = 'toman';
  String _calendar = 'jalali';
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

  // Progress widths from the mockups (pages/on-*.html).
  double get _progress => _cancelling
      ? 0.14
      : switch (_step) {
          0 => 0.28,
          1 => 0.42,
          2 => 0.56,
          3 => 0.70,
          4 => 0.70,
          5 => 0.84,
          6 => 0.98,
          _ => 0.14,
        };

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

  String _subtitle(bool fa) => switch (_step) {
    0 => tr(
      fa,
      'مشخصات مورد استفاده در فاکتورها و گزارش‌ها.',
      'Details used on invoices and reports.',
    ),
    1 => tr(
      fa,
      'تنظیمات مبنای حسابداری را تعیین کنید.',
      'Set the accounting basics.',
    ),
    2 => tr(
      fa,
      'نام انبار اصلی و صندوق پیش‌فرض را تعیین کنید.',
      'Name the main warehouse and the default cash account.',
    ),
    3 => tr(
      fa,
      'حساب مدیر تنها روی همین دستگاه ایجاد می‌شود.',
      'The admin account is created on this device only.',
    ),
    4 => tr(
      fa,
      'کلید را در مکانی امن خارج از دستگاه نگه دارید.',
      'Keep the key somewhere safe outside the device.',
    ),
    5 => tr(fa, 'تنظیمات قابل تغییر در آینده.', 'You can change these later.'),
    6 => tr(
      fa,
      'قبل از ایجاد پایگاه داده، تنظیمات را مرور کنید.',
      'Review the settings before the database is created.',
    ),
    _ => tr(
      fa,
      'کسب‌وکار شما با موفقیت ایجاد شد.',
      'Your business was created successfully.',
    ),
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
            _fiscalEnd.text.trim().compareTo(_fiscalStart.text.trim()) < 0) {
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

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/welcome');
    }
  }

  void _back() {
    if (_created) return;
    if (_cancelling) {
      setState(() => _cancelling = false);
      return;
    }
    final steps = _steps;
    final idx = steps.indexOf(_step);
    _error = '';
    if (idx <= 0) {
      _leave();
    } else {
      if (_step == 4) {
        // Abandoning the recovery step discards the staged key.
        _recoveryKey = '';
        _recoveryAck = false;
      }
      setState(() => _step = steps[idx - 1]);
    }
  }

  /// on-cancel-setup · "حذف پیش‌نویس و بازگشت": drop the staged draft
  /// (nothing was written yet) and return to the welcome screen.
  void _discardDraft() {
    for (final c in [
      _bizName,
      _owner,
      _tax,
      _phone,
      _address,
      _warehouse,
      _cash,
      _adminName,
      _username,
      _pw,
      _pw2,
    ]) {
      c.clear();
    }
    _recoveryKey = '';
    _recoveryAck = false;
    _reviewAck = false;
    context.app.previewPrefs(fa: true, themeMode: ThemeMode.system);
    _leave();
  }

  Future<void> _create() async {
    final app = context.app;
    setState(() => _busy = true);
    try {
      final unit = _displayUnit == 'toman' ? 'toman' : 'rial';
      await app.repo.createWorkspace(
        SetupInput(
          businessName: _bizName.text,
          owner: _owner.text,
          taxId: _tax.text,
          phone: _phone.text,
          address: _address.text,
          fiscalStart: _fiscalStart.text.trim(),
          fiscalEnd: _fiscalEnd.text.trim(),
          currency: _currency,
          displayUnit: unit,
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
      // Display preferences read by the app at runtime.
      await app.repo.setSetting('display_unit', unit);
      await app.repo.setSetting('calendar', _calendar);
      _pw.clear();
      _pw2.clear();
      _recoveryKey = '';
      _created = true;
      setState(() {
        _error = '';
        _step = 7;
      });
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
    final Widget page;
    if (_cancelling) {
      // Reference: pages/on-cancel-setup.html
      page = OnbPage(
        key: const ValueKey('setup.cancel'),
        progress: _progress,
        title: tr(fa, 'لغو راه‌اندازی؟', 'Cancel setup?'),
        subtitle: tr(
          fa,
          'اطلاعات واردشده در این جلسه ذخیره نخواهد شد.',
          'Information entered in this session will not be saved.',
        ),
        children: [
          KitButton(
            tr(fa, 'ادامه راه‌اندازی', 'Continue setup'),
            key: const Key('cancel-setup.continue'),
            primary: true,
            onPressed: () => setState(() => _cancelling = false),
          ),
          KitButton(
            tr(fa, 'حذف پیش‌نویس و بازگشت', 'Discard draft and go back'),
            key: const Key('cancel-setup.discard'),
            onPressed: _discardDraft,
          ),
        ],
      );
    } else {
      page = OnbPage(
        key: ValueKey('setup.step.$_step'),
        progress: _progress,
        title: _title(fa),
        subtitle: _subtitle(fa),
        children: [..._stepBody(fa), onbError(_error), ..._buttons(fa)],
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: page,
    );
  }

  List<Widget> _buttons(bool fa) {
    final cancel = KitButton(
      tr(fa, 'لغو راه‌اندازی', 'Cancel setup'),
      key: const Key('setup.cancel'),
      onPressed: _busy ? null : () => setState(() => _cancelling = true),
    );
    final back = KitButton(
      tr(fa, 'بازگشت', 'Back'),
      key: const Key('setup.back'),
      onPressed: _busy ? null : _back,
    );
    switch (_step) {
      case 4:
        // on-recovery-key: copy · save (primary), continue · back.
        return [
          KitButton(
            tr(fa, 'کپی کلید', 'Copy key'),
            key: const Key('recovery-key.copy'),
            primary: true,
            icon: 'share',
            onPressed: () => copyRecoveryKey(context, _recoveryKey),
          ),
          KitButton(
            tr(fa, 'ذخیره کلید', 'Save key'),
            key: const Key('recovery-key.save'),
            primary: true,
            icon: 'download',
            onPressed: () => saveRecoveryKey(context, _recoveryKey),
          ),
          KitButton(
            tr(fa, 'ادامه', 'Continue'),
            key: const Key('setup.next'),
            onPressed: _next,
          ),
          back,
        ];
      case 5:
        // on-backup: continue · back · cancel (all secondary).
        return [
          KitButton(
            tr(fa, 'ادامه', 'Continue'),
            key: const Key('setup.next'),
            onPressed: _next,
          ),
          back,
          cancel,
        ];
      case 6:
        return [
          KitButton(
            tr(fa, 'ایجاد و شروع', 'Create & start'),
            key: const Key('review.create'),
            primary: true,
            busy: _busy,
            onPressed: _next,
          ),
          back,
          cancel,
        ];
      case 7:
        return [
          KitButton(
            tr(fa, 'شروع استفاده', 'Start using Helium'),
            key: const Key('success.start'),
            primary: true,
            onPressed: _finish,
          ),
        ];
      default:
        return [
          KitButton(
            tr(fa, 'ادامه', 'Continue'),
            key: const Key('setup.next'),
            primary: true,
            onPressed: _next,
          ),
          back,
          cancel,
        ];
    }
  }

  List<Widget> _stepBody(bool fa) {
    switch (_step) {
      case 0:
        // Reference: pages/on-business.html
        return [
          KitField(
            key: const Key('business.name'),
            label: tr(fa, 'نام کسب‌وکار *', 'Business name *'),
            controller: _bizName,
          ),
          KitField(
            key: const Key('business.owner'),
            label: tr(fa, 'نام مالک', 'Owner name'),
            controller: _owner,
          ),
          KitField(
            key: const Key('business.tax'),
            label: tr(fa, 'کد اقتصادی', 'Tax / economic code'),
            controller: _tax,
            ltr: true,
          ),
          KitField(
            key: const Key('business.phone'),
            label: tr(fa, 'شماره تماس', 'Phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            ltr: true,
          ),
          KitField(
            key: const Key('business.address'),
            label: tr(fa, 'نشانی', 'Address'),
            controller: _address,
          ),
        ];
      case 1:
        // Reference: pages/on-fiscal.html
        return [
          KitField(
            key: const Key('fiscal.start'),
            label: tr(fa, 'شروع سال مالی *', 'Fiscal year start *'),
            hint: 'YYYY-MM-DD',
            controller: _fiscalStart,
            ltr: true,
          ),
          KitField(
            key: const Key('fiscal.end'),
            label: tr(fa, 'پایان سال مالی *', 'Fiscal year end *'),
            hint: 'YYYY-MM-DD',
            controller: _fiscalEnd,
            ltr: true,
          ),
          // Amounts are stored as exact IRR integers; IRR is the only
          // base currency the ledger supports.
          KitSelect<String>(
            key: const ValueKey('fiscal.currency'),
            label: tr(fa, 'واحد پول پایه', 'Base currency'),
            value: _currency,
            items: [('IRR', tr(fa, 'ریال IRR', 'Rial IRR'))],
            onChanged: (v) => setState(() => _currency = v ?? 'IRR'),
          ),
          KitSelect<String>(
            key: const ValueKey('fiscal.display'),
            label: tr(fa, 'نمایش مبلغ', 'Amount display'),
            value: _displayUnit,
            items: [
              ('toman', tr(fa, 'تومان', 'Toman')),
              ('rial', tr(fa, 'ریال', 'Rial')),
              ('base', tr(fa, 'واحد پایه', 'Base unit')),
            ],
            onChanged: (v) => setState(() => _displayUnit = v ?? 'toman'),
          ),
          KitSelect<String>(
            key: const ValueKey('fiscal.calendar'),
            label: tr(fa, 'تقویم نمایشی', 'Display calendar'),
            value: _calendar,
            items: [
              ('jalali', tr(fa, 'شمسی', 'Solar Hijri')),
              ('gregorian', tr(fa, 'میلادی', 'Gregorian')),
            ],
            onChanged: (v) => setState(() => _calendar = v ?? 'jalali'),
          ),
        ];
      case 2:
        // Reference: pages/on-warehouse.html
        return [
          KitField(
            key: const Key('warehouse.warehouse'),
            label: tr(fa, 'نام انبار *', 'Warehouse name *'),
            controller: _warehouse,
          ),
          KitField(
            key: const Key('warehouse.cash'),
            label: tr(fa, 'نام صندوق *', 'Cash account name *'),
            controller: _cash,
          ),
          KitNotice(
            tr(
              fa,
              'موجودی و مانده اولیه صفر است؛ بعداً سند افتتاحیه ثبت کنید.',
              'Opening stock and balances are zero; post an opening entry later.',
            ),
          ),
        ];
      case 3:
        // Reference: pages/on-admin.html
        return [
          KitField(
            key: const Key('admin.name'),
            label: tr(fa, 'نام نمایشی *', 'Display name *'),
            controller: _adminName,
          ),
          KitField(
            key: const Key('admin.username'),
            label: tr(fa, 'نام کاربری *', 'Username *'),
            controller: _username,
            ltr: true,
          ),
          KitSelect<bool>(
            key: const Key('admin.mode'),
            label: tr(fa, 'محافظت از برنامه', 'App protection'),
            value: _protected,
            items: [
              (false, tr(fa, 'بدون رمز عبور', 'No password')),
              (true, tr(fa, 'با رمز عبور', 'With password')),
            ],
            onChanged: (v) => setState(() {
              _protected = v ?? false;
              if (!_protected) {
                _pw.clear();
                _pw2.clear();
                _recoveryKey = '';
                _recoveryAck = false;
              }
            }),
          ),
          if (_protected) ...[
            OnbPasswordField(
              key: const Key('admin.password'),
              label: tr(fa, 'رمز عبور', 'Password'),
              controller: _pw,
              actionId: 'admin.password',
            ),
            OnbPasswordField(
              key: const Key('admin.confirm'),
              label: tr(fa, 'تکرار رمز عبور', 'Repeat password'),
              controller: _pw2,
              actionId: 'admin.confirm',
            ),
          ],
          KitNotice(
            _protected
                ? tr(
                    fa,
                    'رمز عبور ۱۲ تا ۱۲۸ نویسه است. قفل برنامه رمزنگاری پایگاه داده نیست.',
                    'Password is 12–128 characters. App lock is not database encryption.',
                  )
                : tr(
                    fa,
                    'در حالت بدون رمز هر شخص دارای دسترسی به دستگاه می‌تواند وارد شود.',
                    'Without a password, anyone with access to this device can sign in.',
                  ),
          ),
        ];
      case 4:
        // Reference: pages/on-recovery-key.html
        return [
          OnbKeyField(
            label: tr(fa, 'کلید اضطراری', 'Recovery key'),
            value: _recoveryKey,
            fieldKey: const Key('recovery-key.key'),
          ),
          OnbCheckField(
            label: tr(
              fa,
              'کلید را در جای امن ذخیره کرده‌ام',
              'I saved the key somewhere safe',
            ),
            value: _recoveryAck,
            toggleKey: const Key('recovery-key.ack'),
            onChanged: (v) => setState(() => _recoveryAck = v),
          ),
          KitNotice(
            tr(
              fa,
              'کلید واقعی فقط یک بار نمایش داده می‌شود.',
              'The real key is shown only once.',
            ),
          ),
        ];
      case 5:
        // Reference: pages/on-backup.html
        return [
          OnbCheckField(
            label: tr(
              fa,
              'پشتیبان خودکار هنگام اجرای برنامه',
              'Automatic backup while the app runs',
            ),
            value: _backupAuto,
            isSwitch: true,
            toggleKey: const Key('backup.auto'),
            onChanged: (v) => setState(() => _backupAuto = v),
          ),
          KitSelect<String>(
            key: const Key('backup.theme'),
            label: tr(fa, 'پوسته', 'Theme'),
            value: _themeMode,
            items: [
              ('light', tr(fa, 'روشن', 'Light')),
              ('dark', tr(fa, 'تاریک', 'Dark')),
              ('system', tr(fa, 'سیستم', 'System')),
            ],
            onChanged: (v) {
              setState(() => _themeMode = v ?? 'system');
              context.app.previewPrefs(
                themeMode: switch (_themeMode) {
                  'light' => ThemeMode.light,
                  'dark' => ThemeMode.dark,
                  _ => ThemeMode.system,
                },
              );
            },
          ),
          KitSelect<String>(
            key: const Key('backup.language'),
            label: tr(fa, 'زبان', 'Language'),
            value: _language,
            items: const [('fa', 'فارسی'), ('en', 'English')],
            onChanged: (v) {
              setState(() => _language = v ?? 'fa');
              context.app.previewPrefs(fa: _language == 'fa');
            },
          ),
        ];
      case 6:
        // Reference: pages/on-review.html
        final unitLabel = switch (_displayUnit) {
          'rial' => tr(fa, 'ریال', 'Rial'),
          'base' => tr(fa, 'واحد پایه', 'Base unit'),
          _ => tr(fa, 'تومان', 'Toman'),
        };
        return [
          OnbSummaryField(
            key: const Key('review.summary'),
            label: tr(fa, 'خلاصه تنظیمات', 'Settings summary'),
            rows: [
              (tr(fa, 'کسب‌وکار', 'Business'), _bizName.text.trim()),
              (
                tr(fa, 'دوره مالی', 'Fiscal period'),
                '${_fiscalStart.text.trim()} — ${_fiscalEnd.text.trim()}',
              ),
              (tr(fa, 'واحد پول', 'Currency'), '$_currency · $unitLabel'),
              (
                tr(fa, 'تقویم', 'Calendar'),
                _calendar == 'jalali'
                    ? tr(fa, 'شمسی', 'Solar Hijri')
                    : tr(fa, 'میلادی', 'Gregorian'),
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
                    ? tr(
                        fa,
                        'رمز عبور + کلید اضطراری',
                        'Password + recovery key',
                      )
                    : tr(fa, 'بدون رمز', 'No password'),
              ),
              (
                tr(fa, 'پشتیبان خودکار', 'Automatic backup'),
                _backupAuto ? tr(fa, 'فعال', 'On') : tr(fa, 'غیرفعال', 'Off'),
              ),
            ],
          ),
          OnbCheckField(
            label: tr(
              fa,
              'اطلاعات را بررسی کردم',
              'I reviewed this information',
            ),
            value: _reviewAck,
            toggleKey: const Key('review.ack'),
            onChanged: (v) => setState(() => _reviewAck = v),
          ),
          KitNotice(
            tr(
              fa,
              'ایجاد فقط پس از تأیید نهایی انجام می‌شود.',
              'Nothing is created until you confirm.',
            ),
          ),
        ];
      default:
        // Reference: pages/on-success.html
        return [
          KitNotice(
            tr(
              fa,
              'کسب‌وکار شما با موجودی صفر ایجاد شد؛ همه اطلاعات روی همین دستگاه ذخیره شده است.',
              'Your business was created with zero balances; all data is stored on this device.',
            ),
          ),
        ];
    }
  }
}

// ---------------------------------------------------------------------------
// on-restore · on-restore-review
// ---------------------------------------------------------------------------

/// Inspect-then-restore from the welcome screen: pick a local backup,
/// inspect a temporary copy (the source file is never modified), review
/// its summary, then swap it in with a rollback copy of the current
/// database. Restore never removes a password.
class RestorePage extends StatefulWidget {
  const RestorePage({super.key});

  @override
  State<RestorePage> createState() => _RestorePageState();
}

class _BackupInfo {
  _BackupInfo({
    required this.file,
    required this.name,
    required this.business,
    required this.fiscal,
    required this.users,
    required this.protectedUsers,
    required this.modified,
    required this.size,
  });
  final File file;
  final String name;
  final String business;
  final String fiscal;
  final int users;
  final int protectedUsers;
  final DateTime? modified;
  final int size;
}

class _RestorePageState extends State<RestorePage> {
  bool _review = false;
  bool _busy = false;
  bool _ack = false;
  String _error = '';
  File? _file;
  String _fileName = '';
  _BackupInfo? _info;
  final _fileCtrl = TextEditingController();

  @override
  void dispose() {
    _fileCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await FilePicker.pickFile();
    if (picked == null || picked.path == null) return; // cancelled
    setState(() {
      _file = File(picked.path!);
      _fileName = picked.name;
      _fileCtrl.text = picked.name;
      _error = '';
    });
  }

  Future<void> _inspect() async {
    final fa = context.fa;
    if (_file == null) {
      await _pick();
      if (_file == null) return;
    }
    final src = _file!;
    setState(() {
      _busy = true;
      _error = '';
    });
    File? inspectFile;
    try {
      final bytes = await src.openRead(0, 16).first;
      final header = String.fromCharCodes(bytes.take(15));
      if (header != 'SQLite format 3') {
        throw err('فایل پشتیبان معتبر نیست.', 'Not a valid backup file.');
      }
      final tmp = await getTemporaryDirectory();
      inspectFile = File(p.join(tmp.path, 'helium-restore-inspect.db'));
      await src.copy(inspectFile.path);
      final inspectDb = HeliumDb(openInspectionExecutor(inspectFile));
      final repo = Repo(inspectDb);
      DbRow? biz;
      var users = <DbRow>[];
      try {
        final integrity = await repo.integrityCheck();
        final configured = integrity == 'ok' && await repo.isConfigured();
        if (configured) {
          biz = await repo.business();
          users = await repo.users();
        }
      } finally {
        await inspectDb.close();
      }
      if (biz == null) {
        throw err(
          'نسخه پشتیبان کسب‌وکار پیکربندی‌شده ندارد.',
          'Backup has no configured workspace.',
        );
      }
      DateTime? modified;
      var size = 0;
      try {
        modified = await src.lastModified();
        size = await src.length();
      } catch (_) {}
      final fiscalStart = rs(biz, 'fiscal_start');
      final fiscalEnd = rs(biz, 'fiscal_end');
      _info = _BackupInfo(
        file: src,
        name: _fileName,
        business: rs(biz, 'name'),
        fiscal: fiscalStart.isEmpty ? '' : '$fiscalStart — $fiscalEnd',
        users: users.length,
        protectedUsers: users
            .where((u) => rs(u, 'protection') == 'password')
            .length,
        modified: modified,
        size: size,
      );
      setState(() {
        _review = true;
        _ack = false;
      });
    } catch (e) {
      setState(
        () =>
            _error = e is HeliumException ? e.message(fa) : tr(fa, '$e', '$e'),
      );
    } finally {
      if (inspectFile != null) {
        await inspectFile.delete().catchError((_) => inspectFile!);
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final info = _info;
    if (info == null) return;
    final app = context.app;
    final fa = context.fa;
    final router = GoRouter.of(context);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final dbFile = await databaseFile();
      final rollback = File('${dbFile.path}.rollback');
      await app.repo.checkpoint();
      await app.repo.db.close();
      if (await dbFile.exists()) {
        await dbFile.copy(rollback.path);
      }
      // Remove WAL/SHM sidecars so the restored file is authoritative.
      for (final suffix in ['-wal', '-shm']) {
        final side = File('${dbFile.path}$suffix');
        if (await side.exists()) await side.delete();
      }
      await info.file.copy(dbFile.path);
      app.repo = Repo(await openDatabase());
      final restoredOk =
          await app.repo.integrityCheck() == 'ok' &&
          await app.repo.isConfigured();
      if (!restoredOk) {
        await app.repo.db.close();
        if (await rollback.exists()) await rollback.copy(dbFile.path);
        app.repo = Repo(await openDatabase());
        throw err(
          'بازیابی ناموفق بود؛ داده قبلی برگردانده شد.',
          'Restore failed; previous data was rolled back.',
        );
      }
      await app.repo.audit('backup.restore', 'backup', null, info.name);
      if (mounted) {
        showOk(context, 'نسخه پشتیبان بازیابی شد.', 'Backup restored.');
      }
      await app.init();
      router.go('/home');
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is HeliumException ? e.message(fa) : '$e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sizeLabel(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    if (!_review) {
      // Reference: pages/on-restore.html
      return OnbPage(
        key: const ValueKey('restore.pick'),
        progress: 0.14,
        title: tr(fa, 'بازیابی نسخه پشتیبان', 'Restore a backup'),
        subtitle: tr(
          fa,
          'فایل پشتیبان محلی را انتخاب کنید.',
          'Choose a local backup file.',
        ),
        children: [
          KitField(
            key: const Key('restore.file'),
            label: tr(fa, 'فایل پشتیبان', 'Backup file'),
            controller: _fileCtrl,
            readOnly: true,
            onTap: _busy ? null : _pick,
            suffix: IconButton(
              key: const Key('restore.pick'),
              icon: KitIcon('folder', size: 20, color: Kit.green),
              onPressed: _busy ? null : _pick,
            ),
          ),
          KitNotice(
            tr(
              fa,
              'فایل اصلی بدون تغییر باقی می‌ماند.',
              'The original file is left unchanged.',
            ),
          ),
          onbError(_error),
          KitButton(
            tr(fa, 'بررسی فایل', 'Check file'),
            key: const Key('restore.inspect'),
            primary: true,
            busy: _busy,
            onPressed: _inspect,
          ),
          KitButton(
            tr(fa, 'بازگشت', 'Back'),
            key: const Key('restore.back'),
            onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
          ),
        ],
      );
    }
    final info = _info!;
    final modified = info.modified;
    // Reference: pages/on-restore-review.html
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) setState(() => _review = false);
      },
      child: OnbPage(
        key: const ValueKey('restore.review'),
        progress: 0.14,
        title: tr(fa, 'بازبینی نسخه پشتیبان', 'Review backup'),
        subtitle: tr(
          fa,
          'صحت و سازگاری نسخه پشتیبان را بررسی کنید.',
          'Check that the backup is valid and compatible.',
        ),
        children: [
          OnbSummaryField(
            key: const Key('restore-review.summary'),
            label: tr(fa, 'خلاصه نسخه پشتیبان', 'Backup summary'),
            rows: [
              (tr(fa, 'نسخه', 'Version'), tr(fa, 'سازگار', 'Compatible')),
              (tr(fa, 'نام کسب‌وکار', 'Business name'), info.business),
              (tr(fa, 'دوره مالی', 'Fiscal period'), info.fiscal),
              (
                tr(fa, 'تاریخ پشتیبان', 'Backup date'),
                modified == null
                    ? ''
                    : modified
                          .toIso8601String()
                          .substring(0, 16)
                          .replaceAll('T', ' '),
              ),
              (
                tr(fa, 'کاربران', 'Users'),
                '${info.users}${info.protectedUsers > 0 ? tr(fa, ' (دارای رمز عبور)', ' (password-protected)') : ''}',
              ),
              (tr(fa, 'فایل', 'File'), info.name),
              (tr(fa, 'حجم', 'Size'), _sizeLabel(info.size)),
            ],
          ),
          OnbCheckField(
            label: tr(
              fa,
              'بازیابی به محل جدید را تأیید می‌کنم',
              'I confirm restoring to the new location',
            ),
            value: _ack,
            toggleKey: const Key('restore-review.ack'),
            onChanged: (v) => setState(() => _ack = v),
          ),
          KitNotice(
            tr(
              fa,
              'بازیابی رمز یا نقش‌های اصلی را حذف نمی‌کند؛ از داده فعلی نسخه بازگشت نگه داشته می‌شود.',
              'Restore never removes passwords or roles; a rollback copy of current data is kept.',
            ),
          ),
          onbError(_error),
          KitButton(
            tr(fa, 'بازیابی', 'Restore'),
            key: const Key('restore-review.restore'),
            primary: true,
            busy: _busy,
            onPressed: _ack ? _restore : null,
          ),
          KitButton(
            tr(fa, 'بازگشت', 'Back'),
            key: const Key('restore-review.back'),
            onPressed: _busy ? null : () => setState(() => _review = false),
          ),
        ],
      ),
    );
  }
}
