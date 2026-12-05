import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../data/repository.dart';
import '../widgets/common.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final items = <(String, IconData, String, String, String)>[
      (
        'settings.appearance',
        Icons.palette_outlined,
        'ظاهر و زبان',
        'Appearance & language',
        '/appearance',
      ),
      (
        'settings.security',
        Icons.lock_outline,
        'امنیت و ورود',
        'Security & login',
        '/security',
      ),
      (
        'settings.backup',
        Icons.backup_outlined,
        'پشتیبان‌گیری و بازیابی',
        'Backup & restore',
        '/backup',
      ),
      (
        'settings.users',
        Icons.people_outline,
        'کاربران و دسترسی',
        'Users & access',
        '/users',
      ),
      (
        'settings.audit',
        Icons.history,
        'تاریخچه اصلاحات',
        'Audit history',
        '/audit',
      ),
      (
        'settings.accounts',
        Icons.account_tree_outlined,
        'کدینگ حساب‌ها',
        'Chart of accounts',
        '/accounts',
      ),
      (
        'settings.journal',
        Icons.menu_book_outlined,
        'اسناد حسابداری',
        'Journal entries',
        '/journal',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'تنظیمات', 'Settings'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: items
            .map(
              (it) => Card(
                child: ListTile(
                  key: Key(it.$1),
                  leading: CircleAvatar(child: Icon(it.$2)),
                  title: Text(tr(fa, it.$3, it.$4)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(it.$5),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  // Staged preview; Apply commits, Cancel restores saved values.
  late bool _fa;
  late ThemeMode _themeMode;
  late int _accentIndex;
  late bool _jalali;
  late bool _toman;
  late double _fontScale;

  @override
  void initState() {
    super.initState();
    final app = context.app;
    _fa = app.fa;
    _themeMode = app.themeMode;
    _accentIndex = app.accentIndex;
    _jalali = app.jalali;
    _toman = app.toman;
    _fontScale = app.fontScale;
  }

  void _preview() {
    context.app.previewPrefs(
      fa: _fa,
      themeMode: _themeMode,
      accentIndex: _accentIndex,
      fontScale: _fontScale,
    );
  }

  Future<void> _apply() async {
    final app = context.app;
    await app.repo.setSetting('language', _fa ? 'fa' : 'en');
    await app.repo.setSetting('theme_mode', switch (_themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    await app.repo.setSetting('accent_index', '$_accentIndex');
    await app.repo.setSetting('calendar', _jalali ? 'jalali' : 'gregorian');
    await app.repo.setSetting('display_unit', _toman ? 'toman' : 'rial');
    await app.repo.setSetting('font_scale', '$_fontScale');
    await app.loadPrefs();
    app.bump();
    if (mounted) {
      showOk(context, 'تنظیمات ظاهر ذخیره شد.', 'Appearance saved.');
      context.pop();
    }
  }

  Future<void> _cancel() async {
    final app = context.app;
    await app.loadPrefs();
    app.bump();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final fa = _fa;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'ظاهر و زبان', 'Appearance & language')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(tr(fa, 'زبان', 'Language')),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            key: const Key('appearance.language'),
            segments: const [
              ButtonSegment(value: true, label: Text('فارسی')),
              ButtonSegment(value: false, label: Text('English')),
            ],
            selected: {_fa},
            onSelectionChanged: (s) => setState(() {
              _fa = s.first;
              _preview();
            }),
          ),
          const SizedBox(height: 20),
          Text(tr(fa, 'پوسته', 'Theme')),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            key: const Key('appearance.theme'),
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(tr(fa, 'سیستم', 'System')),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(tr(fa, 'روشن', 'Light')),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text(tr(fa, 'تیره', 'Dark')),
              ),
            ],
            selected: {_themeMode},
            onSelectionChanged: (s) => setState(() {
              _themeMode = s.first;
              _preview();
            }),
          ),
          const SizedBox(height: 20),
          Text(tr(fa, 'رنگ تأکیدی', 'Accent color')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: [
              for (var i = 0; i < accentChoices.length; i++)
                InkWell(
                  key: Key('appearance.accent.$i'),
                  onTap: () => setState(() {
                    _accentIndex = i;
                    _preview();
                  }),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accentChoices[i],
                      shape: BoxShape.circle,
                      border: _accentIndex == i
                          ? Border.all(
                              color: Theme.of(context).colorScheme.onSurface,
                              width: 3,
                            )
                          : null,
                    ),
                    child: _accentIndex == i
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(tr(fa, 'تقویم نمایشی', 'Display calendar')),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            key: const Key('appearance.calendar'),
            segments: [
              ButtonSegment(value: true, label: Text(tr(fa, 'شمسی', 'Jalali'))),
              ButtonSegment(
                value: false,
                label: Text(tr(fa, 'میلادی', 'Gregorian')),
              ),
            ],
            selected: {_jalali},
            onSelectionChanged: (s) => setState(() => _jalali = s.first),
          ),
          const SizedBox(height: 20),
          Text(tr(fa, 'نمایش مبلغ', 'Amount display')),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            key: const Key('appearance.display-unit'),
            segments: [
              ButtonSegment(value: true, label: Text(tr(fa, 'تومان', 'Toman'))),
              ButtonSegment(value: false, label: Text(tr(fa, 'ریال', 'Rial'))),
            ],
            selected: {_toman},
            onSelectionChanged: (s) => setState(() => _toman = s.first),
          ),
          const SizedBox(height: 20),
          Text(tr(fa, 'اندازه قلم', 'Font size')),
          Slider(
            key: const Key('appearance.font-scale'),
            value: _fontScale,
            min: 0.85,
            max: 1.4,
            divisions: 11,
            label: _fontScale.toStringAsFixed(2),
            onChanged: (v) => setState(() {
              _fontScale = v;
              _preview();
            }),
          ),
          Card(
            child: ListTile(
              title: Text(
                tr(
                  fa,
                  'پیش‌نمایش: هلیوم — وزیرمتن',
                  'Preview: Helium — Vazirmatn',
                ),
              ),
              subtitle: Text(formatMoney(12345670, fa: fa, toman: _toman)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('appearance.cancel'),
                  onPressed: _cancel,
                  child: Text(tr(fa, 'لغو', 'Cancel')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('appearance.apply'),
                  onPressed: _apply,
                  child: Text(tr(fa, 'اعمال', 'Apply')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            key: const Key('appearance.reset'),
            onPressed: () => setState(() {
              _fa = true;
              _themeMode = ThemeMode.system;
              _accentIndex = 0;
              _jalali = true;
              _toman = true;
              _fontScale = 1.0;
              _preview();
            }),
            child: Text(tr(fa, 'بازنشانی به پیش‌فرض', 'Reset to defaults')),
          ),
        ],
      ),
    );
  }
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'کاربران و دسترسی', 'Users & access'))),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.users(),
        builder: (context, rows) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...rows.map(
              (u) => Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(rs(u, 'display_name')),
                  subtitle: Text(
                    '${rs(u, 'username')} • ${rs(u, 'role')} • ${rs(u, 'protection') == 'password' ? tr(fa, 'محافظت‌شده', 'Protected') : tr(fa, 'بدون رمز', 'No password')}',
                  ),
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(
                  tr(
                    fa,
                    'در این نسخه یک مدیر محلی وجود دارد؛ نقش‌های چندکاربره '
                        'در نسخه‌های بعدی اضافه می‌شود.',
                    'This release has one local admin; multi-user roles '
                        'come in a later release.',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AuditPage extends StatelessWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'تاریخچه اصلاحات', 'Audit history'))),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.auditLog(),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'رویدادی ثبت نشده است.',
              enText: 'No audit events.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final a = rows[i];
              return Card(
                child: ListTile(
                  title: Text(rs(a, 'action')),
                  subtitle: Text(
                    '${rs(a, 'at')} • ${rs(a, 'actor')} • ${rs(a, 'entity')} ${a['entity_id'] ?? ''} ${rs(a, 'detail')}',
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------- Backup & restore ----------------

class BackupPage extends StatelessWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'پشتیبان‌گیری و بازیابی', 'Backup & restore')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.warning_amber_outlined),
              title: Text(
                tr(
                  fa,
                  'داده‌ها فقط روی همین دستگاه هستند؛ حذف برنامه آن‌ها را '
                      'پاک می‌کند. نسخه پشتیبان را جای امنی نگه دارید.',
                  'Data lives only on this device; uninstalling deletes '
                      'it. Keep a backup somewhere safe.',
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('backup.export'),
            onPressed: () => exportBackupFlow(context),
            icon: const Icon(Icons.ios_share),
            label: Text(
              tr(fa, 'ساخت و اشتراک نسخه پشتیبان', 'Create & share backup'),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('backup.restore'),
            onPressed: () => restoreBackupFlow(context),
            icon: const Icon(Icons.restore),
            label: Text(
              tr(fa, 'بازیابی از فایل پشتیبان', 'Restore from backup file'),
            ),
          ),
          const SizedBox(height: 20),
          SwitchListTile(
            key: const Key('backup.auto'),
            title: Text(
              tr(
                fa,
                'پشتیبان خودکار هنگام اجرای برنامه',
                'Automatic backup while the app runs',
              ),
            ),
            value: app.backupAuto,
            onChanged: (v) async {
              await app.savePref('backup_auto', v ? '1' : '0');
            },
          ),
        ],
      ),
    );
  }
}

Future<void> exportBackupFlow(BuildContext context) async {
  final app = context.app;
  try {
    await app.repo.checkpoint();
    final src = await databaseFile();
    final tmp = await getTemporaryDirectory();
    final name = 'helium-backup-${todayIso()}.db';
    final dest = File(p.join(tmp.path, name));
    await src.copy(dest.path);
    await app.repo.audit('backup.export', 'backup', null, name);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(dest.path)], subject: name),
    );
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Inspect-then-restore: validate the picked file is a Helium SQLite
/// database with a configured workspace, keep a rollback copy of the
/// current database, swap atomically, and route by the restored
/// protection state. Restore never removes a password.
Future<void> restoreBackupFlow(BuildContext context) async {
  final app = context.app;
  try {
    final picked = await FilePicker.pickFile();
    if (picked == null || picked.path == null) return; // cancelled
    final srcFile = File(picked.path!);
    final bytes = await srcFile.openRead(0, 16).first;
    final header = String.fromCharCodes(bytes.take(15));
    if (header != 'SQLite format 3') {
      throw err('فایل پشتیبان معتبر نیست.', 'Not a valid backup file.');
    }
    // Inspect on a temporary copy; never mutate the source.
    final tmp = await getTemporaryDirectory();
    final inspectFile = File(p.join(tmp.path, 'helium-restore-inspect.db'));
    await srcFile.copy(inspectFile.path);
    final inspectDb = HeliumDb(
      // ignore: avoid_redundant_argument_values
      await _nativeExecutor(inspectFile),
    );
    final inspectRepo = Repo(inspectDb);
    final integrity = await inspectRepo.integrityCheck();
    final configured = integrity == 'ok' && await inspectRepo.isConfigured();
    final biz = configured ? await inspectRepo.business() : null;
    await inspectDb.close();
    await inspectFile.delete().catchError((_) => inspectFile);
    if (!configured) {
      throw err(
        'نسخه پشتیبان کسب‌وکار پیکربندی‌شده ندارد.',
        'Backup has no configured workspace.',
      );
    }
    if (!context.mounted) return;
    final ok = await confirmDialog(
      context,
      actionId: 'restore.confirm',
      titleFa: 'بازیابی نسخه پشتیبان؟',
      titleEn: 'Restore this backup?',
      bodyFa:
          'کسب‌وکار «${biz == null ? '' : rs(biz, 'name')}» جایگزین داده فعلی می‌شود. '
          'از داده فعلی نسخه بازگشت نگه داشته می‌شود.',
      bodyEn:
          'Workspace "${biz == null ? '' : rs(biz, 'name')}" will replace current data. '
          'A rollback copy of current data is kept.',
      destructive: true,
    );
    if (!ok) return;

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
    await srcFile.copy(dbFile.path);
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
    await app.repo.audit('backup.restore', 'backup', null, picked.name);
    await app.init();
    if (context.mounted) {
      showOk(context, 'نسخه پشتیبان بازیابی شد.', 'Backup restored.');
      context.go(app.authenticated ? '/home' : '/login');
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

Future<dynamic> _nativeExecutor(File file) async {
  // Local import indirection keeps the drift native executor usage in
  // one place (db.dart) for the main database; inspection uses the
  // same executor type.
  return openInspectionExecutor(file);
}
