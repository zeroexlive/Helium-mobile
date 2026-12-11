import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/export.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import 'catalog.dart' show docKindLabel;
import 'documents.dart' show DocumentsNavBar, amountDigits, currencyUnit;
import 'scanner.dart' show scanCode;
import 'treasury.dart' show paymentKindLabel;

// ---------------------------------------------------------------------------
// Shared formatting + list scaffold (kit: report-*.html, accounts.html,
// journal.html, inventory.html, stock-ledger.html). Every list screen is:
// search «جست‌وجو در فهرست», optional primary button, chips
// همه / فیلتر / مرتب‌سازی, one section per row (record + kv rows), then the
// export button. All values come from the database.
// ---------------------------------------------------------------------------

class _Fmt {
  _Fmt(BuildContext context)
    : fa = context.fa,
      toman = context.app.toman,
      jalali = context.app.jalali;
  final bool fa;
  final bool toman;
  final bool jalali;

  /// Amount without unit; zero shows the kit's «—».
  String m(int minor) {
    if (minor == 0) return '—';
    final s = amountDigits(minor.abs(), fa: fa, toman: toman);
    return minor < 0 ? '-$s' : s;
  }

  /// Like [m] but zero is printed as a digit (totals, differences).
  String m0(int minor) => minor == 0 ? (fa ? '۰' : '0') : m(minor);

  String q(int milli) => milli == 0 ? '—' : formatQty(milli, fa: fa);
  String q0(int milli) => formatQty(milli, fa: fa);
  String d(String iso) =>
      iso.isEmpty ? '—' : formatDate(iso, fa: fa, jalali: jalali);
  String n(int v) => formatInt(v, fa: fa);
}

/// One card of a kit list: `.record` (title, small, strong) + `.kv` rows.
class _Row {
  const _Row({
    required this.title,
    this.subtitle = '',
    this.status = '',
    this.kv = const [],
    this.onTap,
    this.key,
    this.search = '',
    this.tags = const {},
    this.amount = 0,
    this.date = '',
    this.csv = const [],
  });
  final String title;
  final String subtitle;
  final String status;
  final List<(String, String)> kv;
  final VoidCallback? onTap;
  final Key? key;
  final String search;
  final Set<String> tags;
  final int amount;
  final String date;
  final List<Object?> csv;
}

enum _Sort { none, newest, oldest, amountHigh, amountLow, title }

class _KitListPage extends StatefulWidget {
  const _KitListPage({
    required this.title,
    required this.keyPrefix,
    required this.load,
    this.primaryLabel,
    this.primaryKey,
    this.onPrimary,
    this.filters = const [],
    this.sorts = const [_Sort.amountHigh, _Sort.amountLow, _Sort.title],
    this.csvHeader,
    this.csvKey,
    this.csvName,
    this.emptyFa = 'داده‌ای برای گزارش نیست.',
    this.emptyEn = 'No data for this report.',
  });

  final String title;
  final String keyPrefix;
  final Future<List<_Row>> Function(BuildContext context) load;
  final String? primaryLabel;
  final Key? primaryKey;
  final VoidCallback? onPrimary;

  /// (tag, label): a row passes the filter when its tags contain the tag.
  final List<(String, String)> filters;
  final List<_Sort> sorts;
  final List<String>? csvHeader;
  final Key? csvKey;
  final String? csvName;
  final String emptyFa;
  final String emptyEn;

  @override
  State<_KitListPage> createState() => _KitListPageState();
}

class _KitListPageState extends State<_KitListPage> {
  String _search = '';
  String? _filter;
  _Sort _sort = _Sort.none;
  int _rev = -1;
  Future<List<_Row>>? _future;

  String _sortLabel(bool fa, _Sort s) => switch (s) {
    _Sort.none => tr(fa, 'پیش‌فرض', 'Default'),
    _Sort.newest => tr(fa, 'جدیدترین', 'Newest first'),
    _Sort.oldest => tr(fa, 'قدیمی‌ترین', 'Oldest first'),
    _Sort.amountHigh => tr(fa, 'بیشترین مبلغ', 'Highest amount'),
    _Sort.amountLow => tr(fa, 'کمترین مبلغ', 'Lowest amount'),
    _Sort.title => tr(fa, 'بر اساس نام', 'By name'),
  };

  Future<List<_Row>> _rows() {
    final app = context.app;
    if (_future == null || _rev != app.dataRevision) {
      _rev = app.dataRevision;
      _future = widget.load(context);
    }
    return _future!;
  }

  List<_Row> _visible(List<_Row> all) {
    final s = normalizeForSearch(_search.trim());
    final out = all.where((r) {
      if (_filter != null && !r.tags.contains(_filter)) return false;
      if (s.isEmpty) return true;
      final hay = normalizeForSearch(
        [
          r.title,
          r.subtitle,
          r.status,
          r.search,
          ...r.kv.map((e) => e.$2),
        ].join(' '),
      );
      return hay.contains(s);
    }).toList();
    switch (_sort) {
      case _Sort.none:
        break;
      case _Sort.newest:
        out.sort((a, b) => b.date.compareTo(a.date));
      case _Sort.oldest:
        out.sort((a, b) => a.date.compareTo(b.date));
      case _Sort.amountHigh:
        out.sort((a, b) => b.amount.compareTo(a.amount));
      case _Sort.amountLow:
        out.sort((a, b) => a.amount.compareTo(b.amount));
      case _Sort.title:
        out.sort((a, b) => a.title.compareTo(b.title));
    }
    return out;
  }

  Future<T?> _choose<T>(String title, List<(T, String)> options, T current) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Kit.surfaceOf(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            children: [
              KitH2(title),
              const SizedBox(height: 4),
              for (final (v, label) in options)
                KitRecord(
                  key: Key('${widget.keyPrefix}.option.$v'),
                  title: label,
                  status: v == current ? '✓' : null,
                  showChevron: false,
                  onTap: () => Navigator.pop(ctx, v),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportCsv() async {
    final fa = context.fa;
    try {
      final rows = await _rows();
      final data = rows.where((r) => r.csv.isNotEmpty).toList();
      if (data.isEmpty) {
        if (mounted) {
          showOk(context, 'داده‌ای برای خروجی نیست.', 'Nothing to export.');
        }
        return;
      }
      await shareBytes(
        csvBytes([
          widget.csvHeader ??
              [
                tr(fa, 'عنوان', 'Title'),
                tr(fa, 'جزئیات', 'Details'),
                tr(fa, 'مبلغ (ریال)', 'Amount (IRR)'),
              ],
          ...data.map((r) => r.csv),
        ]),
        fileName: '${widget.csvName ?? 'helium-report'}-${todayIso()}.csv',
        mimeType: 'text/csv',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final fa = context.fa;
        final p = widget.keyPrefix;
        String? filterLabel;
        for (final f in widget.filters) {
          if (f.$1 == _filter) filterLabel = f.$2;
        }
        return KitPage(
          title: widget.title,
          bottomNav: const DocumentsNavBar(),
          children: [
            KitSearch(
              fieldKey: Key('$p.search'),
              hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
              onChanged: (v) => setState(() => _search = v),
            ),
            if (widget.primaryLabel != null)
              KitButton(
                widget.primaryLabel!,
                key: widget.primaryKey,
                icon: 'plus',
                primary: true,
                margin: EdgeInsets.zero,
                onPressed: widget.onPrimary,
              ),
            KitChips([
              KitChip(
                tr(fa, 'همه', 'All'),
                key: Key('$p.filter.all'),
                selected: _filter == null && _sort == _Sort.none,
                onTap: () => setState(() {
                  _filter = null;
                  _sort = _Sort.none;
                }),
              ),
              if (widget.filters.isNotEmpty)
                KitChip(
                  filterLabel == null
                      ? tr(fa, 'فیلتر', 'Filter')
                      : '${tr(fa, 'فیلتر', 'Filter')}: $filterLabel',
                  key: Key('$p.filter'),
                  selected: _filter != null,
                  onTap: () async {
                    final v = await _choose<String>(tr(fa, 'فیلتر', 'Filter'), [
                      ('', tr(fa, 'همه', 'All')),
                      ...widget.filters,
                    ], _filter ?? '');
                    if (v != null && mounted) {
                      setState(() => _filter = v.isEmpty ? null : v);
                    }
                  },
                ),
              KitChip(
                _sort == _Sort.none
                    ? tr(fa, 'مرتب‌سازی', 'Sort')
                    : '${tr(fa, 'مرتب‌سازی', 'Sort')}: ${_sortLabel(fa, _sort)}',
                key: Key('$p.sort'),
                selected: _sort != _Sort.none,
                onTap: () async {
                  final v = await _choose<_Sort>(tr(fa, 'مرتب‌سازی', 'Sort'), [
                    for (final s in [_Sort.none, ...widget.sorts])
                      (s, _sortLabel(fa, s)),
                  ], _sort);
                  if (v != null && mounted) setState(() => _sort = v);
                },
              ),
            ], firstSelected: false),
            FutureBuilder<List<_Row>>(
              future: _rows(),
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return EmptyState(
                    faText: 'خطا: ${snap.error}',
                    enText: 'Error: ${snap.error}',
                  );
                }
                final rows = _visible(snap.data ?? const []);
                if (rows.isEmpty) {
                  return EmptyState(
                    faText: widget.emptyFa,
                    enText: widget.emptyEn,
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final r in rows) _card(r)],
                );
              },
            ),
            if (widget.csvKey != null)
              KitButton(
                tr(fa, 'خروجی CSV', 'Export CSV'),
                key: widget.csvKey,
                icon: 'download',
                onPressed: _exportCsv,
              ),
          ],
        );
      },
    );
  }

  Widget _card(_Row r) => KitSection(
    children: [
      KitRecord(
        key: r.key,
        title: r.title,
        subtitle: r.subtitle.isEmpty ? null : r.subtitle,
        status: r.status.isEmpty ? null : r.status,
        showChevron: r.onTap != null,
        onTap: r.onTap,
      ),
      for (final (k, v) in r.kv) KitKV(k, v),
    ],
  );
}

// ---------------------------------------------------------------------------
// Reports (kit: report-sales, report-profit, report-stock, report-contacts,
// report-cash, report-balance, report-trial, report-ledger, report-returns)
// ---------------------------------------------------------------------------

/// Report kinds: contacts, sales, stock, profit, balance, trial,
/// ledger, cashflow, returns. Every value is computed from the DB.
class ReportPage extends StatelessWidget {
  const ReportPage({super.key, required this.kind});
  final String kind;

  String _title(bool fa) => switch (kind) {
    'contacts' => tr(fa, 'بدهکاران و بستانکاران', 'Debtors & creditors'),
    'sales' => tr(fa, 'گزارش خرید و فروش', 'Sales & purchases'),
    'stock' => tr(fa, 'ارزش موجودی', 'Stock valuation'),
    'profit' => tr(fa, 'سود و زیان', 'Profit & loss'),
    'balance' => tr(fa, 'ترازنامه', 'Balance sheet'),
    'trial' => tr(fa, 'تراز آزمایشی', 'Trial balance'),
    'ledger' => tr(fa, 'دفتر کل و معین', 'General ledger'),
    'cashflow' => tr(fa, 'گردش نقدینگی', 'Cash flow'),
    'returns' => tr(fa, 'گزارش مرجوعی', 'Returns'),
    _ => kind,
  };

  List<(String, String)> _filters(bool fa) => switch (kind) {
    'sales' => [
      ('sale', tr(fa, 'دارای فروش', 'With sales')),
      ('purchase', tr(fa, 'دارای خرید', 'With purchases')),
    ],
    'contacts' => [
      ('debtor', tr(fa, 'بدهکاران', 'Debtors')),
      ('creditor', tr(fa, 'بستانکاران', 'Creditors')),
    ],
    'cashflow' => [
      ('in', tr(fa, 'ورود', 'Inflow')),
      ('out', tr(fa, 'خروج', 'Outflow')),
    ],
    'stock' => [('low', tr(fa, 'کم‌موجودی', 'Low stock'))],
    'returns' => [
      ('sale_return', docKindLabel(fa, 'sale_return')),
      ('purchase_return', docKindLabel(fa, 'purchase_return')),
    ],
    'trial' || 'ledger' => [
      ('debit', tr(fa, 'بدهکار', 'Debit')),
      ('credit', tr(fa, 'بستانکار', 'Credit')),
    ],
    _ => const [],
  };

  List<_Sort> get _sorts => switch (kind) {
    'sales' || 'ledger' || 'returns' => const [
      _Sort.newest,
      _Sort.oldest,
      _Sort.amountHigh,
      _Sort.amountLow,
    ],
    'profit' || 'balance' => const [_Sort.amountHigh, _Sort.amountLow],
    _ => const [_Sort.amountHigh, _Sort.amountLow, _Sort.title],
  };

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return _KitListPage(
      title: _title(fa),
      keyPrefix: 'report.$kind',
      load: _load,
      filters: _filters(fa),
      sorts: _sorts,
      csvKey: Key('report.$kind.export-csv'),
      csvName: 'helium-report-$kind',
    );
  }

  Future<List<_Row>> _load(BuildContext context) async {
    final f = _Fmt(context);
    final fa = f.fa;
    final repo = context.app.repo;
    switch (kind) {
      case 'sales':
        return _sales(context, f);
      case 'profit':
        final tb = await repo.trialBalance();
        var revenue = 0;
        var cogs = 0;
        var opex = 0;
        for (final r in tb) {
          final net = ri(r, 'debit') - ri(r, 'credit');
          if (rs(r, 'grp') == 'درآمد') {
            revenue -= net;
          } else if (rs(r, 'grp') == 'هزینه') {
            if (rs(r, 'code') == '5100') {
              cogs += net;
            } else {
              opex += net;
            }
          }
        }
        _Row line(String title, int v) => _Row(
          title: title,
          subtitle: f.m0(v),
          status: f.m0(v),
          amount: v,
          kv: [
            (tr(fa, 'عنوان', 'Title'), title),
            (tr(fa, 'مبلغ', 'Amount'), f.m0(v)),
          ],
          csv: [title, '', v],
        );
        return [
          line(tr(fa, 'فروش خالص', 'Net sales'), revenue),
          line(tr(fa, 'بهای تمام‌شده', 'Cost of goods sold'), cogs),
          line(tr(fa, 'سود ناخالص', 'Gross profit'), revenue - cogs),
          line(tr(fa, 'هزینه عملیاتی', 'Operating expenses'), opex),
          line(tr(fa, 'سود خالص', 'Net profit'), revenue - cogs - opex),
        ];
      case 'stock':
        final rows = await repo.inventory();
        return [
          for (final r in rows)
            () {
              final qty = ri(r, 'qty_milli');
              final unitCost = qty == 0
                  ? 0
                  : mulDivRound(ri(r, 'value'), 1000, qty);
              final low =
                  ri(r, 'low_stock_milli') > 0 &&
                  qty <= ri(r, 'low_stock_milli');
              final name = rs(r, 'product_name');
              return _Row(
                key: Key(
                  'report.stock.open.${ri(r, 'product_id')}.${ri(r, 'warehouse_id')}',
                ),
                title: name,
                subtitle: '${f.q0(qty)} · ${f.m(unitCost)}',
                status: f.m0(ri(r, 'value')),
                search: rs(r, 'warehouse_name'),
                tags: {if (low) 'low'},
                amount: ri(r, 'value'),
                kv: [
                  (tr(fa, 'کالا', 'Product'), name),
                  (
                    tr(fa, 'تعداد', 'Quantity'),
                    '${f.q0(qty)} ${rs(r, 'product_unit')}',
                  ),
                  (tr(fa, 'بهای واحد', 'Unit cost'), f.m(unitCost)),
                  (tr(fa, 'ارزش', 'Value'), f.m0(ri(r, 'value'))),
                ],
                onTap: () => context.push('/kardex/${ri(r, 'product_id')}'),
                csv: [
                  '$name — ${rs(r, 'warehouse_name')}',
                  formatQty(qty, fa: false),
                  ri(r, 'value'),
                ],
              );
            }(),
        ];
      case 'contacts':
        final rows = await repo.contactBalances();
        final dueRows = await repo.q(
          "SELECT d.contact_id, MIN(d.due_date) AS due FROM documents d "
          "WHERE d.status='posted' AND d.due_date<>'' "
          "AND d.kind IN ('sale','purchase') AND d.total > "
          'COALESCE((SELECT SUM(p.amount) FROM payments p '
          'WHERE p.document_id=d.id),0) GROUP BY d.contact_id',
        );
        final due = {
          for (final r in dueRows) ri(r, 'contact_id'): rs(r, 'due'),
        };
        return [
          for (final r in rows)
            if (ri(r, 'receivable') != 0 || ri(r, 'payable') != 0)
              _Row(
                key: Key('report.contacts.open.${ri(r, 'id')}'),
                title: rs(r, 'name'),
                subtitle:
                    '${f.m(ri(r, 'receivable'))} · ${f.m(ri(r, 'payable'))}',
                status: f.d(due[ri(r, 'id')] ?? ''),
                date: due[ri(r, 'id')] ?? '',
                amount: ri(r, 'receivable') - ri(r, 'payable'),
                tags: {
                  if (ri(r, 'receivable') > 0) 'debtor',
                  if (ri(r, 'payable') > 0) 'creditor',
                },
                kv: [
                  (tr(fa, 'شخص', 'Contact'), rs(r, 'name')),
                  (tr(fa, 'بدهکار', 'Debtor'), f.m(ri(r, 'receivable'))),
                  (tr(fa, 'بستانکار', 'Creditor'), f.m(ri(r, 'payable'))),
                  (tr(fa, 'سررسید', 'Due'), f.d(due[ri(r, 'id')] ?? '')),
                ],
                onTap: () => context.push('/contact/${ri(r, 'id')}'),
                csv: [
                  rs(r, 'name'),
                  due[ri(r, 'id')] ?? '',
                  ri(r, 'receivable') - ri(r, 'payable'),
                ],
              ),
        ];
      case 'cashflow':
        final rows = await repo.cashFlow();
        return [
          for (final r in rows)
            () {
              final k = rs(r, 'kind');
              final total = ri(r, 'total');
              final inflow = switch (k) {
                'receipt' || 'income' || 'transfer' => total,
                _ => 0,
              };
              final outflow = switch (k) {
                'payment' || 'expense' || 'transfer' => total,
                _ => 0,
              };
              final title = switch (k) {
                'receipt' => tr(fa, 'دریافت مشتری', 'Customer receipts'),
                'payment' => tr(fa, 'پرداخت تأمین‌کننده', 'Supplier payments'),
                _ => paymentKindLabel(fa, k),
              };
              return _Row(
                title: title,
                subtitle: '${f.m(inflow)} · ${f.m(outflow)}',
                status: k == 'transfer' ? '—' : f.m(inflow - outflow),
                search:
                    '${f.n(ri(r, 'cnt'))} ${tr(fa, 'عملیات', 'operations')}',
                amount: inflow - outflow,
                tags: {if (inflow > 0) 'in', if (outflow > 0) 'out'},
                kv: [
                  (tr(fa, 'عنوان', 'Title'), title),
                  (tr(fa, 'ورود', 'In'), f.m(inflow)),
                  (tr(fa, 'خروج', 'Out'), f.m(outflow)),
                  (tr(fa, 'تعداد عملیات', 'Operations'), f.n(ri(r, 'cnt'))),
                ],
                csv: [title, ri(r, 'cnt'), inflow - outflow],
              );
            }(),
        ];
      case 'balance':
        final tb = await repo.trialBalance();
        var assets = 0;
        var liabilities = 0;
        var equity = 0;
        for (final r in tb) {
          final net = ri(r, 'debit') - ri(r, 'credit');
          switch (rs(r, 'grp')) {
            case 'دارایی':
              assets += net;
            case 'بدهی':
              liabilities -= net;
            case 'حقوق مالکانه' || 'درآمد' || 'هزینه':
              // Period result (revenue - expense) is shown inside equity.
              equity -= net;
          }
        }
        _Row line(String title, int v) => _Row(
          title: title,
          subtitle: f.m0(v),
          status: f.m0(v),
          amount: v,
          kv: [
            (tr(fa, 'حساب', 'Account'), title),
            (tr(fa, 'مبلغ', 'Amount'), f.m0(v)),
          ],
          csv: [title, '', v],
        );
        return [
          line(tr(fa, 'دارایی‌ها', 'Assets'), assets),
          line(tr(fa, 'بدهی‌ها', 'Liabilities'), liabilities),
          line(tr(fa, 'حقوق مالکانه', 'Equity'), equity),
        ];
      case 'trial':
        final tb = await repo.trialBalance();
        var debit = 0;
        var credit = 0;
        final out = <_Row>[];
        for (final r in tb) {
          final dr = ri(r, 'debit');
          final cr = ri(r, 'credit');
          debit += dr;
          credit += cr;
          if (dr == 0 && cr == 0) continue;
          final code = rs(r, 'code');
          out.add(
            _Row(
              key: Key('report.trial.open.$code'),
              title: rs(r, 'name'),
              subtitle: '${f.m(dr)} · ${f.m(cr)}',
              status: f.m(dr - cr),
              search: code,
              amount: dr - cr,
              tags: {if (dr > cr) 'debit', if (cr > dr) 'credit'},
              kv: [
                (
                  tr(fa, 'حساب', 'Account'),
                  '${fa ? toFaDigits(code) : code} ${rs(r, 'name')}',
                ),
                (tr(fa, 'بدهکار', 'Debit'), f.m(dr)),
                (tr(fa, 'بستانکار', 'Credit'), f.m(cr)),
              ],
              onTap: () => context.push('/ledger/$code'),
              csv: ['$code ${rs(r, 'name')}', '$dr/$cr', dr - cr],
            ),
          );
        }
        out.add(
          _Row(
            title: tr(fa, 'جمع', 'Total'),
            subtitle: '${f.m0(debit)} · ${f.m0(credit)}',
            status: debit == credit
                ? tr(fa, 'تراز', 'Balanced')
                : tr(fa, 'ناتراز', 'Unbalanced'),
            kv: [
              (tr(fa, 'جمع بدهکار', 'Total debit'), f.m0(debit)),
              (tr(fa, 'جمع بستانکار', 'Total credit'), f.m0(credit)),
            ],
            csv: [tr(fa, 'جمع', 'Total'), '$debit/$credit', debit - credit],
          ),
        );
        return out;
      case 'ledger':
        final rows = await repo.q(
          'SELECT j.id AS journal_id, j.date, j.note, jl.debit, jl.credit, '
          'a.code, a.name AS account_name FROM journal_lines jl '
          'JOIN journal_entries j ON j.id=jl.journal_id '
          'JOIN accounts a ON a.id=jl.account_id '
          'ORDER BY j.date DESC, jl.id DESC LIMIT 1000',
        );
        final seen = <String>{};
        return [
          for (final r in rows)
            () {
              final code = rs(r, 'code');
              final first = seen.add(code);
              final dr = ri(r, 'debit');
              final cr = ri(r, 'credit');
              final account = rs(r, 'account_name');
              return _Row(
                key: first ? Key('report.ledger.$code') : null,
                title: f.d(rs(r, 'date')),
                subtitle: '$account · ${f.m(dr)}',
                status: f.m(cr),
                search: '$code ${rs(r, 'note')}',
                date: rs(r, 'date'),
                amount: dr - cr,
                tags: {if (dr > 0) 'debit', if (cr > 0) 'credit'},
                kv: [
                  (tr(fa, 'تاریخ', 'Date'), f.d(rs(r, 'date'))),
                  (tr(fa, 'حساب', 'Account'), account),
                  if (rs(r, 'note').isNotEmpty)
                    (tr(fa, 'شرح', 'Description'), rs(r, 'note')),
                  (tr(fa, 'بدهکار', 'Debit'), f.m(dr)),
                  (tr(fa, 'بستانکار', 'Credit'), f.m(cr)),
                ],
                onTap: () => context.push('/ledger/$code'),
                csv: [
                  rs(r, 'date'),
                  '$code $account ${rs(r, 'note')}',
                  dr - cr,
                ],
              );
            }(),
        ];
      case 'returns':
        final rows = await repo.q(
          'SELECT d.id AS document_id, d.kind, d.number, d.date, d.reason, '
          'l.qty_milli, l.line_total, p.name AS product_name, p.unit '
          'FROM document_lines l JOIN documents d ON d.id=l.document_id '
          'JOIN products p ON p.id=l.product_id '
          "WHERE d.status='posted' AND d.kind IN ('sale_return','purchase_return') "
          'ORDER BY d.date DESC, d.id DESC, l.id',
        );
        return [
          for (final r in rows)
            _Row(
              title: rs(r, 'product_name'),
              subtitle:
                  '${f.q0(ri(r, 'qty_milli'))} · ${rs(r, 'reason').isEmpty ? '—' : rs(r, 'reason')}',
              status: f.m0(ri(r, 'line_total')),
              search: '${rs(r, 'number')} ${docKindLabel(fa, rs(r, 'kind'))}',
              date: rs(r, 'date'),
              amount: ri(r, 'line_total'),
              tags: {rs(r, 'kind')},
              kv: [
                (tr(fa, 'کالا', 'Product'), rs(r, 'product_name')),
                (
                  tr(fa, 'تعداد', 'Quantity'),
                  '${f.q0(ri(r, 'qty_milli'))} ${rs(r, 'unit')}',
                ),
                (
                  tr(fa, 'علت', 'Reason'),
                  rs(r, 'reason').isEmpty ? '—' : rs(r, 'reason'),
                ),
                (tr(fa, 'مبلغ', 'Amount'), f.m0(ri(r, 'line_total'))),
              ],
              onTap: () => context.push('/document/${ri(r, 'document_id')}'),
              csv: [
                rs(r, 'product_name'),
                '${docKindLabel(fa, rs(r, 'kind'))} ${rs(r, 'number')} ${rs(r, 'reason')}',
                ri(r, 'line_total'),
              ],
            ),
        ];
      default:
        return const [];
    }
  }

  /// report-sales: one card per (calendar) month: net sales, net
  /// purchases and gross profit from posted documents.
  Future<List<_Row>> _sales(BuildContext context, _Fmt f) async {
    final fa = f.fa;
    final rows = await context.app.repo.q(
      'SELECT kind, date, total, cogs_total FROM documents '
      "WHERE status='posted' AND kind IN "
      "('sale','sale_return','purchase','purchase_return') ORDER BY date DESC",
    );
    final order = <String>[];
    final sales = <String, int>{};
    final purchases = <String, int>{};
    final cogs = <String, int>{};
    final firstDate = <String, String>{};
    for (final r in rows) {
      final shown = formatDate(rs(r, 'date'), fa: false, jalali: f.jalali);
      final period = shown.length >= 7 ? shown.substring(0, 7) : shown;
      if (!sales.containsKey(period)) {
        order.add(period);
        sales[period] = 0;
        purchases[period] = 0;
        cogs[period] = 0;
        firstDate[period] = rs(r, 'date');
      }
      final total = ri(r, 'total');
      final c = ri(r, 'cogs_total');
      switch (rs(r, 'kind')) {
        case 'sale':
          sales[period] = sales[period]! + total;
          cogs[period] = cogs[period]! + c;
        case 'sale_return':
          sales[period] = sales[period]! - total;
          cogs[period] = cogs[period]! - c;
        case 'purchase':
          purchases[period] = purchases[period]! + total;
        case 'purchase_return':
          purchases[period] = purchases[period]! - total;
      }
    }
    return [
      for (final p in order)
        () {
          final label = fa ? toFaDigits(p) : p;
          final s = sales[p]!;
          final pu = purchases[p]!;
          final gp = s - cogs[p]!;
          return _Row(
            title: label,
            subtitle: '${f.m0(s)} · ${f.m0(pu)}',
            status: f.m0(gp),
            date: firstDate[p]!,
            amount: s,
            tags: {if (s != 0) 'sale', if (pu != 0) 'purchase'},
            kv: [
              (tr(fa, 'دوره', 'Period'), label),
              (tr(fa, 'فروش خالص', 'Net sales'), f.m0(s)),
              (tr(fa, 'خرید خالص', 'Net purchases'), f.m0(pu)),
              (tr(fa, 'سود ناخالص', 'Gross profit'), f.m0(gp)),
            ],
            csv: [p, '$s/$pu', gp],
          );
        }(),
    ];
  }
}

/// Ledger of one account (kit: report-ledger.html), with running balance.
class LedgerPage extends StatelessWidget {
  const LedgerPage({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return _KitListPage(
      title: '${tr(fa, 'دفتر معین', 'Ledger')} ${fa ? toFaDigits(code) : code}',
      keyPrefix: 'ledger.$code',
      filters: [
        ('debit', tr(fa, 'بدهکار', 'Debit')),
        ('credit', tr(fa, 'بستانکار', 'Credit')),
      ],
      sorts: const [
        _Sort.newest,
        _Sort.oldest,
        _Sort.amountHigh,
        _Sort.amountLow,
      ],
      csvKey: Key('ledger.$code.export-csv'),
      csvName: 'helium-ledger-$code',
      emptyFa: 'گردشی برای این حساب نیست.',
      emptyEn: 'No movements for this account.',
      load: (context) async {
        final f = _Fmt(context);
        final repo = context.app.repo;
        final accounts = await repo.accounts();
        var account = code;
        for (final a in accounts) {
          if (rs(a, 'code') == code) account = rs(a, 'name');
        }
        final rows = await repo.ledgerForAccount(code);
        var running = 0;
        final out = <_Row>[];
        for (final r in rows) {
          final dr = ri(r, 'debit');
          final cr = ri(r, 'credit');
          running += dr - cr;
          out.add(
            _Row(
              title: f.d(rs(r, 'date')),
              subtitle: '$account · ${f.m(dr)}',
              status: f.m(cr),
              search: '${rs(r, 'note')} ${rs(r, 'contact_name')}',
              date: rs(r, 'date'),
              amount: dr - cr,
              tags: {if (dr > 0) 'debit', if (cr > 0) 'credit'},
              kv: [
                (tr(fa, 'تاریخ', 'Date'), f.d(rs(r, 'date'))),
                (tr(fa, 'حساب', 'Account'), account),
                if (rs(r, 'note').isNotEmpty)
                  (tr(fa, 'شرح', 'Description'), rs(r, 'note')),
                if (rs(r, 'contact_name').isNotEmpty)
                  (tr(fa, 'شخص', 'Contact'), rs(r, 'contact_name')),
                (tr(fa, 'بدهکار', 'Debit'), f.m(dr)),
                (tr(fa, 'بستانکار', 'Credit'), f.m(cr)),
                (tr(fa, 'مانده', 'Balance'), f.m0(running)),
              ],
              csv: [rs(r, 'date'), rs(r, 'note'), dr - cr],
            ),
          );
        }
        return out.reversed.toList();
      },
    );
  }
}

// ---------------- Accounting ----------------

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return _KitListPage(
      title: tr(fa, 'کدینگ حساب‌ها', 'Chart of accounts'),
      keyPrefix: 'accounts',
      filters: [
        for (final g in const [
          ('دارایی', 'Assets'),
          ('بدهی', 'Liabilities'),
          ('حقوق مالکانه', 'Equity'),
          ('درآمد', 'Revenue'),
          ('هزینه', 'Expenses'),
        ])
          (g.$1, tr(fa, g.$1, g.$2)),
      ],
      sorts: const [_Sort.title, _Sort.amountHigh, _Sort.amountLow],
      csvKey: const Key('accounts.export-csv'),
      csvName: 'helium-accounts',
      csvHeader: [
        tr(fa, 'کد', 'Code'),
        tr(fa, 'نام حساب', 'Account'),
        tr(fa, 'مانده (ریال)', 'Balance (IRR)'),
      ],
      emptyFa: 'حسابی تعریف نشده است.',
      emptyEn: 'No accounts.',
      load: (context) async {
        final f = _Fmt(context);
        final repo = context.app.repo;
        final accounts = await repo.accounts();
        final tb = await repo.trialBalance();
        final net = {
          for (final r in tb) rs(r, 'code'): ri(r, 'debit') - ri(r, 'credit'),
        };
        return [
          for (final a in accounts)
            () {
              final code = rs(a, 'code');
              final shownCode = fa ? toFaDigits(code) : code;
              final nature = rs(a, 'nature');
              final natureLabel = switch (nature) {
                'بدهکار' => tr(fa, 'بدهکار', 'Debit'),
                'بستانکار' => tr(fa, 'بستانکار', 'Credit'),
                _ => nature,
              };
              return _Row(
                key: Key('accounts.open.$code'),
                title: shownCode,
                subtitle: '${rs(a, 'name')} · ${rs(a, 'grp')}',
                status: natureLabel,
                search: code,
                amount: net[code] ?? 0,
                tags: {rs(a, 'grp')},
                kv: [
                  (tr(fa, 'کد', 'Code'), shownCode),
                  (tr(fa, 'نام حساب', 'Account name'), rs(a, 'name')),
                  (tr(fa, 'گروه', 'Group'), rs(a, 'grp')),
                  (tr(fa, 'ماهیت', 'Nature'), natureLabel),
                  (tr(fa, 'مانده', 'Balance'), f.m0(net[code] ?? 0)),
                ],
                onTap: () => context.push('/ledger/$code'),
                csv: [code, rs(a, 'name'), net[code] ?? 0],
              );
            }(),
        ];
      },
    );
  }
}

class JournalsPage extends StatelessWidget {
  const JournalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return _KitListPage(
      title: tr(fa, 'اسناد حسابداری', 'Journal entries'),
      keyPrefix: 'journal',
      primaryLabel: tr(fa, 'سند دستی', 'Manual journal'),
      primaryKey: const Key('journal.new'),
      onPrimary: () => context.push('/journal-edit'),
      filters: [
        ('manual', tr(fa, 'سند دستی', 'Manual')),
        ('document', tr(fa, 'سند خودکار', 'From documents')),
        ('reversal', tr(fa, 'برگشتی', 'Reversal')),
      ],
      sorts: const [
        _Sort.newest,
        _Sort.oldest,
        _Sort.amountHigh,
        _Sort.amountLow,
      ],
      csvKey: const Key('journal.export-csv'),
      csvName: 'helium-journals',
      csvHeader: [
        tr(fa, 'تاریخ', 'Date'),
        tr(fa, 'شرح', 'Description'),
        tr(fa, 'مبلغ (ریال)', 'Amount (IRR)'),
      ],
      emptyFa: 'سند حسابداری‌ای نیست.',
      emptyEn: 'No journal entries yet.',
      load: (context) async {
        final f = _Fmt(context);
        final rows = await context.app.repo.journals();
        return [
          for (final j in rows)
            () {
              final id = ri(j, 'id');
              final number = 'J-${fa ? toFaDigits('$id') : id}';
              final reversal = j['reversal_of'] != null;
              final status = reversal
                  ? tr(fa, 'برگشتی', 'Reversal')
                  : tr(fa, 'قطعی', 'Posted');
              final note = rs(j, 'note').isEmpty ? '—' : rs(j, 'note');
              return _Row(
                key: Key('journal.open.$id'),
                title: number,
                subtitle: '${f.d(rs(j, 'date'))} · $note',
                status: status,
                search: 'J-$id',
                date: '${rs(j, 'date')}#${'$id'.padLeft(9, '0')}',
                amount: ri(j, 'total'),
                tags: {
                  if (reversal) 'reversal',
                  if (j['document_id'] != null) 'document' else 'manual',
                },
                kv: [
                  (tr(fa, 'شماره', 'Number'), number),
                  (tr(fa, 'تاریخ', 'Date'), f.d(rs(j, 'date'))),
                  (tr(fa, 'شرح', 'Description'), note),
                  (tr(fa, 'بدهکار', 'Debit'), f.m0(ri(j, 'total'))),
                  (tr(fa, 'بستانکار', 'Credit'), f.m0(ri(j, 'total'))),
                  (tr(fa, 'وضعیت', 'Status'), status),
                ],
                onTap: () => context.push('/journal/$id'),
                csv: [rs(j, 'date'), rs(j, 'note'), ri(j, 'total')],
              );
            }(),
        ];
      },
    );
  }
}

class JournalDetailPage extends StatelessWidget {
  const JournalDetailPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'جزئیات سند حسابداری', 'Journal detail'),
      bottomNav: const DocumentsNavBar(),
      children: [
        AsyncView<(DbRow?, List<DbRow>)>(
          future: () async => (
            await app.repo.one('SELECT * FROM journal_entries WHERE id=?', [
              id,
            ]),
            await app.repo.journalLines(id),
          ),
          builder: (context, data) {
            final f = _Fmt(context);
            final (j, lines) = data;
            if (j == null) {
              return EmptyState(
                faText: 'سند پیدا نشد.',
                enText: 'Journal not found.',
              );
            }
            var debit = 0;
            var credit = 0;
            for (final l in lines) {
              debit += ri(l, 'debit');
              credit += ri(l, 'credit');
            }
            final number = 'J-${fa ? toFaDigits('$id') : id}';
            final status = j['reversal_of'] != null
                ? tr(fa, 'برگشتی', 'Reversal')
                : tr(fa, 'قطعی', 'Posted');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KitSection(
                  title: '${tr(fa, 'سند', 'Journal')} $number',
                  children: [
                    KitKV(tr(fa, 'تاریخ', 'Date'), f.d(rs(j, 'date'))),
                    KitKV(
                      tr(fa, 'شرح', 'Description'),
                      rs(j, 'note').isEmpty ? '—' : rs(j, 'note'),
                    ),
                    KitKV(tr(fa, 'بدهکار', 'Debit'), f.m0(debit)),
                    KitKV(tr(fa, 'بستانکار', 'Credit'), f.m0(credit)),
                    KitKV(tr(fa, 'وضعیت', 'Status'), status),
                  ],
                ),
                for (final l in lines)
                  KitSection(
                    children: [
                      KitRecord(
                        title: rs(l, 'account_name'),
                        subtitle:
                            '${fa ? toFaDigits(rs(l, 'account_code')) : rs(l, 'account_code')} · ${f.m(ri(l, 'debit'))}',
                        status: f.m(ri(l, 'credit')),
                        showChevron: true,
                        onTap: () =>
                            context.push('/ledger/${rs(l, 'account_code')}'),
                      ),
                      KitKV(tr(fa, 'حساب', 'Account'), rs(l, 'account_name')),
                      if (rs(l, 'contact_name').isNotEmpty)
                        KitKV(tr(fa, 'شخص', 'Contact'), rs(l, 'contact_name')),
                      if (rs(l, 'cash_name').isNotEmpty)
                        KitKV(
                          tr(fa, 'صندوق / بانک', 'Cash / bank'),
                          rs(l, 'cash_name'),
                        ),
                      KitKV(tr(fa, 'بدهکار', 'Debit'), f.m(ri(l, 'debit'))),
                      KitKV(tr(fa, 'بستانکار', 'Credit'), f.m(ri(l, 'credit'))),
                    ],
                  ),
                if (j['document_id'] != null)
                  KitButton(
                    tr(fa, 'مشاهده سند مبدأ', 'Open source document'),
                    key: const Key('journal.open-document'),
                    icon: 'receipt',
                    onPressed: () =>
                        context.push('/document/${ri(j, 'document_id')}'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class JournalEditPage extends StatefulWidget {
  const JournalEditPage({super.key});

  @override
  State<JournalEditPage> createState() => _JournalEditPageState();
}

class _JournalLine {
  String? code;
  final debit = TextEditingController();
  final credit = TextEditingController();
  void dispose() {
    debit.dispose();
    credit.dispose();
  }
}

class _JournalEditPageState extends State<JournalEditPage> {
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _accounts = const [];
  final _date = TextEditingController(text: todayIso());
  final _note = TextEditingController();
  final List<_JournalLine> _lines = [_JournalLine(), _JournalLine()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _accounts = await context.app.repo.accounts();
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _date.dispose();
    _note.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  int _amount(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return 0;
    return parseMoney(t, toman: context.app.toman) ?? 0;
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    if (!isValidIsoDate(_date.text.trim())) {
      showError(context, tr(fa, 'تاریخ نامعتبر است.', 'Invalid date.'));
      return;
    }
    final lines = <(String, int, int)>[];
    for (final l in _lines) {
      if (l.code == null) continue;
      lines.add((l.code!, _amount(l.debit), _amount(l.credit)));
    }
    setState(() => _busy = true);
    try {
      await app.repo.manualJournal(
        date: _date.text.trim(),
        note: _note.text.trim(),
        lines: lines,
      );
      app.bump();
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final f = _Fmt(context);
    var debit = 0;
    var credit = 0;
    for (final l in _lines) {
      debit += _amount(l.debit);
      credit += _amount(l.credit);
    }
    final accountItems = [
      for (final a in _accounts)
        (
          rs(a, 'code'),
          '${fa ? toFaDigits(rs(a, 'code')) : rs(a, 'code')} ${rs(a, 'name')}',
        ),
    ];
    return KitPage(
      title: tr(fa, 'سند حسابداری دستی', 'Manual journal'),
      bottomNav: const DocumentsNavBar(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'سند دستی', 'Manual journal'),
                children: [
                  KitField(
                    label: tr(fa, 'شرح سند', 'Description'),
                    hint: tr(fa, 'شرح سند', 'Description'),
                    controller: _note,
                    fieldKey: const Key('journal-edit.note'),
                  ),
                  KitField(
                    label: tr(fa, 'تاریخ', 'Date'),
                    hint: 'YYYY-MM-DD',
                    controller: _date,
                    ltr: true,
                    fieldKey: const Key('journal-edit.date'),
                  ),
                  for (var i = 0; i < _lines.length; i++) ...[
                    KitSelect<String>(
                      key: ValueKey(
                        'journal-edit.line.$i.${_lines[i].hashCode}',
                      ),
                      fieldKey: Key('journal-edit.line.$i.account'),
                      label: i == 0
                          ? tr(fa, 'حساب بدهکار', 'Debit account')
                          : i == 1
                          ? tr(fa, 'حساب بستانکار', 'Credit account')
                          : '${tr(fa, 'حساب ردیف', 'Account, line')} ${f.n(i + 1)}',
                      value: _lines[i].code,
                      items: accountItems,
                      onChanged: (v) => setState(() => _lines[i].code = v),
                    ),
                    KitPair(
                      KitField(
                        label: tr(fa, 'بدهکار', 'Debit'),
                        hint: tr(fa, 'بدهکار', 'Debit'),
                        controller: _lines[i].debit,
                        keyboardType: TextInputType.number,
                        ltr: true,
                        fieldKey: Key('journal-edit.line.$i.debit'),
                        onChanged: (_) => setState(() {}),
                      ),
                      KitField(
                        label: tr(fa, 'بستانکار', 'Credit'),
                        hint: tr(fa, 'بستانکار', 'Credit'),
                        controller: _lines[i].credit,
                        keyboardType: TextInputType.number,
                        ltr: true,
                        fieldKey: Key('journal-edit.line.$i.credit'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    if (_lines.length > 2)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: Key('journal-edit.line.$i.remove'),
                          onPressed: () =>
                              setState(() => _lines.removeAt(i).dispose()),
                          child: Text(tr(fa, 'حذف ردیف', 'Remove line')),
                        ),
                      ),
                  ],
                  KitRecord(
                    key: const Key('journal-edit.difference'),
                    title: tr(fa, 'اختلاف', 'Difference'),
                    subtitle: debit == credit && debit > 0
                        ? tr(fa, 'سند تراز است', 'Journal balances')
                        : tr(fa, 'سند تراز نیست', 'Journal does not balance'),
                    status: f.m0((debit - credit).abs()),
                    showChevron: false,
                    divider: false,
                  ),
                ],
              ),
              KitButton(
                tr(fa, 'افزودن ردیف', 'Add line'),
                key: const Key('journal-edit.add-line'),
                icon: 'plus',
                onPressed: () => setState(() => _lines.add(_JournalLine())),
              ),
              KitButton(
                tr(fa, 'ثبت قطعی', 'Post'),
                key: const Key('journal-edit.save'),
                primary: true,
                busy: _busy,
                onPressed: _busy || debit != credit || debit == 0
                    ? null
                    : _save,
              ),
            ],
    );
  }
}

// ---------------- Inventory ----------------

String _movementLabel(bool fa, String kind) => switch (kind) {
  'opening' => tr(fa, 'افتتاحیه', 'Opening'),
  'adjust_receipt' => tr(fa, 'رسید انبار', 'Stock receipt'),
  'adjust_issue' => tr(fa, 'حواله انبار', 'Stock issue'),
  'transfer_in' => tr(fa, 'انتقال (ورود)', 'Transfer in'),
  'transfer_out' => tr(fa, 'انتقال (خروج)', 'Transfer out'),
  'void' => tr(fa, 'ابطال سند', 'Void'),
  _ => docKindLabel(fa, kind),
};

/// Product search sheet for the stock forms («جست‌وجوی کالا»). Returns the
/// chosen product id, or null when dismissed.
Future<int?> showProductPicker(BuildContext context, List<DbRow> products) {
  final fa = context.fa;
  var query = '';
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Kit.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final s = normalizeForSearch(query.trim());
        final rows = products.where((p) {
          if (s.isEmpty) return true;
          return normalizeForSearch(rs(p, 'name')).contains(s) ||
              rs(p, 'sku').contains(query.trim()) ||
              rs(p, 'barcode').contains(query.trim());
        }).toList();
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                children: [
                  KitH2(tr(fa, 'جست‌وجوی کالا', 'Find product')),
                  KitSearch(
                    fieldKey: const Key('product-picker.search'),
                    hint: tr(
                      fa,
                      'نام، کد یا بارکد کالا',
                      'Name, SKU or barcode',
                    ),
                    onChanged: (v) => setSheet(() => query = v),
                  ),
                  if (rows.isEmpty)
                    EmptyState(
                      faText: 'کالایی پیدا نشد.',
                      enText: 'No product found.',
                    ),
                  for (final p in rows)
                    KitRecord(
                      key: Key('product-picker.option.${ri(p, 'id')}'),
                      title: rs(p, 'name'),
                      subtitle: [
                        rs(p, 'sku'),
                        rs(p, 'barcode'),
                      ].where((e) => e.isNotEmpty).join(' · '),
                      onTap: () => Navigator.pop(ctx, ri(p, 'id')),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Scans a barcode / QR and returns the id of the product whose barcode
/// or SKU matches it, showing an error when none does.
Future<int?> scanProductId(BuildContext context, List<DbRow> products) async {
  final fa = context.fa;
  final code = await scanCode(context);
  if (code == null || code.trim().isEmpty || !context.mounted) return null;
  final c = code.trim();
  for (final p in products) {
    if (rs(p, 'barcode') == c) return ri(p, 'id');
  }
  for (final p in products) {
    if (rs(p, 'sku').isNotEmpty && rs(p, 'sku') == c) return ri(p, 'id');
  }
  showError(
    context,
    tr(fa, 'کالایی با این کد پیدا نشد.', 'No product with this code.'),
  );
  return null;
}

/// The kit `.pair` «اسکن بارکد / QR» · «جست‌وجوی کالا» used by the stock
/// forms.
class StockProductPair extends StatelessWidget {
  const StockProductPair({
    super.key,
    required this.keyPrefix,
    required this.onScan,
    required this.onSearch,
  });
  final String keyPrefix;
  final VoidCallback? onScan;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPair(
      KitButton(
        tr(fa, 'اسکن بارکد / QR', 'Scan barcode / QR'),
        key: Key('$keyPrefix.scan'),
        icon: 'scan',
        onPressed: onScan,
      ),
      KitButton(
        tr(fa, 'جست‌وجوی کالا', 'Find product'),
        key: Key('$keyPrefix.find-product'),
        icon: 'search',
        onPressed: onSearch,
      ),
    );
  }
}

class InventoryPage extends StatelessWidget {
  const InventoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return _KitListPage(
      title: tr(fa, 'موجودی انبار', 'Inventory'),
      keyPrefix: 'inventory',
      primaryLabel: tr(fa, 'تعدیل موجودی', 'Adjust stock'),
      primaryKey: const Key('inventory.adjust'),
      onPrimary: () => context.push('/stock-adjust'),
      filters: [
        ('low', tr(fa, 'کم‌موجودی', 'Low stock')),
        ('out', tr(fa, 'ناموجود', 'Out of stock')),
      ],
      csvKey: const Key('inventory.export-csv'),
      csvName: 'helium-inventory',
      csvHeader: [
        tr(fa, 'کالا', 'Product'),
        tr(fa, 'موجودی', 'Quantity'),
        tr(fa, 'ارزش (ریال)', 'Value (IRR)'),
      ],
      emptyFa: 'موجودی‌ای ثبت نشده است.',
      emptyEn: 'No stock recorded yet.',
      load: (context) async {
        final f = _Fmt(context);
        final rows = await context.app.repo.inventory();
        final seen = <int>{};
        return [
          for (final r in rows)
            () {
              final pid = ri(r, 'product_id');
              final first = seen.add(pid);
              final qty = ri(r, 'qty_milli');
              final min = ri(r, 'low_stock_milli');
              final low = min > 0 && qty <= min;
              final unitCost = qty == 0
                  ? 0
                  : mulDivRound(ri(r, 'value'), 1000, qty);
              final unit = rs(r, 'product_unit');
              return _Row(
                key: first ? Key('inventory.open.$pid') : null,
                title: rs(r, 'product_name'),
                subtitle: '${rs(r, 'warehouse_name')} · ${f.q0(qty)}',
                status: f.m0(ri(r, 'value')),
                search: rs(r, 'warehouse_name'),
                amount: ri(r, 'value'),
                tags: {if (low) 'low', if (qty <= 0) 'out'},
                kv: [
                  (tr(fa, 'کالا', 'Product'), rs(r, 'product_name')),
                  (tr(fa, 'انبار', 'Warehouse'), rs(r, 'warehouse_name')),
                  (tr(fa, 'موجودی', 'On hand'), '${f.q0(qty)} $unit'),
                  (tr(fa, 'حداقل', 'Minimum'), f.q(min)),
                  (tr(fa, 'بهای واحد', 'Unit cost'), f.m(unitCost)),
                  (tr(fa, 'ارزش موجودی', 'Stock value'), f.m0(ri(r, 'value'))),
                ],
                onTap: () => context.push('/kardex/$pid'),
                csv: [
                  '${rs(r, 'product_name')} — ${rs(r, 'warehouse_name')}',
                  formatQty(qty, fa: false),
                  ri(r, 'value'),
                ],
              );
            }(),
        ];
      },
    );
  }
}

/// Stock card of one product (kit: stock-ledger.html).
class KardexPage extends StatelessWidget {
  const KardexPage({super.key, required this.productId});
  final int productId;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return _KitListPage(
      title: tr(fa, 'کاردکس کالا', 'Stock card'),
      keyPrefix: 'kardex',
      filters: [('in', tr(fa, 'ورود', 'In')), ('out', tr(fa, 'خروج', 'Out'))],
      sorts: const [_Sort.newest, _Sort.oldest],
      csvKey: const Key('kardex.export-csv'),
      csvName: 'helium-kardex-$productId',
      csvHeader: [
        tr(fa, 'تاریخ', 'Date'),
        tr(fa, 'سند', 'Document'),
        tr(fa, 'تغییر مقدار', 'Qty change'),
        tr(fa, 'مانده', 'Balance'),
        tr(fa, 'تغییر ارزش (ریال)', 'Value change (IRR)'),
      ],
      emptyFa: 'گردش انباری برای این کالا نیست.',
      emptyEn: 'No stock movements for this product.',
      load: (context) async {
        final f = _Fmt(context);
        final repo = context.app.repo;
        final product = await repo.product(productId);
        final rows = await repo.kardex(productId);
        final unit = product == null ? '' : rs(product, 'unit');
        var qty = 0;
        final out = <_Row>[];
        for (final m in rows) {
          final delta = ri(m, 'qty_delta_milli');
          qty += delta;
          final unitCost = delta == 0
              ? 0
              : mulDivRound(ri(m, 'value_delta').abs(), 1000, delta.abs());
          final kind = _movementLabel(fa, rs(m, 'kind'));
          final docId = m['document_id'];
          out.add(
            _Row(
              title: f.d(rs(m, 'date')),
              subtitle: '$kind · ${f.q0(delta.abs())}',
              status: f.m(unitCost),
              search:
                  '${rs(m, 'warehouse_name')} ${product == null ? '' : rs(product, 'name')}',
              date: '${rs(m, 'date')}#${'${ri(m, 'id')}'.padLeft(9, '0')}',
              amount: ri(m, 'value_delta'),
              tags: {if (delta > 0) 'in', if (delta < 0) 'out'},
              kv: [
                (tr(fa, 'تاریخ', 'Date'), f.d(rs(m, 'date'))),
                (tr(fa, 'سند', 'Document'), kind),
                (tr(fa, 'انبار', 'Warehouse'), rs(m, 'warehouse_name')),
                (tr(fa, 'ورود', 'In'), delta > 0 ? f.q0(delta) : '—'),
                (tr(fa, 'خروج', 'Out'), delta < 0 ? f.q0(-delta) : '—'),
                (tr(fa, 'مانده', 'Balance'), '${f.q0(qty)} $unit'),
                (tr(fa, 'بهای واحد', 'Unit cost'), f.m(unitCost)),
              ],
              onTap: docId == null
                  ? null
                  : () => context.push('/document/${ri(m, 'document_id')}'),
              csv: [
                rs(m, 'date'),
                rs(m, 'kind'),
                formatQty(delta, fa: false),
                formatQty(qty, fa: false),
                ri(m, 'value_delta'),
              ],
            ),
          );
        }
        return out.reversed.toList();
      },
    );
  }
}

class StockAdjustPage extends StatefulWidget {
  const StockAdjustPage({super.key});

  @override
  State<StockAdjustPage> createState() => _StockAdjustPageState();
}

class _StockAdjustPageState extends State<StockAdjustPage> {
  String _kind = 'receipt';
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _products = const [];
  List<DbRow> _warehouses = const [];
  int? _productId;
  int? _warehouseId;
  final _qty = TextEditingController();
  final _unitCost = TextEditingController();
  final _date = TextEditingController(text: todayIso());
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = context.app;
      _products = (await app.repo.products())
          .where((p) => !rb(p, 'is_service'))
          .toList();
      _warehouses = await app.repo.warehouses();
      if (_warehouses.isNotEmpty) _warehouseId = ri(_warehouses.first, 'id');
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _qty.dispose();
    _unitCost.dispose();
    _date.dispose();
    _note.dispose();
    super.dispose();
  }

  void _selectProduct(int? id) {
    if (id == null) return;
    setState(() {
      _productId = id;
      if (_unitCost.text.trim().isEmpty) {
        for (final p in _products) {
          if (ri(p, 'id') == id && ri(p, 'purchase_price') > 0) {
            final v = context.app.toman
                ? ri(p, 'purchase_price') ~/ 10
                : ri(p, 'purchase_price');
            if (!context.app.toman || ri(p, 'purchase_price') % 10 == 0) {
              _unitCost.text = '$v';
            }
          }
        }
      }
    });
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    if (_productId == null || _warehouseId == null) {
      showError(
        context,
        tr(fa, 'کالا و انبار را انتخاب کنید.', 'Select product and warehouse.'),
      );
      return;
    }
    if (!isValidIsoDate(_date.text.trim())) {
      showError(context, tr(fa, 'تاریخ نامعتبر است.', 'Invalid date.'));
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.stockAdjust(
        kind: _kind,
        productId: _productId!,
        warehouseId: _warehouseId!,
        qtyMilli: parseQty(_qty.text) ?? 0,
        unitCost: parseMoney(_unitCost.text, toman: app.toman) ?? 0,
        date: _date.text.trim(),
        note: _note.text.trim(),
      );
      app.bump();
      if (mounted) context.pop();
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
      title: tr(fa, 'تعدیل / رسید و حواله', 'Stock adjustment'),
      bottomNav: const DocumentsNavBar(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات گردش', 'Movement details'),
                children: [
                  KitSelect<int>(
                    fieldKey: const Key('stock-adjust.warehouse'),
                    label: tr(fa, 'انبار', 'Warehouse'),
                    value: _warehouseId,
                    items: [
                      for (final w in _warehouses) (ri(w, 'id'), rs(w, 'name')),
                    ],
                    onChanged: (v) => setState(() => _warehouseId = v),
                  ),
                  KitSelect<String>(
                    fieldKey: const Key('stock-adjust.kind'),
                    label: tr(fa, 'نوع گردش', 'Movement type'),
                    value: _kind,
                    items: [
                      ('receipt', tr(fa, 'رسید (افزایش)', 'Receipt (in)')),
                      ('issue', tr(fa, 'حواله (کاهش)', 'Issue (out)')),
                      ('opening', tr(fa, 'موجودی افتتاحیه', 'Opening stock')),
                    ],
                    onChanged: (v) => setState(() => _kind = v ?? 'receipt'),
                  ),
                  KitField(
                    label: tr(fa, 'علت', 'Reason'),
                    hint: tr(fa, 'علت', 'Reason'),
                    controller: _note,
                    fieldKey: const Key('stock-adjust.note'),
                  ),
                  KitSelect<int>(
                    key: ValueKey('stock-adjust.product.$_productId'),
                    fieldKey: const Key('stock-adjust.product'),
                    label: tr(fa, 'کالا', 'Product'),
                    value: _productId,
                    items: [
                      for (final p in _products) (ri(p, 'id'), rs(p, 'name')),
                    ],
                    onChanged: _selectProduct,
                  ),
                  KitField(
                    label: tr(fa, 'تعداد', 'Quantity'),
                    hint: tr(fa, 'تعداد', 'Quantity'),
                    controller: _qty,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    ltr: true,
                    fieldKey: const Key('stock-adjust.qty'),
                  ),
                  if (_kind != 'issue')
                    KitField(
                      label:
                          '${tr(fa, 'بهای واحد', 'Unit cost')} (${currencyUnit(fa, context.app.toman)})',
                      hint: tr(fa, 'بهای واحد', 'Unit cost'),
                      controller: _unitCost,
                      keyboardType: TextInputType.number,
                      ltr: true,
                      fieldKey: const Key('stock-adjust.unit-cost'),
                    ),
                  KitField(
                    label: tr(fa, 'تاریخ', 'Date'),
                    hint: 'YYYY-MM-DD',
                    controller: _date,
                    ltr: true,
                    fieldKey: const Key('stock-adjust.date'),
                  ),
                ],
              ),
              StockProductPair(
                keyPrefix: 'stock-adjust',
                onScan: () async =>
                    _selectProduct(await scanProductId(context, _products)),
                onSearch: () async =>
                    _selectProduct(await showProductPicker(context, _products)),
              ),
              KitButton(
                tr(fa, 'ثبت قطعی', 'Post'),
                key: const Key('stock-adjust.save'),
                primary: true,
                busy: _busy,
                onPressed: _busy ? null : _save,
              ),
            ],
    );
  }
}

class StockTransferPage extends StatefulWidget {
  const StockTransferPage({super.key});

  @override
  State<StockTransferPage> createState() => _StockTransferPageState();
}

class _StockTransferPageState extends State<StockTransferPage> {
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _products = const [];
  List<DbRow> _warehouses = const [];
  int? _productId;
  int? _fromId;
  int? _toId;
  final _qty = TextEditingController();
  final _date = TextEditingController(text: todayIso());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = context.app;
      _products = (await app.repo.products())
          .where((p) => !rb(p, 'is_service'))
          .toList();
      _warehouses = await app.repo.warehouses();
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _qty.dispose();
    _date.dispose();
    super.dispose();
  }

  void _selectProduct(int? id) {
    if (id != null) setState(() => _productId = id);
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    if (_productId == null || _fromId == null || _toId == null) {
      showError(
        context,
        tr(
          fa,
          'کالا و انبارها را انتخاب کنید.',
          'Select product and warehouses.',
        ),
      );
      return;
    }
    if (!isValidIsoDate(_date.text.trim())) {
      showError(context, tr(fa, 'تاریخ نامعتبر است.', 'Invalid date.'));
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.stockTransfer(
        productId: _productId!,
        fromWarehouseId: _fromId!,
        toWarehouseId: _toId!,
        qtyMilli: parseQty(_qty.text) ?? 0,
        date: _date.text.trim(),
      );
      app.bump();
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final warehouses = [
      for (final w in _warehouses) (ri(w, 'id'), rs(w, 'name')),
    ];
    return KitPage(
      title: tr(fa, 'انتقال انبار', 'Stock transfer'),
      bottomNav: const DocumentsNavBar(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات گردش', 'Movement details'),
                children: [
                  KitSelect<int>(
                    fieldKey: const Key('stock-transfer.from'),
                    label: tr(fa, 'انبار', 'Warehouse'),
                    value: _fromId,
                    items: warehouses,
                    onChanged: (v) => setState(() => _fromId = v),
                  ),
                  KitSelect<int>(
                    fieldKey: const Key('stock-transfer.to'),
                    label: tr(fa, 'انبار مقصد', 'Destination warehouse'),
                    value: _toId,
                    items: warehouses,
                    onChanged: (v) => setState(() => _toId = v),
                  ),
                  KitSelect<int>(
                    key: ValueKey('stock-transfer.product.$_productId'),
                    fieldKey: const Key('stock-transfer.product'),
                    label: tr(fa, 'کالا', 'Product'),
                    value: _productId,
                    items: [
                      for (final p in _products) (ri(p, 'id'), rs(p, 'name')),
                    ],
                    onChanged: _selectProduct,
                  ),
                  KitField(
                    label: tr(fa, 'تعداد', 'Quantity'),
                    hint: tr(fa, 'تعداد', 'Quantity'),
                    controller: _qty,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    ltr: true,
                    fieldKey: const Key('stock-transfer.qty'),
                  ),
                  KitField(
                    label: tr(fa, 'تاریخ', 'Date'),
                    hint: 'YYYY-MM-DD',
                    controller: _date,
                    ltr: true,
                    fieldKey: const Key('stock-transfer.date'),
                  ),
                ],
              ),
              StockProductPair(
                keyPrefix: 'stock-transfer',
                onScan: () async =>
                    _selectProduct(await scanProductId(context, _products)),
                onSearch: () async =>
                    _selectProduct(await showProductPicker(context, _products)),
              ),
              KitButton(
                tr(fa, 'ثبت قطعی', 'Post'),
                key: const Key('stock-transfer.save'),
                primary: true,
                busy: _busy,
                onPressed: _busy ? null : _save,
              ),
            ],
    );
  }
}
