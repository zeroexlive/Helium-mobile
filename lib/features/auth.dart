import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/strings.dart';
import '../data/db.dart';
import '../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import 'onboarding.dart';

String _errText(BuildContext context, Object e) =>
    e is HeliumException ? e.message(context.fa) : '$e';

// ---------------------------------------------------------------------------
// on-login / on-login-error
// ---------------------------------------------------------------------------

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _busy = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final app = context.app;
      final s = await app.repo.settings();
      final remembered = s['auth.remember_user'] ?? '';
      if (remembered.isNotEmpty && mounted) {
        setState(() => _username.text = remembered);
      }
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = context.app;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final user = await app.repo.login(_username.text, _password.text);
      await app.repo.setSetting(
        'auth.remember_user',
        _remember ? _username.text.trim() : '',
      );
      _password.clear();
      app.signIn(user);
      if (mounted) context.go('/home');
    } catch (e) {
      _password.clear();
      if (mounted) {
        final msg = _errText(context, e);
        setState(
          () => _error = msg.isEmpty
              ? tr(
                  context.fa,
                  'نام کاربری یا رمز عبور صحیح نیست.',
                  'Incorrect username or password.',
                )
              : msg,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openRemove() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RemovePasswordPage()));
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final failed = _error.isNotEmpty;
    final usernameField = KitField(
      key: const Key('login.username'),
      fieldKey: const Key('login.username.input'),
      label: tr(fa, 'نام کاربری', 'Username'),
      hint: tr(fa, 'نام کاربری', 'Username'),
      controller: _username,
      ltr: true,
    );
    final passwordField = OnbPasswordField(
      key: const Key('login.password'),
      label: tr(fa, 'رمز عبور', 'Password'),
      controller: _password,
      actionId: 'login.password',
    );
    final removeButton = KitButton(
      tr(fa, 'حذف رمز عبور', 'Remove password'),
      key: const Key('login.remove'),
      onPressed: _busy ? null : _openRemove,
    );

    if (failed) {
      // Reference: pages/on-login-error.html
      return OnbPage(
        key: const ValueKey('login.error'),
        progress: 0.14,
        title: tr(fa, 'ورود ناموفق', 'Login failed'),
        subtitle: _error,
        children: [
          usernameField,
          passwordField,
          KitNotice(
            tr(
              fa,
              'پس از چند تلاش ناموفق، ورود موقتاً با تأخیر انجام می‌شود.',
              'After several failed attempts, login is temporarily delayed.',
            ),
          ),
          KitButton(
            tr(fa, 'تلاش مجدد', 'Try again'),
            key: const Key('login.submit'),
            primary: true,
            busy: _busy,
            onPressed: _submit,
          ),
          removeButton,
        ],
      );
    }

    // Reference: pages/on-login.html
    final business = app.business;
    return OnbPage(
      key: const ValueKey('login.form'),
      progress: 0.14,
      title: tr(fa, 'به هلیوم خوش آمدید', 'Welcome to Helium'),
      subtitle: tr(
        fa,
        'برای ورود، اطلاعات حساب محلی را وارد کنید.',
        'Enter your local account details to sign in.',
      ),
      children: [
        if (business != null)
          KitSelect<int>(
            key: const Key('login.business'),
            label: tr(fa, 'کسب‌وکار', 'Business'),
            value: 0,
            items: [(0, rs(business, 'name'))],
            onChanged: null,
          ),
        usernameField,
        passwordField,
        OnbCheckField(
          label: tr(fa, 'نام کاربری را به خاطر بسپار', 'Remember username'),
          value: _remember,
          toggleKey: const Key('login.remember'),
          onChanged: (v) => setState(() => _remember = v),
        ),
        KitNotice(
          tr(
            fa,
            'بدون ایمیل، پیامک یا اتصال اینترنت.',
            'No email, SMS or internet connection.',
          ),
        ),
        KitButton(
          tr(fa, 'ورود', 'Log in'),
          key: const Key('login.submit'),
          primary: true,
          busy: _busy,
          onPressed: _submit,
        ),
        removeButton,
        KitButton(
          tr(fa, 'خروج', 'Exit'),
          key: const Key('login.exit'),
          primary: true,
          onPressed: _busy ? null : () => SystemNavigator.pop(),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// on-no-password
// ---------------------------------------------------------------------------

class AccountSelectPage extends StatefulWidget {
  const AccountSelectPage({super.key});

  @override
  State<AccountSelectPage> createState() => _AccountSelectPageState();
}

class _AccountSelectPageState extends State<AccountSelectPage> {
  int? _userId;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final users = app.allUsers
        .where((u) => rs(u, 'protection') != 'password')
        .toList();
    final selectedId =
        _userId ?? (users.isEmpty ? null : ri(users.first, 'id'));
    final selected = users.where((u) => ri(u, 'id') == selectedId).firstOrNull;
    return OnbPage(
      progress: 0.14,
      title: tr(fa, 'انتخاب حساب محلی', 'Select local account'),
      subtitle: tr(
        fa,
        'این حساب برای ورود به رمز عبور نیاز ندارد.',
        'This account does not need a password to sign in.',
      ),
      children: [
        KitSelect<int>(
          key: const Key('no-password.account'),
          label: tr(fa, 'حساب محلی', 'Local account'),
          value: selectedId,
          items: [
            for (final u in users)
              (
                ri(u, 'id'),
                rs(u, 'display_name').isEmpty
                    ? rs(u, 'username')
                    : '${rs(u, 'display_name')} (${rs(u, 'username')})',
              ),
          ],
          onChanged: (v) => setState(() => _userId = v),
        ),
        KitNotice(
          tr(
            fa,
            'در حالت تک‌کاربره می‌توان این صفحه را رد کرد.',
            'In single-user mode this screen is skipped.',
          ),
        ),
        KitButton(
          tr(fa, 'ورود', 'Log in'),
          key: const Key('no-password.submit'),
          primary: true,
          onPressed: selected == null
              ? null
              : () {
                  app.signIn(selected);
                  context.go('/home');
                },
        ),
        KitButton(
          tr(fa, 'خروج', 'Exit'),
          key: const Key('no-password.exit'),
          primary: true,
          onPressed: () => SystemNavigator.pop(),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// on-remove-password -> on-confirm-remove -> on-removed
// ---------------------------------------------------------------------------

enum _RemoveStep { verify, confirm, done }

/// Remove password protection with current password or recovery key.
/// Financial data is never deleted by this flow.
class RemovePasswordPage extends StatefulWidget {
  const RemovePasswordPage({super.key});

  @override
  State<RemovePasswordPage> createState() => _RemovePasswordPageState();
}

class _RemovePasswordPageState extends State<RemovePasswordPage> {
  final _username = TextEditingController();
  final _secret = TextEditingController();
  bool _useRecovery = false;
  bool _ack = false;
  bool _busy = false;
  String _error = '';
  String? _selectedUsername;
  _RemoveStep _step = _RemoveStep.verify;

  @override
  void dispose() {
    _username.dispose();
    _secret.dispose();
    super.dispose();
  }

  String _accountName(List<DbRow> protectedUsers) {
    final app = context.app;
    final current = app.authenticated ? app.currentUser : null;
    if (current != null) return rs(current, 'username');
    if (protectedUsers.isNotEmpty) {
      return _selectedUsername ?? rs(protectedUsers.first, 'username');
    }
    return _username.text.trim();
  }

  void _verify(List<DbRow> protectedUsers) {
    final fa = context.fa;
    if (_accountName(protectedUsers).isEmpty) {
      setState(
        () =>
            _error = tr(fa, 'نام کاربری را وارد کنید.', 'Enter the username.'),
      );
      return;
    }
    if (_secret.text.trim().isEmpty) {
      setState(
        () => _error = tr(
          fa,
          'بدون تأیید مالکیت امکان حذف رمز وجود ندارد.',
          'Ownership must be verified to remove the password.',
        ),
      );
      return;
    }
    setState(() {
      _error = '';
      _ack = false;
      _step = _RemoveStep.confirm;
    });
  }

  Future<void> _remove(List<DbRow> protectedUsers) async {
    final app = context.app;
    final username = _accountName(protectedUsers);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await app.repo.removePassword(username, _secret.text, _useRecovery);
      _secret.clear();
      if (mounted) setState(() => _step = _RemoveStep.done);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _errText(context, e);
          _step = _RemoveStep.verify;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enter() async {
    final app = context.app;
    final router = GoRouter.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final signedIn = app.authenticated && app.currentUser != null;
      if (signedIn) {
        final id = ri(app.currentUser!, 'id');
        app.allUsers = await app.repo.users();
        final fresh = app.allUsers.where((u) => ri(u, 'id') == id).firstOrNull;
        if (fresh != null) app.signIn(fresh);
      } else {
        await app.init();
      }
      if (nav.canPop()) nav.pop();
      router.go('/home');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e);
      }
    }
  }

  void _cancel() {
    if (_busy) return;
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      context.go(context.app.authenticated ? '/security' : '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final signedIn = app.authenticated && app.currentUser != null;
    final protectedUsers = app.allUsers
        .where((u) => rs(u, 'protection') == 'password')
        .toList();

    switch (_step) {
      case _RemoveStep.done:
        // Reference: pages/on-removed.html
        return PopScope(
          canPop: false,
          child: OnbPage(
            key: const ValueKey('remove-password.done'),
            progress: 0.14,
            title: tr(fa, 'رمز عبور حذف شد', 'Password removed'),
            subtitle: tr(
              fa,
              'محافظت ورود حساب محلی غیرفعال شده است.',
              'Login protection for the local account is off.',
            ),
            children: [
              KitNotice(
                tr(
                  fa,
                  'می‌توانید بعداً در تنظیمات امنیت رمز جدید تعیین کنید.',
                  'You can set a new password later in security settings.',
                ),
              ),
              KitButton(
                tr(fa, 'ورود به هلیوم', 'Enter Helium'),
                key: const Key('removed.enter'),
                primary: true,
                busy: _busy,
                onPressed: _enter,
              ),
            ],
          ),
        );
      case _RemoveStep.confirm:
        // Reference: pages/on-confirm-remove.html
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !_busy) {
              setState(() => _step = _RemoveStep.verify);
            }
          },
          child: OnbPage(
            key: const ValueKey('remove-password.confirm'),
            progress: 0.14,
            title: tr(fa, 'تأیید حذف محافظت', 'Confirm removing protection'),
            subtitle: tr(
              fa,
              'بعد از حذف رمز، دسترسی به حساب محلی بدون رمز خواهد بود.',
              'After removal, the local account opens without a password.',
            ),
            children: [
              OnbCheckField(
                label: tr(
                  fa,
                  'از پیامد حذف رمز آگاه هستم',
                  'I understand the consequences of removing the password',
                ),
                value: _ack,
                toggleKey: const Key('confirm-remove.ack'),
                onChanged: (v) => setState(() => _ack = v),
              ),
              KitNotice(
                tr(
                  fa,
                  'فاکتورها، اشخاص، انبار و اسناد مالی بدون تغییر می‌مانند.',
                  'Invoices, contacts, inventory and financial records stay unchanged.',
                ),
              ),
              onbError(_error),
              KitButton(
                tr(fa, 'حذف قطعی رمز', 'Remove password'),
                key: const Key('remove-password.submit'),
                primary: true,
                busy: _busy,
                onPressed: _ack ? () => _remove(protectedUsers) : null,
              ),
              KitButton(
                tr(fa, 'انصراف', 'Cancel'),
                key: const Key('confirm-remove.cancel'),
                onPressed: _busy ? null : _cancel,
              ),
            ],
          ),
        );
      case _RemoveStep.verify:
        // Reference: pages/on-remove-password.html
        return OnbPage(
          key: const ValueKey('remove-password.verify'),
          progress: 0.14,
          title: tr(fa, 'حذف رمز عبور', 'Remove password'),
          subtitle: tr(
            fa,
            'این عملیات محافظت ورود را حذف می‌کند، نه اطلاعات حسابداری.',
            'This removes login protection, not your accounting data.',
          ),
          children: [
            if (signedIn)
              KitField(
                key: const Key('remove-password.account'),
                label: tr(fa, 'حساب محلی', 'Local account'),
                initialValue: rs(app.currentUser!, 'username'),
                readOnly: true,
                ltr: true,
              )
            else if (protectedUsers.isNotEmpty)
              KitSelect<String>(
                key: const Key('remove-password.account'),
                label: tr(fa, 'حساب محلی', 'Local account'),
                value: _accountName(protectedUsers),
                items: [
                  for (final u in protectedUsers)
                    (rs(u, 'username'), rs(u, 'username')),
                ],
                onChanged: (v) => setState(() => _selectedUsername = v),
              )
            else
              KitField(
                key: const Key('remove-password.username'),
                label: tr(fa, 'نام کاربری', 'Username'),
                hint: tr(fa, 'نام کاربری', 'Username'),
                controller: _username,
                ltr: true,
              ),
            KitSelect<bool>(
              key: const Key('remove-password.method'),
              label: tr(fa, 'روش تأیید مالکیت', 'Ownership verification'),
              value: _useRecovery,
              items: [
                (false, tr(fa, 'رمز فعلی', 'Current password')),
                (true, tr(fa, 'کلید اضطراری آفلاین', 'Offline recovery key')),
              ],
              onChanged: (v) => setState(() {
                _useRecovery = v ?? false;
                _secret.clear();
              }),
            ),
            OnbPasswordField(
              key: const Key('remove-password.secret'),
              label: tr(
                fa,
                'رمز فعلی یا کلید اضطراری',
                'Current password or recovery key',
              ),
              controller: _secret,
              actionId: 'remove-password.secret',
            ),
            KitNotice(
              tr(
                fa,
                'بدون تأیید مالکیت امکان حذف رمز وجود ندارد.',
                'The password cannot be removed without verifying ownership.',
              ),
            ),
            onbError(_error),
            KitButton(
              tr(fa, 'تأیید مالکیت', 'Verify ownership'),
              key: const Key('remove-password.verify'),
              primary: true,
              onPressed: _busy ? null : () => _verify(protectedUsers),
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('remove-password.cancel'),
              onPressed: _busy ? null : _cancel,
            ),
          ],
        );
    }
  }
}

// ---------------------------------------------------------------------------
// on-security / on-set-password / on-change-password / new recovery key
// ---------------------------------------------------------------------------

enum _SecView { menu, set, change, regen, key }

/// Security settings for the signed-in user: set/change/remove password.
class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _next2 = TextEditingController();
  bool _busy = false;
  bool _ack = false;
  String _error = '';
  String _key = '';
  _SecView _view = _SecView.menu;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _next2.dispose();
    super.dispose();
  }

  void _go(_SecView v) {
    _current.clear();
    _next.clear();
    _next2.clear();
    setState(() {
      _error = '';
      _ack = false;
      _view = v;
    });
  }

  Future<void> _submit() async {
    final app = context.app;
    final fa = context.fa;
    final user = app.currentUser;
    if (user == null) return;
    final regen = _view == _SecView.regen;
    if (!regen && _next.text != _next2.text) {
      setState(
        () => _error = tr(fa, 'رمزها یکسان نیستند.', 'Passwords do not match.'),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final id = ri(user, 'id');
      final key = switch (_view) {
        _SecView.set => await app.repo.setPassword(id, _next.text),
        _SecView.regen => await app.repo.changePassword(
          id,
          _current.text,
          _current.text,
        ),
        _ => await app.repo.changePassword(id, _current.text, _next.text),
      };
      _current.clear();
      _next.clear();
      _next2.clear();
      // Refresh the session for the user who just proved ownership.
      app.allUsers = await app.repo.users();
      final fresh = app.allUsers.where((u) => ri(u, 'id') == id).firstOrNull;
      if (fresh != null) app.signIn(fresh);
      if (mounted) {
        setState(() {
          _key = key;
          _ack = false;
          _view = _SecView.key;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _errText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openRemove() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RemovePasswordPage()));
    if (mounted) setState(() {});
  }

  void _lock() {
    final app = context.app;
    app.signOut();
    context.go('/login');
  }

  Widget _subView(BuildContext context) {
    final fa = context.fa;
    switch (_view) {
      case _SecView.key:
        // Reference: pages/on-recovery-key.html
        return OnbPage(
          key: const ValueKey('security.key'),
          progress: 0.7,
          title: tr(fa, 'کلید اضطراری آفلاین', 'Offline recovery key'),
          subtitle: tr(
            fa,
            'کلید را در مکانی امن خارج از دستگاه نگه دارید.',
            'Keep the key somewhere safe, off this device.',
          ),
          children: [
            OnbKeyField(
              label: tr(fa, 'کلید اضطراری', 'Recovery key'),
              value: _key,
              fieldKey: const Key('security.recovery.key'),
            ),
            OnbCheckField(
              label: tr(
                fa,
                'کلید را در جای امن ذخیره کرده‌ام',
                'I have saved the key somewhere safe',
              ),
              value: _ack,
              toggleKey: const Key('security.recovery.saved'),
              onChanged: (v) => setState(() => _ack = v),
            ),
            KitNotice(
              tr(
                fa,
                'کلید واقعی فقط یک بار نمایش داده می‌شود.',
                'The real key is shown only once.',
              ),
            ),
            KitButton(
              tr(fa, 'کپی کلید', 'Copy key'),
              key: const Key('security.recovery.copy'),
              primary: true,
              onPressed: () => copyRecoveryKey(context, _key),
            ),
            KitButton(
              tr(fa, 'ذخیره کلید', 'Save key'),
              key: const Key('security.recovery.save'),
              primary: true,
              onPressed: () => saveRecoveryKey(context, _key),
            ),
            KitButton(
              tr(fa, 'ادامه', 'Continue'),
              key: const Key('security.recovery.ack'),
              onPressed: _ack
                  ? () {
                      _key = '';
                      _go(_SecView.menu);
                    }
                  : null,
            ),
          ],
        );
      case _SecView.set:
        // Reference: pages/on-set-password.html
        return OnbPage(
          key: const ValueKey('security.set'),
          progress: 0.14,
          title: tr(fa, 'تعریف رمز جدید', 'Set a new password'),
          subtitle: tr(
            fa,
            'برای محافظت از حساب محلی رمز تعیین کنید.',
            'Set a password to protect the local account.',
          ),
          children: [
            OnbPasswordField(
              key: const Key('set-password.next'),
              label: tr(fa, 'رمز جدید', 'New password'),
              controller: _next,
              actionId: 'set-password.next',
            ),
            OnbPasswordField(
              key: const Key('set-password.confirm'),
              label: tr(fa, 'تکرار رمز جدید', 'Repeat new password'),
              controller: _next2,
              actionId: 'set-password.confirm',
            ),
            onbError(_error),
            KitButton(
              tr(fa, 'ذخیره رمز', 'Save password'),
              key: const Key('security.set-password'),
              primary: true,
              busy: _busy,
              onPressed: _submit,
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('set-password.cancel'),
              onPressed: _busy ? null : () => _go(_SecView.menu),
            ),
          ],
        );
      case _SecView.change:
        // Reference: pages/on-change-password.html
        return OnbPage(
          key: const ValueKey('security.change'),
          progress: 0.14,
          title: tr(fa, 'تغییر رمز عبور', 'Change password'),
          subtitle: tr(
            fa,
            'رمز فعلی را تأیید و رمز جدید را وارد کنید.',
            'Confirm the current password and enter a new one.',
          ),
          children: [
            OnbPasswordField(
              key: const Key('change-password.current'),
              label: tr(fa, 'رمز فعلی', 'Current password'),
              controller: _current,
              actionId: 'change-password.current',
            ),
            OnbPasswordField(
              key: const Key('change-password.next'),
              label: tr(fa, 'رمز جدید', 'New password'),
              controller: _next,
              actionId: 'change-password.next',
            ),
            OnbPasswordField(
              key: const Key('change-password.confirm'),
              label: tr(fa, 'تکرار رمز جدید', 'Repeat new password'),
              controller: _next2,
              actionId: 'change-password.confirm',
            ),
            onbError(_error),
            KitButton(
              tr(fa, 'تغییر رمز', 'Change password'),
              key: const Key('change-password.submit'),
              primary: true,
              busy: _busy,
              onPressed: _submit,
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('change-password.cancel'),
              onPressed: _busy ? null : () => _go(_SecView.menu),
            ),
          ],
        );
      case _SecView.regen:
        return OnbPage(
          key: const ValueKey('security.regen'),
          progress: 0.14,
          title: tr(fa, 'تولید کلید اضطراری جدید', 'New recovery key'),
          subtitle: tr(
            fa,
            'برای تولید کلید جدید، رمز فعلی را تأیید کنید.',
            'Confirm the current password to generate a new key.',
          ),
          children: [
            OnbPasswordField(
              key: const Key('regen-key.current'),
              label: tr(fa, 'رمز فعلی', 'Current password'),
              controller: _current,
              actionId: 'regen-key.current',
            ),
            KitNotice(
              tr(
                fa,
                'کلید اضطراری قبلی پس از تولید کلید جدید باطل می‌شود.',
                'The previous recovery key stops working once a new one is generated.',
              ),
            ),
            onbError(_error),
            KitButton(
              tr(fa, 'تولید کلید اضطراری جدید', 'Generate new recovery key'),
              key: const Key('regen-key.submit'),
              primary: true,
              busy: _busy,
              onPressed: _submit,
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('regen-key.cancel'),
              onPressed: _busy ? null : () => _go(_SecView.menu),
            ),
          ],
        );
      case _SecView.menu:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final user = app.currentUser;
    final isProtected = user != null && rs(user, 'protection') == 'password';

    if (_view != _SecView.menu) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _busy) return;
          if (_view == _SecView.key && !_ack) return;
          _go(_SecView.menu);
        },
        child: _subView(context),
      );
    }

    // Reference: pages/on-security.html
    return OnbPage(
      key: const ValueKey('security.menu'),
      progress: 0.14,
      title: tr(fa, 'امنیت و ورود', 'Security & login'),
      subtitle: tr(
        fa,
        'مدیریت محافظت حساب محلی.',
        'Manage local account protection.',
      ),
      children: [
        KitNotice(
          isProtected
              ? tr(
                  fa,
                  'حساب با رمز عبور محافظت می‌شود. قفل برنامه رمزنگاری پایگاه داده نیست.',
                  'The account is password-protected. App lock is not database encryption.',
                )
              : tr(
                  fa,
                  'حساب بدون رمز است. قفل برنامه رمزنگاری پایگاه داده نیست.',
                  'The account has no password. App lock is not database encryption.',
                ),
        ),
        KitButton(
          tr(fa, 'تعریف رمز جدید', 'Set a new password'),
          key: const Key('security.open-set'),
          primary: true,
          onPressed: user != null && !isProtected
              ? () => _go(_SecView.set)
              : null,
        ),
        KitButton(
          tr(fa, 'تغییر رمز', 'Change password'),
          key: const Key('security.open-change'),
          onPressed: isProtected ? () => _go(_SecView.change) : null,
        ),
        KitButton(
          tr(fa, 'حذف رمز', 'Remove password'),
          key: const Key('security.remove-password'),
          onPressed: isProtected ? _openRemove : null,
        ),
        KitButton(
          tr(fa, 'تولید کلید اضطراری جدید', 'Generate new recovery key'),
          key: const Key('security.new-key'),
          onPressed: isProtected ? () => _go(_SecView.regen) : null,
        ),
        KitButton(
          tr(fa, 'قفل برنامه', 'Lock app'),
          key: const Key('security.lock'),
          onPressed: user != null ? _lock : null,
        ),
        KitButton(
          tr(fa, 'بازگشت', 'Back'),
          key: const Key('security.back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ],
    );
  }
}
