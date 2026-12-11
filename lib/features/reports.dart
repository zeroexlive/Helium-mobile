import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:go_router/go_router.dart';

import '../core/export.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import 'catalog.dart' show docKindLabel;
import 'treasury.dart' show paymentKindLabel;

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
    'ledger' => tr(fa, 'دفتر کل', 'General ledger'),
    'cashflow' => tr(fa, 'گردش نقدینگی', 'Cash flow'),
    'returns' => tr(fa, 'گزارش مرجوعی', 'Returns'),
    _ => kind,
  };

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final csv = <List<Object?>>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(_title(fa)),
        actions: [
          if (kind != 'ledger')
            IconButton(
              key: Key('report.$kind.export-csv'),
              tooltip: tr(fa, 'خروجی CSV', 'Export CSV'),
              icon: const KitIcon('download'),
              onPressed: () => _exportCsv(context),
            ),
        ],
      ),
      body: AsyncView<List<Widget>>(
        future: () => _rows(context, csv),
        builder: (context, rows) => ListView(
          padding: const EdgeInsets.all(16),
          children: rows.isEmpty
              ? [
                  EmptyState(
                    faText: 'داده‌ای برای گزارش نیست.',
                    enText: 'No data for this report.',
                  ),
                ]
              : rows,
        ),
      ),
    );
  }

  /// Exports every row of the report (not just the visible viewport)
  /// recomputed from the database, with exact integer IRR amounts.
  Future<void> _exportCsv(BuildContext context) async {
    final fa = context.fa;
    try {
      final csv = <List<Object?>>[];
      await _rows(context, csv);
      if (csv.isEmpty) {
        if (context.mounted) {
          showOk(context, 'داده‌ای برای خروجی نیست.', 'Nothing to export.');
        }
        return;
      }
      final rows = <List<Object?>>[
        [
          tr(fa, 'عنوان', 'Title'),
          tr(fa, 'جزئیات', 'Details'),
          tr(fa, 'مبلغ (ریال)', 'Amount (IRR)'),
        ],
        ...csv,
      ];
      await shareBytes(
        csvBytes(rows),
        fileName: 'helium-report-$kind-${todayIso()}.csv',
        mimeType: 'text/csv',
      );
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Widget _line(
    List<List<Object?>> csv,
    String title,
    int minor, {
    String subtitle = '',
    bool bold = false,
  }) {
    csv.add([title, subtitle, minor]);
    return Card(
      child: ListTile(
        title: Text(
          title,
          style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
        trailing: MoneyText(
          minor,
          style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
      ),
    );
  }

  Future<List<Widget>> _rows(
    BuildContext context,
    List<List<Object?>> csv,
  ) async {
    final fa = context.fa;
    final app = context.app;
    final repo = app.repo;
    switch (kind) {
      case 'contacts':
        final rows = await repo.contactBalances();
        return rows
            .where((r) => ri(r, 'receivable') != 0 || ri(r, 'payable') != 0)
            .map(
              (r) => _line(csv, 
                rs(r, 'name'),
                ri(r, 'receivable') - ri(r, 'payable'),
                subtitle:
                    '${tr(fa, 'دریافتنی', 'Receivable')}: ${formatMoney(ri(r, 'receivable'), fa: fa, toman: app.toman)} • '
                    '${tr(fa, 'پرداختنی', 'Payable')}: ${formatMoney(ri(r, 'payable'), fa: fa, toman: app.toman)}',
              ),
            )
            .toList();
      case 'sales':
      case 'returns':
        final rows = await repo.documentSummary();
        return rows
            .where(
              (r) => kind == 'sales'
                  ? !rs(r, 'kind').contains('return')
                  : rs(r, 'kind').contains('return'),
            )
            .map(
              (r) => _line(csv, 
                docKindLabel(fa, rs(r, 'kind')),
                ri(r, 'total'),
                subtitle:
                    '${formatInt(ri(r, 'cnt'), fa: fa)} ${tr(fa, 'سند', 'documents')}',
              ),
            )
            .toList();
      case 'stock':
        final rows = await repo.inventory();
        final total = rows.fold(0, (a, r) => a + ri(r, 'value'));
        return [
          _line(csv, 
            tr(fa, 'ارزش کل موجودی', 'Total stock value'),
            total,
            bold: true,
          ),
          ...rows.map(
            (r) => _line(csv, 
              '${rs(r, 'product_name')} — ${rs(r, 'warehouse_name')}',
              ri(r, 'value'),
              subtitle:
                  '${formatQty(ri(r, 'qty_milli'), fa: fa)} ${rs(r, 'product_unit')}',
            ),
          ),
        ];
      case 'profit':
        final tb = await repo.trialBalance();
        var revenue = 0;
        var expense = 0;
        final out = <Widget>[];
        for (final r in tb) {
          final net = ri(r, 'debit') - ri(r, 'credit');
          if (rs(r, 'grp') == 'درآمد') {
            revenue -= net;
            if (net != 0) out.add(_line(csv, rs(r, 'name'), -net));
          } else if (rs(r, 'grp') == 'هزینه') {
            expense += net;
            if (net != 0) out.add(_line(csv, rs(r, 'name'), net));
          }
        }
        out.add(
          _line(csv, 
            tr(fa, 'سود (زیان) خالص', 'Net profit (loss)'),
            revenue - expense,
            bold: true,
          ),
        );
        return out;
      case 'balance':
        final tb = await repo.trialBalance();
        var assets = 0;
        var liabilities = 0;
        var equity = 0;
        var retained = 0;
        for (final r in tb) {
          final net = ri(r, 'debit') - ri(r, 'credit');
          switch (rs(r, 'grp')) {
            case 'دارایی':
              assets += net;
            case 'بدهی':
              liabilities -= net;
            case 'حقوق مالکانه':
              equity -= net;
            case 'درآمد':
              retained -= net;
            case 'هزینه':
              retained -= net;
          }
        }
        return [
          _line(csv, tr(fa, 'دارایی‌ها', 'Assets'), assets, bold: true),
          _line(csv, tr(fa, 'بدهی‌ها', 'Liabilities'), liabilities),
          _line(csv, tr(fa, 'حقوق مالکانه', 'Equity'), equity),
          _line(csv, tr(fa, 'سود انباشته دوره', 'Retained earnings'), retained),
          _line(csv, 
            tr(fa, 'جمع بدهی و حقوق مالکانه', 'Liabilities + equity'),
            liabilities + equity + retained,
            bold: true,
          ),
        ];
      case 'trial':
        final tb = await repo.trialBalance();
        var debit = 0;
        var credit = 0;
        final out = <Widget>[];
        for (final r in tb) {
          debit += ri(r, 'debit');
          credit += ri(r, 'credit');
          if (ri(r, 'debit') == 0 && ri(r, 'credit') == 0) continue;
          out.add(
            _line(csv, 
              '${rs(r, 'code')} ${rs(r, 'name')}',
              ri(r, 'debit') - ri(r, 'credit'),
              subtitle:
                  '${tr(fa, 'بدهکار', 'Debit')}: ${formatMoney(ri(r, 'debit'), fa: fa, toman: app.toman)} • '
                  '${tr(fa, 'بستانکار', 'Credit')}: ${formatMoney(ri(r, 'credit'), fa: fa, toman: app.toman)}',
            ),
          );
        }
        out.add(_line(csv, tr(fa, 'جمع بدهکار', 'Total debit'), debit, bold: true));
        out.add(
          _line(csv, tr(fa, 'جمع بستانکار', 'Total credit'), credit, bold: true),
        );
        return out;
      case 'ledger':
        final accounts = await repo.accounts();
        return accounts
            .map(
              (a) => Card(
                child: ListTile(
                  key: Key('report.ledger.${rs(a, 'code')}'),
                  title: Text('${rs(a, 'code')} ${rs(a, 'name')}'),
                  subtitle: Text(rs(a, 'grp')),
                  trailing: KitIcon('chevron'),
                  onTap: () => context.push('/ledger/${rs(a, 'code')}'),
                ),
              ),
            )
            .toList();
      case 'cashflow':
        final rows = await repo.cashFlow();
        return rows
            .map(
              (r) => _line(csv, 
                paymentKindLabel(fa, rs(r, 'kind')),
                ri(r, 'total'),
                subtitle:
                    '${formatInt(ri(r, 'cnt'), fa: fa)} ${tr(fa, 'عملیات', 'operations')}',
              ),
            )
            .toList();
      default:
        return const [];
    }
  }
}

class LedgerPage extends StatelessWidget {
  const LedgerPage({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text('${tr(fa, 'دفتر کل', 'Ledger')} $code')),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.ledgerForAccount(code),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'گردشی برای این حساب نیست.',
              enText: 'No movements for this account.',
            );
          }
          var running = 0;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final r = rows[i];
              running += ri(r, 'debit') - ri(r, 'credit');
              return Card(
                child: ListTile(
                  title: Text(rs(r, 'note')),
                  subtitle: Text(
                    [
                      formatDate(rs(r, 'date'), fa: fa, jalali: app.jalali),
                      rs(r, 'contact_name'),
                      '${tr(fa, 'بدهکار', 'Debit')}: ${formatMoney(ri(r, 'debit'), fa: fa, toman: app.toman)}',
                      '${tr(fa, 'بستانکار', 'Credit')}: ${formatMoney(ri(r, 'credit'), fa: fa, toman: app.toman)}',
                    ].where((s) => s.isNotEmpty).join(' • '),
                  ),
                  trailing: MoneyText(running),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------- Accounting ----------------

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'کدینگ حساب‌ها', 'Chart of accounts'))),
      body: AsyncView<List<DbRow>>(
        future: () async {
          final tb = await app.repo.trialBalance();
          return tb;
        },
        builder: (context, rows) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final a = rows[i];
            return Card(
              child: ListTile(
                key: Key('accounts.open.${rs(a, 'code')}'),
                title: Text('${rs(a, 'code')} — ${rs(a, 'name')}'),
                subtitle: Text(rs(a, 'grp')),
                trailing: MoneyText(
                  ri(a, 'debit') - ri(a, 'credit'),
                  signed: true,
                ),
                onTap: () => context.push('/ledger/${rs(a, 'code')}'),
              ),
            );
          },
        ),
      ),
    );
  }
}

class JournalsPage extends StatelessWidget {
  const JournalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'اسناد حسابداری', 'Journal entries'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('journal.new'),
        onPressed: () => context.push('/journal-edit'),
        icon: KitIcon('plus'),
        label: Text(tr(fa, 'سند دستی', 'Manual journal')),
      ),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.journals(),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'سند حسابداری‌ای نیست.',
              enText: 'No journal entries yet.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final j = rows[i];
              return Card(
                child: ListTile(
                  key: Key('journal.open.${ri(j, 'id')}'),
                  title: Text(rs(j, 'note')),
                  subtitle: Text(
                    formatDate(rs(j, 'date'), fa: fa, jalali: app.jalali),
                  ),
                  trailing: MoneyText(ri(j, 'total')),
                  onTap: () => context.push('/journal/${ri(j, 'id')}'),
                ),
              );
            },
          );
        },
      ),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'جزئیات سند حسابداری', 'Journal detail')),
      ),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.journalLines(id),
        builder: (context, rows) => ListView(
          padding: const EdgeInsets.all(16),
          children: rows
              .map(
                (l) => Card(
                  child: ListTile(
                    title: Text(
                      '${rs(l, 'account_code')} — ${rs(l, 'account_name')}',
                    ),
                    subtitle: Text(
                      [
                        rs(l, 'contact_name'),
                        rs(l, 'cash_name'),
                      ].where((s) => s.isNotEmpty).join(' • '),
                    ),
                    trailing: MoneyText(
                      ri(l, 'debit') != 0 ? ri(l, 'debit') : -ri(l, 'credit'),
                      signed: true,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ),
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
  final debit = TextEditingController(text: '0');
  final credit = TextEditingController(text: '0');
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

  Future<void> _save() async {
    final app = context.app;
    final lines = <(String, int, int)>[];
    for (final l in _lines) {
      if (l.code == null) continue;
      lines.add((
        l.code!,
        parseMoney(l.debit.text, toman: app.toman) ?? 0,
        parseMoney(l.credit.text, toman: app.toman) ?? 0,
      ));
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
    final app = context.app;
    var debit = 0;
    var credit = 0;
    for (final l in _lines) {
      debit += parseMoney(l.debit.text, toman: app.toman) ?? 0;
      credit += parseMoney(l.credit.text, toman: app.toman) ?? 0;
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'سند حسابداری دستی', 'Manual journal')),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFieldX(
                  controller: _date,
                  labelFa: 'تاریخ (YYYY-MM-DD)',
                  labelEn: 'Date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
                TextFieldX(
                  controller: _note,
                  labelFa: 'شرح سند',
                  labelEn: 'Description',
                ),
                ..._lines.asMap().entries.map((entry) {
                  final i = entry.key;
                  final l = entry.value;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          DropdownButtonFormField<String>(
                            key: Key('journal-edit.line.$i.account'),
                            initialValue: l.code,
                            decoration: InputDecoration(
                              labelText: tr(fa, 'حساب', 'Account'),
                            ),
                            items: _accounts
                                .map(
                                  (a) => DropdownMenuItem<String>(
                                    value: rs(a, 'code'),
                                    child: Text(
                                      '${rs(a, 'code')} ${rs(a, 'name')}',
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => l.code = v),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFieldX(
                                  controller: l.debit,
                                  labelFa: 'بدهکار',
                                  labelEn: 'Debit',
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFieldX(
                                  controller: l.credit,
                                  labelFa: 'بستانکار',
                                  labelEn: 'Credit',
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              IconButton(
                                key: Key('journal-edit.line.$i.remove'),
                                icon: KitIcon('close'),
                                onPressed: _lines.length <= 2
                                    ? null
                                    : () => setState(
                                        () => _lines.removeAt(i).dispose(),
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                OutlinedButton.icon(
                  key: const Key('journal-edit.add-line'),
                  onPressed: () => setState(() => _lines.add(_JournalLine())),
                  icon: KitIcon('plus'),
                  label: Text(tr(fa, 'افزودن ردیف', 'Add line')),
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    title: Text(
                      debit == credit && debit > 0
                          ? tr(fa, 'سند تراز است', 'Journal balances')
                          : tr(fa, 'سند تراز نیست', 'Journal does not balance'),
                    ),
                    subtitle: Text(
                      '${tr(fa, 'بدهکار', 'Debit')}: ${formatMoney(debit, fa: fa, toman: app.toman)} • '
                      '${tr(fa, 'بستانکار', 'Credit')}: ${formatMoney(credit, fa: fa, toman: app.toman)}',
                    ),
                  ),
                ),
                FilledButton(
                  key: const Key('journal-edit.save'),
                  onPressed: _busy || debit != credit || debit == 0
                      ? null
                      : _save,
                  child: Text(tr(fa, 'ثبت سند', 'Post journal')),
                ),
              ],
            ),
    );
  }
}

// ---------------- Inventory ----------------

class InventoryPage extends StatelessWidget {
  const InventoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'موجودی انبار', 'Inventory'))),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.inventory(),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'موجودی‌ای ثبت نشده است.',
              enText: 'No stock recorded yet.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final r = rows[i];
              final low =
                  ri(r, 'low_stock_milli') > 0 &&
                  ri(r, 'qty_milli') <= ri(r, 'low_stock_milli');
              return Card(
                child: ListTile(
                  key: Key('inventory.open.${ri(r, 'product_id')}'),
                  leading: CircleAvatar(child: KitIcon(low ? 'info' : 'box')),
                  title: Text(rs(r, 'product_name')),
                  subtitle: Text(
                    '${rs(r, 'warehouse_name')} • ${formatQty(ri(r, 'qty_milli'), fa: fa)} ${rs(r, 'product_unit')}${low ? ' • ${tr(fa, 'کم‌موجود', 'Low stock')}' : ''}',
                  ),
                  trailing: MoneyText(ri(r, 'value')),
                  onTap: () => context.push('/kardex/${ri(r, 'product_id')}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class KardexPage extends StatelessWidget {
  const KardexPage({super.key, required this.productId});
  final int productId;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'کاردکس کالا', 'Stock card'))),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.kardex(productId),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'گردش انباری برای این کالا نیست.',
              enText: 'No stock movements for this product.',
            );
          }
          var qty = 0;
          var value = 0;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final m = rows[i];
              qty += ri(m, 'qty_delta_milli');
              value += ri(m, 'value_delta');
              return Card(
                child: ListTile(
                  title: Text(rs(m, 'kind')),
                  subtitle: Text(
                    '${formatDate(rs(m, 'date'), fa: fa, jalali: app.jalali)} • ${rs(m, 'warehouse_name')} • '
                    '${tr(fa, 'تغییر', 'Change')}: ${formatQty(ri(m, 'qty_delta_milli'), fa: fa)}',
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatQty(qty, fa: fa),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      MoneyText(value),
                    ],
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
  final _unitCost = TextEditingController(text: '0');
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

  Future<void> _save() async {
    final app = context.app;
    if (_productId == null || _warehouseId == null) {
      showError(
        context,
        tr(
          context.fa,
          'کالا و انبار را انتخاب کنید.',
          'Select product and warehouse.',
        ),
      );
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
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'تعدیل / رسید و حواله', 'Stock adjustment')),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SegmentedButton<String>(
                  key: const Key('stock-adjust.kind'),
                  segments: [
                    ButtonSegment(
                      value: 'receipt',
                      label: Text(tr(fa, 'رسید', 'Receipt')),
                    ),
                    ButtonSegment(
                      value: 'issue',
                      label: Text(tr(fa, 'حواله', 'Issue')),
                    ),
                    ButtonSegment(
                      value: 'opening',
                      label: Text(tr(fa, 'افتتاحیه', 'Opening')),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => setState(() => _kind = s.first),
                ),
                const SizedBox(height: 16),
                RowPicker(
                  key: const Key('stock-adjust.product'),
                  labelFa: 'کالا',
                  labelEn: 'Product',
                  rows: _products,
                  value: _productId,
                  onChanged: (v) => setState(() => _productId = v),
                ),
                RowPicker(
                  key: const Key('stock-adjust.warehouse'),
                  labelFa: 'انبار',
                  labelEn: 'Warehouse',
                  rows: _warehouses,
                  value: _warehouseId,
                  onChanged: (v) => setState(() => _warehouseId = v),
                ),
                TextFieldX(
                  key: const Key('stock-adjust.qty'),
                  controller: _qty,
                  labelFa: 'مقدار',
                  labelEn: 'Quantity',
                  keyboardType: TextInputType.number,
                ),
                if (_kind != 'issue')
                  TextFieldX(
                    controller: _unitCost,
                    labelFa: 'بهای واحد',
                    labelEn: 'Unit cost',
                    keyboardType: TextInputType.number,
                  ),
                TextFieldX(
                  controller: _date,
                  labelFa: 'تاریخ (YYYY-MM-DD)',
                  labelEn: 'Date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
                TextFieldX(
                  controller: _note,
                  labelFa: 'توضیح',
                  labelEn: 'Note',
                ),
                FilledButton(
                  key: const Key('stock-adjust.save'),
                  onPressed: _busy ? null : _save,
                  child: Text(tr(fa, 'ثبت', 'Record')),
                ),
              ],
            ),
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

  Future<void> _save() async {
    final app = context.app;
    if (_productId == null || _fromId == null || _toId == null) {
      showError(
        context,
        tr(
          context.fa,
          'کالا و انبارها را انتخاب کنید.',
          'Select product and warehouses.',
        ),
      );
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
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'انتقال انبار', 'Stock transfer'))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RowPicker(
                  key: const Key('stock-transfer.product'),
                  labelFa: 'کالا',
                  labelEn: 'Product',
                  rows: _products,
                  value: _productId,
                  onChanged: (v) => setState(() => _productId = v),
                ),
                RowPicker(
                  key: const Key('stock-transfer.from'),
                  labelFa: 'انبار مبدأ',
                  labelEn: 'From warehouse',
                  rows: _warehouses,
                  value: _fromId,
                  onChanged: (v) => setState(() => _fromId = v),
                ),
                RowPicker(
                  key: const Key('stock-transfer.to'),
                  labelFa: 'انبار مقصد',
                  labelEn: 'To warehouse',
                  rows: _warehouses,
                  value: _toId,
                  onChanged: (v) => setState(() => _toId = v),
                ),
                TextFieldX(
                  key: const Key('stock-transfer.qty'),
                  controller: _qty,
                  labelFa: 'مقدار',
                  labelEn: 'Quantity',
                  keyboardType: TextInputType.number,
                ),
                TextFieldX(
                  controller: _date,
                  labelFa: 'تاریخ (YYYY-MM-DD)',
                  labelEn: 'Date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
                FilledButton(
                  key: const Key('stock-transfer.save'),
                  onPressed: _busy ? null : _save,
                  child: Text(tr(fa, 'ثبت انتقال', 'Record transfer')),
                ),
              ],
            ),
    );
  }
}
