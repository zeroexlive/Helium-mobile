import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';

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
        setState(
          () => _error = tr(
            context.fa,
            'نام کاربری یا رمز عبور صحیح نیست.',
            'Incorrect username or password.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            const BrandHeader(),
            const SizedBox(height: 20),
            Text(
              app.business == null
                  ? tr(fa, 'به هلیوم خوش آمدید', 'Welcome to Helium')
                  : rs(app.business!, 'name'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 28),
            if (_error.isNotEmpty)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(_error),
                ),
              ),
            TextFieldX(
              key: const Key('login.username'),
              controller: _username,
              labelFa: 'نام کاربری',
              labelEn: 'Username',
              textDirection: TextDirection.ltr,
            ),
            PasswordField(
              key: const Key('login.password'),
              controller: _password,
              labelFa: 'رمز عبور',
              labelEn: 'Password',
              actionId: 'login.password',
            ),
            CheckboxListTile(
              key: const Key('login.remember'),
              title: Text(
                tr(fa, 'نام کاربری را به خاطر بسپار', 'Remember username'),
              ),
              value: _remember,
              onChanged: (v) => setState(() => _remember = v ?? true),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('login.submit'),
              onPressed: _busy ? null : _submit,
              child: Text(tr(fa, 'ورود', 'Log in')),
            ),
            const SizedBox(height: 12),
            TextButton(
              key: const Key('login.remove'),
              onPressed: () => context.push('/remove-password'),
              child: Text(
                tr(
                  fa,
                  'حذف رمز عبور با کلید اضطراری',
                  'Remove password with recovery key',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AccountSelectPage extends StatelessWidget {
  const AccountSelectPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'انتخاب حساب محلی', 'Select local account')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: app.allUsers
            .map(
              (u) => Card(
                child: ListTile(
                  key: Key('no-password.select.${ri(u, 'id')}'),
                  leading: const CircleAvatar(child: KitIcon('user')),
                  title: Text(rs(u, 'display_name')),
                  subtitle: Text(rs(u, 'username')),
                  onTap: () {
                    app.signIn(u);
                    context.go('/home');
                  },
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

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
  bool _useRecovery = true;
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _secret.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = context.app;
    final ok = await confirmDialog(
      context,
      actionId: 'confirm-remove',
      titleFa: 'تأیید حذف محافظت',
      titleEn: 'Confirm removing protection',
      bodyFa: 'رمز عبور حذف می‌شود، نه اطلاعات حسابداری.',
      bodyEn: 'The password is removed, not your accounting data.',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await app.repo.removePassword(_username.text, _secret.text, _useRecovery);
      _secret.clear();
      await app.init();
      if (mounted) {
        showOk(context, 'رمز عبور حذف شد.', 'Password removed.');
        context.go(app.authenticated ? '/home' : '/login');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'حذف رمز عبور', 'Remove password'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextFieldX(
            key: const Key('remove-password.username'),
            controller: _username,
            labelFa: 'نام کاربری',
            labelEn: 'Username',
            textDirection: TextDirection.ltr,
          ),
          SegmentedButton<bool>(
            key: const Key('remove-password.method'),
            segments: [
              ButtonSegment(
                value: true,
                label: Text(tr(fa, 'کلید اضطراری', 'Recovery key')),
              ),
              ButtonSegment(
                value: false,
                label: Text(tr(fa, 'رمز فعلی', 'Current password')),
              ),
            ],
            selected: {_useRecovery},
            onSelectionChanged: (s) => setState(() {
              _useRecovery = s.first;
              _secret.clear();
            }),
          ),
          const SizedBox(height: 16),
          PasswordField(
            key: const Key('remove-password.secret'),
            controller: _secret,
            labelFa: _useRecovery ? 'کلید اضطراری' : 'رمز فعلی',
            labelEn: _useRecovery ? 'Recovery key' : 'Current password',
            actionId: 'remove-password.secret',
          ),
          FilledButton(
            key: const Key('remove-password.submit'),
            onPressed: _busy ? null : _submit,
            child: Text(tr(fa, 'حذف رمز عبور', 'Remove password')),
          ),
        ],
      ),
    );
  }
}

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

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _next2.dispose();
    super.dispose();
  }

  Future<void> _showRecoveryKey(String key) async {
    final fa = context.fa;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(tr(fa, 'کلید اضطراری جدید', 'New recovery key')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(
                fa,
                'این کلید فقط یک بار نشان داده می‌شود.',
                'This key is shown only once.',
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              key,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('security.recovery.copy'),
            onPressed: () => Clipboard.setData(ClipboardData(text: key)),
            child: Text(tr(fa, 'کپی', 'Copy')),
          ),
          FilledButton(
            key: const Key('security.recovery.ack'),
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(fa, 'ذخیره کردم', 'I saved it')),
          ),
        ],
      ),
    );
  }

  Future<void> _submit(bool isProtected) async {
    final app = context.app;
    final user = app.currentUser;
    if (user == null) return;
    if (_next.text != _next2.text) {
      showError(
        context,
        tr(context.fa, 'رمزها یکسان نیستند.', 'Passwords do not match.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final key = isProtected
          ? await app.repo.changePassword(
              ri(user, 'id'),
              _current.text,
              _next.text,
            )
          : await app.repo.setPassword(ri(user, 'id'), _next.text);
      _current.clear();
      _next.clear();
      _next2.clear();
      await app.init();
      // init() routes protected workspaces to login; restore session
      // for the user who just proved ownership in this session.
      final fresh = app.allUsers
          .where((u) => ri(u, 'id') == ri(user, 'id'))
          .firstOrNull;
      if (fresh != null) app.signIn(fresh);
      if (mounted) await _showRecoveryKey(key);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final user = app.currentUser;
    final isProtected = user != null && rs(user, 'protection') == 'password';
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'امنیت و ورود', 'Security & login'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: KitIcon(isProtected ? 'lock' : 'shield'),
              title: Text(
                isProtected
                    ? tr(
                        fa,
                        'حساب با رمز عبور محافظت می‌شود',
                        'Account is password-protected',
                      )
                    : tr(fa, 'حساب بدون رمز است', 'Account has no password'),
              ),
              subtitle: Text(
                tr(
                  fa,
                  'قفل برنامه رمزنگاری پایگاه داده نیست؛ داده‌ها در '
                      'فضای خصوصی برنامه روی دستگاه نگهداری می‌شوند.',
                  'App lock is not database encryption; data stays in '
                      'the app-private storage on this device.',
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (isProtected)
            PasswordField(
              key: const Key('change-password.current'),
              controller: _current,
              labelFa: 'رمز فعلی',
              labelEn: 'Current password',
              actionId: 'change-password.current',
            ),
          PasswordField(
            key: const Key('set-password.next'),
            controller: _next,
            labelFa: 'رمز جدید (۱۲ تا ۱۲۸ نویسه)',
            labelEn: 'New password (12–128 characters)',
            actionId: 'set-password.next',
          ),
          PasswordField(
            key: const Key('set-password.confirm'),
            controller: _next2,
            labelFa: 'تکرار رمز جدید',
            labelEn: 'Repeat new password',
            actionId: 'set-password.confirm',
          ),
          FilledButton(
            key: const Key('security.set-password'),
            onPressed: _busy ? null : () => _submit(isProtected),
            child: Text(
              isProtected
                  ? tr(fa, 'تغییر رمز عبور', 'Change password')
                  : tr(fa, 'تعریف رمز عبور', 'Set password'),
            ),
          ),
          if (isProtected) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('security.remove-password'),
              onPressed: () => context.push('/remove-password'),
              child: Text(tr(fa, 'حذف رمز عبور', 'Remove password')),
            ),
          ],
        ],
      ),
    );
  }
}
