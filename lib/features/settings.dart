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
import '../widgets/kit_assets.dart';
import '../widgets/kit_ui.dart';
import 'documents.dart' show DocumentsNavBar;

// Reference: pages/settings.html, fiscal.html, appearance.html, users.html,
// audit.html, backup.html.

// ---------------- shared helpers ----------------

/// Bottom-sheet picker used by the «فیلتر» / «مرتب‌سازی» chips.
Future<T?> _chooseSheet<T>(
  BuildContext context,
  String title,
  List<(T, String)> options,
  T? current,
) {
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          KitH2(title),
          const SizedBox(height: 8),
          for (final (v, l) in options)
            ListTile(
              title: Text(l),
              trailing: v == current ? const KitIcon('check', size: 20) : null,
              onTap: () => Navigator.of(c).pop(v),
            ),
        ],
      ),
    ),
  );
}

String _digits(String s, bool fa) => fa ? toFaDigits(s) : s;

/// `YYYY-MM-DD HH:MM:SS` (SQLite UTC) -> local date + time for display.
String _stamp(String at, {required bool fa, required bool jalali}) {
  final parsed = DateTime.tryParse('${at.replaceFirst(' ', 'T')}Z');
  if (parsed == null) return at;
  final d = parsed.toLocal();
  final iso =
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final hm =
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  return '${formatDate(iso, fa: fa, jalali: jalali)} ${_digits(hm, fa)}';
}

String _isoOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String? _jalaliToIso(int jy, int jm, int jd) {
  if (jm < 1 || jm > 12 || jd < 1 || jd > 31) return null;
  var d = DateTime.utc(jy + 621, 3, 1);
  for (var i = 0; i < 400; i++) {
    final g = gregorianToJalali(d.year, d.month, d.day);
    if (g.y == jy && g.m == jm && g.d == jd) return _isoOf(d);
    d = d.add(const Duration(days: 1));
  }
  return null;
}

/// Accepts Jalali (۱۴۰۵/۰۱/۰۱) or Gregorian (2026-03-21) input, Persian or
/// Latin digits; returns an ISO date or null when invalid.
String? _parseDateInput(String input) {
  final n = normalizeDigits(input);
  final parts = n.split(RegExp(r'[/\-.]'));
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (y < 1700) return _jalaliToIso(y, m, d);
  final iso =
      '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  return isValidIsoDate(iso) ? iso : null;
}

// ---------------- Settings hub ----------------

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final items = <(String, String, String, String, String, VoidCallback)>[
      (
        'settings.fiscal',
        'دوره مالی و افتتاحیه',
        'Fiscal period & opening',
        'مدیریت سال مالی، مانده اولیه و قفل دوره',
        'Fiscal year, opening balances and period lock',
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const FiscalPage())),
      ),
      (
        'settings.backup',
        'پشتیبان‌گیری و بازیابی',
        'Backup & restore',
        'حفاظت از داده‌های محلی',
        'Protect local data',
        () => context.push('/backup'),
      ),
      (
        'settings.audit',
        'تاریخچه اصلاحات',
        'Audit history',
        'ردیابی نسخه‌ها و عملیات کاربران',
        'Track revisions and user actions',
        () => context.push('/audit'),
      ),
      (
        'settings.users',
        'کاربران و دسترسی',
        'Users & access',
        'مدیریت نقش‌ها و مجوزهای محلی',
        'Manage local roles and permissions',
        () => context.push('/users'),
      ),
      (
        'settings.appearance',
        'ظاهر برنامه',
        'Appearance',
        'شخصی‌سازی محیط هلیوم',
        'Personalise Helium',
        () => context.push('/appearance'),
      ),
      (
        'settings.security',
        'امنیت و ورود',
        'Security & login',
        'مدیریت محافظت حساب محلی.',
        'Manage local account protection.',
        () => context.push('/security'),
      ),
    ];
    return KitPage(
      title: tr(fa, 'تنظیمات', 'Settings'),
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSection(
          title: tr(fa, 'همه بخش‌ها', 'All sections'),
          children: [
            for (final it in items)
              KitRecord(
                key: Key(it.$1),
                title: tr(fa, it.$2, it.$3),
                subtitle: tr(fa, it.$4, it.$5),
                onTap: it.$6,
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------- Fiscal period ----------------

class FiscalPage extends StatefulWidget {
  const FiscalPage({super.key});

  @override
  State<FiscalPage> createState() => _FiscalPageState();
}

class _FiscalPageState extends State<FiscalPage> {
  final _name = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _note = TextEditingController();
  DbRow? _period;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _start.dispose();
    _end.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.app;
    final fa = app.fa;
    final jalali = app.jalali;
    try {
      final period = await app.repo.one(
        'SELECT * FROM fiscal_periods ORDER BY id DESC LIMIT 1',
      );
      final biz = await app.repo.business();
      final settings = await app.repo.settings();
      final start = period != null
          ? rs(period, 'start_date')
          : (biz == null ? '' : rs(biz, 'fiscal_start'));
      final end = period != null
          ? rs(period, 'end_date')
          : (biz == null ? '' : rs(biz, 'fiscal_end'));
      var name = period == null ? '' : rs(period, 'name');
      if (name.isEmpty && start.length >= 10) {
        final y = int.tryParse(start.substring(0, 4));
        final m = int.tryParse(start.substring(5, 7));
        final d = int.tryParse(start.substring(8, 10));
        if (y != null && m != null && d != null) {
          name = _digits('${jalali ? gregorianToJalali(y, m, d).y : y}', fa);
        }
      }
      if (!mounted) return;
      setState(() {
        _period = period;
        _name.text = name;
        _start.text = start.isEmpty
            ? ''
            : formatDate(start, fa: fa, jalali: jalali);
        _end.text = end.isEmpty ? '' : formatDate(end, fa: fa, jalali: jalali);
        _note.text = settings['fiscal_note'] ?? '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showError(context, e);
    }
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = app.fa;
    final start = _parseDateInput(_start.text);
    final end = _parseDateInput(_end.text);
    if (start == null || end == null) {
      setState(
        () => _error = tr(
          fa,
          'تاریخ شروع یا پایان معتبر نیست (مثلاً ۱۴۰۵/۰۱/۰۱).',
          'Invalid start or end date (e.g. 2026-03-21).',
        ),
      );
      return;
    }
    if (end.compareTo(start) < 0) {
      setState(
        () => _error = tr(
          fa,
          'تاریخ پایان باید بعد از تاریخ شروع باشد.',
          'End date must be after the start date.',
        ),
      );
      return;
    }
    final name = _name.text.trim();
    final note = _note.text.trim();
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final repo = app.repo;
      var periodId = _period == null ? null : ri(_period!, 'id');
      await repo.db.transaction(() async {
        if (periodId == null) {
          periodId = await repo.insert(
            'INSERT INTO fiscal_periods(name, start_date, end_date) '
            'VALUES(?,?,?)',
            [name, start, end],
          );
        } else {
          await repo.update(
            'UPDATE fiscal_periods SET name=?, start_date=?, end_date=? '
            'WHERE id=?',
            [name, start, end, periodId],
          );
        }
        await repo.update(
          'UPDATE businesses SET fiscal_start=?, fiscal_end=? '
          'WHERE id=(SELECT id FROM businesses ORDER BY id LIMIT 1)',
          [start, end],
        );
        await repo.setSetting('fiscal_note', note);
        await repo.audit(
          'fiscal.update',
          'fiscal_period',
          periodId,
          '$name $start..$end',
        );
      });
      app.business = await repo.business();
      app.bump();
      if (!mounted) return;
      showOk(context, 'دوره مالی ذخیره شد.', 'Fiscal period saved.');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPage(
      title: tr(fa, 'دوره مالی و افتتاحیه', 'Fiscal period & opening'),
      bottomNav: const DocumentsNavBar(),
      children: _loading
          ? const [
              Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات اصلی', 'Main information'),
                children: [
                  KitField(
                    fieldKey: const Key('fiscal-settings.name'),
                    label: tr(fa, 'نام دوره', 'Period name'),
                    controller: _name,
                  ),
                  KitField(
                    fieldKey: const Key('fiscal-settings.start'),
                    label: tr(fa, 'شروع', 'Start'),
                    hint: context.app.jalali ? '۱۴۰۵/۰۱/۰۱' : 'YYYY-MM-DD',
                    controller: _start,
                    keyboardType: TextInputType.datetime,
                  ),
                  KitField(
                    fieldKey: const Key('fiscal-settings.end'),
                    label: tr(fa, 'پایان', 'End'),
                    hint: context.app.jalali ? '۱۴۰۵/۱۲/۲۹' : 'YYYY-MM-DD',
                    controller: _end,
                    keyboardType: TextInputType.datetime,
                  ),
                  KitField(
                    fieldKey: const Key('fiscal-settings.note'),
                    label: tr(fa, 'یادداشت', 'Note'),
                    controller: _note,
                  ),
                ],
              ),
              if (_period != null && ri(_period!, 'closed') != 0)
                KitNotice(
                  tr(
                    fa,
                    'این دوره بسته شده است؛ تغییر تاریخ‌ها فقط بازه نمایشی را '
                        'اصلاح می‌کند.',
                    'This period is closed; changing dates only adjusts the '
                        'reporting range.',
                  ),
                  warning: true,
                ),
              if (_error != null) KitNotice(_error!, warning: true),
              KitButton(
                tr(fa, 'ذخیره', 'Save'),
                key: const Key('fiscal-settings.save'),
                primary: true,
                busy: _busy,
                onPressed: _busy ? null : _save,
              ),
            ],
    );
  }
}

// ---------------- Appearance ----------------

class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  // Staged preview; Apply commits, Cancel / back restores saved values.
  late bool _fa;
  late ThemeMode _themeMode;
  late int _accentIndex;
  late bool _jalali;
  late bool _toman;
  late double _fontScale;
  late final TextEditingController _fontSize;
  int _gen = 0; // bumps to reset the selects after «بازنشانی»
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final app = context.app;
    _fa = app.fa;
    _themeMode = app.themeMode;
    _accentIndex = app.accentIndex % accentChoices.length;
    _jalali = app.jalali;
    _toman = app.toman;
    _fontScale = app.fontScale;
    _fontSize = TextEditingController(text: _fontSizeText());
  }

  @override
  void dispose() {
    _fontSize.dispose();
    super.dispose();
  }

  String _fontSizeText() => _digits('${(_fontScale * 14).round()}', _fa);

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
    _done = true;
    if (mounted) {
      showOk(context, 'تنظیمات ظاهر ذخیره شد.', 'Appearance saved.');
      context.pop();
    }
  }

  Future<void> _cancel() async {
    final app = context.app;
    _done = true;
    await app.loadPrefs();
    app.bump();
    if (mounted) context.pop();
  }

  void _reset() => setState(() {
    _fa = true;
    _themeMode = ThemeMode.system;
    _accentIndex = 0;
    _jalali = true;
    _toman = true;
    _fontScale = 1.0;
    _fontSize.text = _fontSizeText();
    _gen++;
    _preview();
  });

  @override
  Widget build(BuildContext context) {
    final fa = _fa;
    final app = context.app;
    const accentNames = <(String, String)>[
      ('سبز هلیوم', 'Helium green'),
      ('سبز دریایی', 'Teal'),
      ('آبی', 'Blue'),
      ('بنفش', 'Purple'),
      ('کهربایی', 'Amber'),
    ];
    final previewValue = _toman ? 2500000 : 25000000;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_done) {
          // Leaving without «اعمال تنظیمات» discards the preview.
          app.loadPrefs().then((_) => app.bump());
        }
      },
      child: KitPage(
        title: tr(fa, 'ظاهر برنامه', 'Appearance'),
        onBack: _cancel,
        bottomNav: const DocumentsNavBar(),
        children: [
          KitSection(
            title: tr(fa, 'پوسته', 'Theme'),
            children: [
              KitSelect<ThemeMode>(
                key: ValueKey('theme$_gen'),
                fieldKey: const Key('appearance.theme'),
                label: tr(fa, 'تم', 'Theme'),
                value: _themeMode,
                items: [
                  (ThemeMode.light, tr(fa, 'روشن', 'Light')),
                  (ThemeMode.dark, tr(fa, 'تاریک', 'Dark')),
                  (ThemeMode.system, tr(fa, 'سیستم', 'System')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _themeMode = v);
                  _preview();
                },
              ),
              KitLabel(
                tr(fa, 'رنگ اصلی', 'Primary color'),
                child: DropdownButtonFormField<int>(
                  key: ValueKey('accent$_gen'),
                  initialValue: _accentIndex,
                  isExpanded: true,
                  borderRadius: BorderRadius.circular(15),
                  decoration: kitInputDecoration(context),
                  items: [
                    for (var i = 0; i < accentChoices.length; i++)
                      DropdownMenuItem<int>(
                        key: Key('appearance.accent.$i'),
                        value: i,
                        child: Row(
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: accentChoices[i],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              i < accentNames.length
                                  ? tr(fa, accentNames[i].$1, accentNames[i].$2)
                                  : '${i + 1}',
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _accentIndex = v);
                    _preview();
                  },
                ),
              ),
              KitField(
                fieldKey: const Key('appearance.font-scale'),
                label: tr(fa, 'اندازه فونت', 'Font size'),
                controller: _fontSize,
                keyboardType: TextInputType.number,
                onChanged: (s) {
                  final v = int.tryParse(normalizeDigits(s));
                  if (v == null) return;
                  final clamped = v.clamp(10, 20);
                  setState(() => _fontScale = clamped / 14);
                  _preview();
                },
              ),
              KitSelect<bool>(
                key: ValueKey('lang$_gen'),
                fieldKey: const Key('appearance.language'),
                label: tr(fa, 'زبان', 'Language'),
                value: _fa,
                items: const [(true, 'فارسی'), (false, 'English')],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _fa = v;
                    _fontSize.text = _fontSizeText();
                  });
                  _preview();
                },
              ),
              KitSelect<bool>(
                key: ValueKey('cal$_gen'),
                fieldKey: const Key('appearance.calendar'),
                label: tr(fa, 'تقویم', 'Calendar'),
                value: _jalali,
                items: [
                  (true, tr(fa, 'شمسی', 'Jalali')),
                  (false, tr(fa, 'میلادی', 'Gregorian')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _jalali = v);
                },
              ),
              KitSelect<bool>(
                key: ValueKey('unit$_gen'),
                fieldKey: const Key('appearance.display-unit'),
                label: tr(fa, 'واحد نمایش مبلغ', 'Amount unit'),
                value: _toman,
                items: [
                  (true, tr(fa, 'تومان', 'Toman')),
                  (false, tr(fa, 'ریال', 'Rial')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _toman = v);
                },
              ),
            ],
          ),
          KitSection(
            title: tr(fa, 'پیش‌نمایش', 'Preview'),
            children: [
              KitMetrics([
                KitMetric(
                  tr(fa, 'فروش', 'Sales'),
                  _digits(groupThousands(previewValue), fa),
                  _toman ? tr(fa, 'تومان', 'Toman') : tr(fa, 'ریال', 'IRR'),
                ),
              ]),
            ],
          ),
          KitButton(
            tr(fa, 'اعمال تنظیمات', 'Apply settings'),
            key: const Key('appearance.apply'),
            primary: true,
            onPressed: _apply,
          ),
          KitPair(
            KitButton(
              tr(fa, 'بازنشانی به پیش‌فرض', 'Reset to defaults'),
              key: const Key('appearance.reset'),
              onPressed: _reset,
            ),
            KitButton(
              tr(fa, 'لغو', 'Cancel'),
              key: const Key('appearance.cancel'),
              onPressed: _cancel,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- Users ----------------

String _roleLabel(String role, bool fa) => switch (role) {
  'owner' => tr(fa, 'مالک', 'Owner'),
  'admin' => tr(fa, 'مدیر', 'Admin'),
  'sales' || 'seller' => tr(fa, 'فروش', 'Sales'),
  'accountant' => tr(fa, 'حسابدار', 'Accountant'),
  _ => role,
};

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final _search = TextEditingController();
  String? _filter; // 'password' | 'none'
  String _sort = 'id';
  Future<List<DbRow>>? _future;
  int _rev = -1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final fa = context.fa;
    if (_future == null || _rev != app.dataRevision) {
      _rev = app.dataRevision;
      _future = app.repo.users();
    }
    return KitPage(
      title: tr(fa, 'کاربران و دسترسی', 'Users & access'),
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSearch(
          fieldKey: const Key('users.search'),
          hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        KitChips([
          KitChip(
            tr(fa, 'همه', 'All'),
            selected: _filter == null && _sort == 'id',
            onTap: () => setState(() {
              _filter = null;
              _sort = 'id';
              _search.clear();
            }),
          ),
          KitChip(
            tr(fa, 'فیلتر', 'Filter'),
            selected: _filter != null,
            onTap: () async {
              final v = await _chooseSheet<String>(
                context,
                tr(fa, 'فیلتر', 'Filter'),
                [
                  ('', tr(fa, 'همه', 'All')),
                  ('password', tr(fa, 'دارای رمز عبور', 'Password protected')),
                  ('none', tr(fa, 'بدون رمز عبور', 'No password')),
                ],
                _filter ?? '',
              );
              if (v != null) setState(() => _filter = v.isEmpty ? null : v);
            },
          ),
          KitChip(
            tr(fa, 'مرتب‌سازی', 'Sort'),
            selected: _sort != 'id',
            onTap: () async {
              final v = await _chooseSheet<String>(
                context,
                tr(fa, 'مرتب‌سازی', 'Sort'),
                [
                  ('id', tr(fa, 'ترتیب ایجاد', 'Creation order')),
                  ('name', tr(fa, 'نام', 'Name')),
                ],
                _sort,
              );
              if (v != null) setState(() => _sort = v);
            },
          ),
        ]),
        FutureBuilder<List<DbRow>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return EmptyState(
                faText: 'خطا: ${snap.error}',
                enText: 'Error: ${snap.error}',
              );
            }
            final q = normalizeForSearch(_search.text);
            final rows = (snap.data ?? const <DbRow>[]).where((u) {
              if (_filter != null && rs(u, 'protection') != _filter) {
                return false;
              }
              if (q.isEmpty) return true;
              return normalizeForSearch(
                '${rs(u, 'display_name')} ${rs(u, 'username')} '
                '${_roleLabel(rs(u, 'role'), fa)}',
              ).contains(q);
            }).toList();
            if (_sort == 'name') {
              rows.sort(
                (a, b) =>
                    rs(a, 'display_name').compareTo(rs(b, 'display_name')),
              );
            }
            if (rows.isEmpty) {
              return const EmptyState(
                faText: 'کاربری یافت نشد.',
                enText: 'No users found.',
              );
            }
            return Column(children: [for (final u in rows) _userCard(u, fa)]);
          },
        ),
      ],
    );
  }

  Widget _userCard(DbRow u, bool fa) {
    final name = rs(u, 'display_name').isEmpty
        ? rs(u, 'username')
        : rs(u, 'display_name');
    final role = _roleLabel(rs(u, 'role'), fa);
    final active = ri(u, 'active') != 0;
    final status = active
        ? tr(fa, 'فعال', 'Active')
        : tr(fa, 'غیرفعال', 'Inactive');
    final protection = rs(u, 'protection') == 'password'
        ? tr(fa, 'دارای رمز عبور', 'Password protected')
        : tr(fa, 'بدون رمز عبور', 'No password');
    return KitSection(
      key: Key('users.row.${ri(u, 'id')}'),
      children: [
        KitRecord(
          title: name,
          subtitle: '$role · $status',
          status: status,
          showChevron: false,
        ),
        KitKV(tr(fa, 'نام', 'Name'), name),
        KitKV(tr(fa, 'نقش', 'Role'), role),
        KitKV(tr(fa, 'وضعیت', 'Status'), '$status · $protection'),
      ],
    );
  }
}

// ---------------- Audit ----------------

String _auditActionLabel(String action, bool fa) {
  const labels = <String, (String, String)>{
    'document.post': ('ثبت قطعی', 'Posted'),
    'document.draft': ('ذخیره پیش‌نویس', 'Draft saved'),
    'document.delete_draft': ('حذف پیش‌نویس', 'Draft deleted'),
    'document.void': ('ابطال سند', 'Voided'),
    'payment.delete': ('حذف دریافت/پرداخت', 'Payment deleted'),
    'cheque.create': ('ثبت چک', 'Cheque recorded'),
    'stock.count': ('شمارش انبار', 'Stock count'),
    'stock.transfer': ('انتقال کالا', 'Stock transfer'),
    'journal.manual': ('سند دستی', 'Manual journal'),
    'setup.create': ('ایجاد کسب‌وکار', 'Workspace created'),
    'auth.login': ('ورود', 'Sign-in'),
    'auth.set_password': ('تعریف یا تغییر رمز', 'Password set'),
    'auth.remove_password': ('حذف رمز عبور', 'Password removed'),
    'contact.create': ('ایجاد شخص', 'Contact created'),
    'contact.update': ('ویرایش شخص', 'Contact updated'),
    'contact.archive': ('بایگانی شخص', 'Contact archived'),
    'contact.restore': ('بازگردانی شخص', 'Contact restored'),
    'product.create': ('ایجاد کالا', 'Product created'),
    'product.update': ('ویرایش کالا', 'Product updated'),
    'product.archive': ('بایگانی کالا', 'Product archived'),
    'product.restore': ('بازگردانی کالا', 'Product restored'),
    'warehouse.create': ('ایجاد انبار', 'Warehouse created'),
    'warehouse.update': ('ویرایش انبار', 'Warehouse updated'),
    'warehouse.archive': ('بایگانی انبار', 'Warehouse archived'),
    'warehouse.restore': ('بازگردانی انبار', 'Warehouse restored'),
    'cash.create': ('ایجاد صندوق/حساب', 'Cash account created'),
    'cash.update': ('ویرایش صندوق/حساب', 'Cash account updated'),
    'backup.export': ('تهیه نسخه پشتیبان', 'Backup exported'),
    'backup.restore': ('بازیابی نسخه پشتیبان', 'Backup restored'),
    'fiscal.update': ('ویرایش دوره مالی', 'Fiscal period updated'),
  };
  final l = labels[action];
  return l == null ? action : tr(fa, l.$1, l.$2);
}

String _entityLabel(String entity, bool fa) => switch (entity) {
  'document' => tr(fa, 'سند', 'Document'),
  'payment' => tr(fa, 'پرداخت', 'Payment'),
  'cheque' => tr(fa, 'چک', 'Cheque'),
  'warehouse' => tr(fa, 'انبار', 'Warehouse'),
  'product' => tr(fa, 'کالا', 'Product'),
  'journal' => tr(fa, 'سند حسابداری', 'Journal'),
  'business' => tr(fa, 'کسب‌وکار', 'Business'),
  'user' => tr(fa, 'کاربر', 'User'),
  'contact' => tr(fa, 'شخص', 'Contact'),
  'cash_account' => tr(fa, 'صندوق', 'Cash account'),
  'backup' => tr(fa, 'پشتیبان', 'Backup'),
  'fiscal_period' => tr(fa, 'دوره مالی', 'Fiscal period'),
  _ => entity,
};

class AuditPage extends StatefulWidget {
  const AuditPage({super.key});

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  final _search = TextEditingController();
  String? _entity;
  bool _newestFirst = true;
  Future<List<DbRow>>? _future;
  int _rev = -1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<DbRow>> _load(Repo repo) => repo.q(
    'SELECT a.*, d.number AS doc_number FROM audit_logs a '
    "LEFT JOIN documents d ON a.entity='document' AND d.id=a.entity_id "
    'ORDER BY a.id DESC LIMIT 500',
  );

  String _docRef(DbRow a, bool fa) {
    final number = rs(a, 'doc_number');
    if (number.isNotEmpty) return number;
    final id = a['entity_id'];
    final label = _entityLabel(rs(a, 'entity'), fa);
    return id == null ? label : '$label ${_digits('#$id', fa)}';
  }

  String? _routeOf(DbRow a) {
    final id = a['entity_id'];
    if (id == null) return null;
    return switch (rs(a, 'entity')) {
      'document' => '/document/$id',
      'journal' => '/journal/$id',
      'contact' => '/contact/$id',
      'product' => '/product-edit/$id',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final fa = context.fa;
    if (_future == null || _rev != app.dataRevision) {
      _rev = app.dataRevision;
      _future = _load(app.repo);
    }
    return KitPage(
      title: tr(fa, 'تاریخچه اصلاحات', 'Audit history'),
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSearch(
          fieldKey: const Key('audit.search'),
          hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        FutureBuilder<List<DbRow>>(
          future: _future,
          builder: (context, snap) {
            final all = snap.data ?? const <DbRow>[];
            final entities = {for (final a in all) rs(a, 'entity')}..remove('');
            final chips = KitChips([
              KitChip(
                tr(fa, 'همه', 'All'),
                selected: _entity == null && _newestFirst,
                onTap: () => setState(() {
                  _entity = null;
                  _newestFirst = true;
                  _search.clear();
                }),
              ),
              KitChip(
                tr(fa, 'فیلتر', 'Filter'),
                selected: _entity != null,
                onTap: () async {
                  final v = await _chooseSheet<String>(
                    context,
                    tr(fa, 'فیلتر', 'Filter'),
                    [
                      ('', tr(fa, 'همه', 'All')),
                      for (final e in entities) (e, _entityLabel(e, fa)),
                    ],
                    _entity ?? '',
                  );
                  if (v != null) {
                    setState(() => _entity = v.isEmpty ? null : v);
                  }
                },
              ),
              KitChip(
                tr(fa, 'مرتب‌سازی', 'Sort'),
                selected: !_newestFirst,
                onTap: () async {
                  final v = await _chooseSheet<bool>(
                    context,
                    tr(fa, 'مرتب‌سازی', 'Sort'),
                    [
                      (true, tr(fa, 'جدیدترین', 'Newest first')),
                      (false, tr(fa, 'قدیمی‌ترین', 'Oldest first')),
                    ],
                    _newestFirst,
                  );
                  if (v != null) setState(() => _newestFirst = v);
                },
              ),
            ]);
            if (snap.connectionState != ConnectionState.done) {
              return Column(
                children: [
                  chips,
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              );
            }
            if (snap.hasError) {
              return Column(
                children: [
                  chips,
                  EmptyState(
                    faText: 'خطا: ${snap.error}',
                    enText: 'Error: ${snap.error}',
                  ),
                ],
              );
            }
            final q = normalizeForSearch(_search.text);
            var rows = all.where((a) {
              if (_entity != null && rs(a, 'entity') != _entity) return false;
              if (q.isEmpty) return true;
              return normalizeForSearch(
                '${rs(a, 'actor')} ${rs(a, 'action')} '
                '${_auditActionLabel(rs(a, 'action'), fa)} '
                '${_docRef(a, fa)} ${rs(a, 'detail')}',
              ).contains(q);
            }).toList();
            if (!_newestFirst) rows = rows.reversed.toList();
            return Column(
              children: [
                chips,
                if (rows.isEmpty)
                  const EmptyState(
                    faText: 'رویدادی ثبت نشده است.',
                    enText: 'No audit events.',
                  )
                else
                  for (final a in rows) _auditCard(a, fa, app.jalali),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _auditCard(DbRow a, bool fa, bool jalali) {
    final time = _stamp(rs(a, 'at'), fa: fa, jalali: jalali);
    final actor = rs(a, 'actor').isEmpty ? '—' : rs(a, 'actor');
    final doc = _docRef(a, fa);
    final action = _auditActionLabel(rs(a, 'action'), fa);
    final detail = rs(a, 'detail');
    final route = _routeOf(a);
    return KitSection(
      key: Key('audit.row.${ri(a, 'id')}'),
      children: [
        KitRecord(
          title: time,
          subtitle: '$actor · $doc',
          status: detail.isEmpty ? action : detail,
          showChevron: route != null,
          onTap: route == null ? null : () => context.push(route),
        ),
        KitKV(tr(fa, 'زمان', 'Time'), time),
        KitKV(tr(fa, 'کاربر', 'User'), actor),
        KitKV(tr(fa, 'سند', 'Document'), doc),
        KitKV(tr(fa, 'عملیات', 'Action'), action),
        KitKV(tr(fa, 'دلیل', 'Reason'), detail.isEmpty ? '—' : detail),
      ],
    );
  }
}

// ---------------- Backup & restore ----------------

class _BackupFile {
  _BackupFile(this.file, this.name, this.modified, this.size, this.healthy);
  final File file;
  final String name;
  final DateTime modified;
  final int size;
  final bool healthy;
}

Future<List<_BackupFile>> _listBackups() async {
  final dir = await getTemporaryDirectory();
  final out = <_BackupFile>[];
  if (!await dir.exists()) return out;
  await for (final e in dir.list(followLinks: false)) {
    if (e is! File) continue;
    final name = p.basename(e.path);
    if (!name.startsWith('helium-backup-') || !name.endsWith('.db')) continue;
    try {
      final stat = await e.stat();
      var healthy = false;
      if (stat.size >= 16) {
        final bytes = await e.openRead(0, 16).first;
        healthy = String.fromCharCodes(bytes.take(15)) == 'SQLite format 3';
      }
      out.add(_BackupFile(e, name, stat.modified, stat.size, healthy));
    } catch (_) {
      // Unreadable entry: skip.
    }
  }
  out.sort((a, b) => b.modified.compareTo(a.modified));
  return out;
}

String _sizeLabel(int bytes, bool fa) {
  final s = bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(1)} KB';
  return _digits(s, fa);
}

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final _search = TextEditingController();
  bool? _healthy; // filter
  String _sort = 'newest'; // newest | oldest | size
  late Future<List<_BackupFile>> _future = _listBackups();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _future = _listBackups());

  Future<void> _export() async {
    await exportBackupFlow(context);
    if (mounted) _reload();
  }

  Future<void> _share(_BackupFile b) async {
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(b.file.path)], subject: b.name),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'پشتیبان‌گیری و بازیابی', 'Backup & restore'),
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSearch(
          fieldKey: const Key('backup.search'),
          hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        KitChips([
          KitChip(
            tr(fa, 'همه', 'All'),
            selected: _healthy == null && _sort == 'newest',
            onTap: () => setState(() {
              _healthy = null;
              _sort = 'newest';
              _search.clear();
            }),
          ),
          KitChip(
            tr(fa, 'فیلتر', 'Filter'),
            selected: _healthy != null,
            onTap: () async {
              final v = await _chooseSheet<String>(
                context,
                tr(fa, 'فیلتر', 'Filter'),
                [
                  ('', tr(fa, 'همه', 'All')),
                  ('ok', tr(fa, 'سالم', 'Healthy')),
                  ('bad', tr(fa, 'نامعتبر', 'Invalid')),
                ],
                _healthy == null ? '' : (_healthy! ? 'ok' : 'bad'),
              );
              if (v != null) {
                setState(() => _healthy = v.isEmpty ? null : v == 'ok');
              }
            },
          ),
          KitChip(
            tr(fa, 'مرتب‌سازی', 'Sort'),
            selected: _sort != 'newest',
            onTap: () async {
              final v = await _chooseSheet<String>(
                context,
                tr(fa, 'مرتب‌سازی', 'Sort'),
                [
                  ('newest', tr(fa, 'جدیدترین', 'Newest first')),
                  ('oldest', tr(fa, 'قدیمی‌ترین', 'Oldest first')),
                  ('size', tr(fa, 'حجم', 'Size')),
                ],
                _sort,
              );
              if (v != null) setState(() => _sort = v);
            },
          ),
        ]),
        FutureBuilder<List<_BackupFile>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final q = normalizeForSearch(_search.text);
            final rows = (snap.data ?? const <_BackupFile>[]).where((b) {
              if (_healthy != null && b.healthy != _healthy) return false;
              return q.isEmpty || normalizeForSearch(b.name).contains(q);
            }).toList();
            switch (_sort) {
              case 'oldest':
                rows.sort((a, b) => a.modified.compareTo(b.modified));
              case 'size':
                rows.sort((a, b) => b.size.compareTo(a.size));
              default:
                rows.sort((a, b) => b.modified.compareTo(a.modified));
            }
            if (rows.isEmpty) {
              return const EmptyState(
                faText: 'هنوز نسخه پشتیبانی روی این دستگاه ساخته نشده است.',
                enText: 'No backups have been created on this device yet.',
              );
            }
            return Column(
              children: [for (final b in rows) _backupCard(b, fa, app.jalali)],
            );
          },
        ),
        KitButton(
          tr(fa, 'ساخت و اشتراک نسخه پشتیبان', 'Create & share backup'),
          key: const Key('backup.export'),
          icon: 'share',
          primary: true,
          onPressed: _export,
        ),
        KitButton(
          tr(fa, 'بازیابی از فایل پشتیبان', 'Restore from backup file'),
          key: const Key('backup.restore'),
          icon: 'download',
          onPressed: () => restoreBackupFlow(context),
        ),
        KitSection(
          children: [
            KitRecord(
              title: tr(
                fa,
                'پشتیبان خودکار هنگام اجرای برنامه',
                'Automatic backup while the app runs',
              ),
              subtitle: tr(
                fa,
                'داده‌ها فقط روی همین دستگاه هستند؛ نسخه پشتیبان را جای امنی '
                    'نگه دارید.',
                'Data lives only on this device; keep a backup somewhere safe.',
              ),
              showChevron: false,
              divider: false,
              trailing: Switch(
                key: const Key('backup.auto'),
                value: app.backupAuto,
                onChanged: (v) async {
                  await app.savePref('backup_auto', v ? '1' : '0');
                  if (mounted) setState(() {});
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _backupCard(_BackupFile b, bool fa, bool jalali) {
    final date = formatDate(_isoOf(b.modified), fa: fa, jalali: jalali);
    final size = _sizeLabel(b.size, fa);
    final status = b.healthy
        ? tr(fa, 'سالم', 'Healthy')
        : tr(fa, 'نامعتبر', 'Invalid');
    return KitSection(
      key: Key('backup.file.${b.name}'),
      children: [
        KitRecord(
          title: b.name,
          subtitle: '$date · $size',
          status: status,
          statusColor: b.healthy ? null : Theme.of(context).colorScheme.error,
          showChevron: false,
          onTap: () => _share(b),
        ),
        KitKV(tr(fa, 'نام فایل', 'File name'), b.name, valueLtr: true),
        KitKV(tr(fa, 'تاریخ', 'Date'), date),
        KitKV(tr(fa, 'حجم', 'Size'), size),
        KitKV(tr(fa, 'وضعیت', 'Status'), status),
      ],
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
