import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_assets.dart';
import '../widgets/kit_ui.dart';

/// Treasury screens, matching kit pages payments / payment-edit /
/// cheques / cheque-edit / cash-transfer / expenses / expense-edit.
/// All values are real repository data; no sample rows.

String paymentKindLabel(bool fa, String kind) => switch (kind) {
  'receipt' => tr(fa, 'دریافت', 'Receipt'),
  'payment' => tr(fa, 'پرداخت', 'Payment'),
  'transfer' => tr(fa, 'انتقال وجه', 'Transfer'),
  'expense' => tr(fa, 'هزینه', 'Expense'),
  'income' => tr(fa, 'درآمد', 'Income'),
  _ => kind,
};

String chequeStatusLabel(bool fa, String status) => switch (status) {
  'pending' => tr(fa, 'در جریان', 'Pending'),
  'cleared' => tr(fa, 'وصول‌شده', 'Cleared'),
  'bounced' => tr(fa, 'برگشتی', 'Bounced'),
  'cancelled' => tr(fa, 'لغوشده', 'Cancelled'),
  _ => status,
};

String _chequeKindLabel(bool fa, String kind) => kind == 'received'
    ? tr(fa, 'دریافتی', 'Received')
    : tr(fa, 'پرداختی', 'Issued');

// ---------------------------------------------------------------------------
// Shared private pieces
// ---------------------------------------------------------------------------

/// The kit `.nav` shown at the bottom of every treasury mockup. These
/// screens are pushed above the shell, so no item is active; tapping
/// one returns to that shell branch.
class _TreasuryNav extends StatelessWidget {
  const _TreasuryNav();

  static const _routes = [
    '/home',
    '/operations',
    '/reports',
    '/inventory',
    '/account',
  ];

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitBottomNav(
      index: -1,
      onTap: (i) => context.go(_routes[i]),
      items: [
        KitNavItem(tr(fa, 'خانه', 'Home'), 'dashboard'),
        KitNavItem(tr(fa, 'عملیات', 'Operations'), 'more'),
        KitNavItem(tr(fa, 'گزارش‌ها', 'Reports'), 'chart'),
        KitNavItem(tr(fa, 'انبار', 'Inventory'), 'box'),
        KitNavItem(tr(fa, 'حساب من', 'My Account'), 'user'),
      ],
    );
  }
}

String _money(BuildContext context, int minor) {
  final app = context.app;
  return formatMoney(minor, fa: app.fa, toman: app.toman);
}

String _date(BuildContext context, String iso) {
  final app = context.app;
  return formatDate(iso, fa: app.fa, jalali: app.jalali);
}

String _isoOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

bool _matches(String query, List<Object?> fields) {
  final q = normalizeForSearch(query.trim());
  if (q.isEmpty) return true;
  return fields.any((f) => f != null && normalizeForSearch('$f').contains(q));
}

/// Bottom sheet listing options; returns the chosen value or null.
Future<String?> _pickOption(
  BuildContext context, {
  required String title,
  required List<(String, String)> options,
  required String current,
  List<Widget> extra = const [],
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KitH2(title),
            const SizedBox(height: 4),
            for (final (v, l) in options)
              KitRecord(
                key: Key('treasury.option.$v'),
                title: l,
                status: v == current ? '✓' : null,
                showChevron: false,
                onTap: () => Navigator.pop(ctx, v),
              ),
            ...extra,
          ],
        ),
      ),
    ),
  );
}

/// Date input: shows the date in the user's calendar, edits via picker,
/// keeps ISO for the repository.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.iso,
    required this.onChanged,
    this.fieldKey,
  });
  final String label;
  final String iso;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return KitField(
      key: ValueKey('date-$label-$iso'),
      fieldKey: fieldKey,
      label: label,
      initialValue: _date(context, iso),
      readOnly: true,
      suffix: Padding(
        padding: const EdgeInsets.all(12),
        child: KitIcon('calendar', size: 20, color: Kit.mutedOf(context)),
      ),
      onTap: () async {
        final initial = DateTime.tryParse(iso) ?? DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(1990),
          lastDate: DateTime(2100),
        );
        if (picked != null) onChanged(_isoOf(picked));
      },
    );
  }
}

Widget _unitSuffix(BuildContext context) {
  final app = context.app;
  return Padding(
    padding: const EdgeInsetsDirectional.only(end: 12, top: 14),
    child: Text(
      app.toman ? tr(app.fa, 'تومان', 'Toman') : tr(app.fa, 'ریال', 'IRR'),
      style: TextStyle(fontSize: 12, color: Kit.mutedOf(context)),
    ),
  );
}

/// Search + primary "new" button + chips (همه · فیلتر · مرتب‌سازی),
/// the header block shared by every treasury list mockup.
List<Widget> _listHead(
  BuildContext context, {
  required String prefix,
  required TextEditingController search,
  required VoidCallback onSearch,
  required String newLabel,
  required VoidCallback onNew,
  required bool filtered,
  required bool sorted,
  required VoidCallback onAll,
  required VoidCallback onFilter,
  required VoidCallback onSort,
}) {
  final fa = context.fa;
  return [
    KitSearch(
      fieldKey: Key('$prefix.search'),
      hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
      controller: search,
      onChanged: (_) => onSearch(),
    ),
    KitButton(
      newLabel,
      key: Key('$prefix.new'),
      icon: 'plus',
      primary: true,
      onPressed: onNew,
    ),
    KitChips([
      KitChip(
        tr(fa, 'همه', 'All'),
        key: Key('$prefix.chip-all'),
        selected: !filtered && !sorted,
        onTap: onAll,
      ),
      KitChip(
        tr(fa, 'فیلتر', 'Filter'),
        key: Key('$prefix.chip-filter'),
        selected: filtered,
        onTap: onFilter,
      ),
      KitChip(
        tr(fa, 'مرتب‌سازی', 'Sort'),
        key: Key('$prefix.chip-sort'),
        selected: sorted,
        onTap: onSort,
      ),
    ]),
  ];
}

List<DbRow> _sortRows(
  List<DbRow> rows,
  String sort, {
  required String dateField,
  bool dateAscDefault = false,
}) {
  final list = [...rows];
  int byDate(DbRow a, DbRow b) {
    final c = rs(a, dateField).compareTo(rs(b, dateField));
    return c != 0 ? c : ri(a, 'id').compareTo(ri(b, 'id'));
  }

  switch (sort) {
    case 'newest':
      list.sort((a, b) => byDate(b, a));
    case 'oldest':
      list.sort(byDate);
    case 'amount-desc':
      list.sort((a, b) => ri(b, 'amount').compareTo(ri(a, 'amount')));
    case 'amount-asc':
      list.sort((a, b) => ri(a, 'amount').compareTo(ri(b, 'amount')));
    default:
      list.sort(dateAscDefault ? byDate : (a, b) => byDate(b, a));
  }
  return list;
}

List<(String, String)> _sortOptions(bool fa, {bool due = false}) => [
  ('', tr(fa, 'پیش‌فرض', 'Default')),
  (
    'newest',
    due ? tr(fa, 'دورترین سررسید', 'Latest due') : tr(fa, 'جدیدترین', 'Newest'),
  ),
  (
    'oldest',
    due
        ? tr(fa, 'نزدیک‌ترین سررسید', 'Earliest due')
        : tr(fa, 'قدیمی‌ترین', 'Oldest'),
  ),
  ('amount-desc', tr(fa, 'بیشترین مبلغ', 'Highest amount')),
  ('amount-asc', tr(fa, 'کمترین مبلغ', 'Lowest amount')),
];

String _accountOf(DbRow p) {
  final from = rs(p, 'cash_name');
  final to = rs(p, 'to_cash_name');
  if (to.isEmpty) return from;
  return '$from ← $to';
}

Future<void> _deletePayment(BuildContext context, DbRow p) async {
  final app = context.app;
  final ok = await confirmDialog(
    context,
    actionId: 'payments.delete',
    titleFa: 'حذف عملیات؟',
    titleEn: 'Delete operation?',
    bodyFa: 'سند برگشتی ثبت می‌شود.',
    bodyEn: 'A reversal journal is posted.',
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  try {
    await app.repo.deletePayment(ri(p, 'id'));
    app.bump();
    if (context.mounted) Navigator.of(context).maybePop();
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Record actions sheet (delete posts a reversal journal).
Future<void> _paymentActions(BuildContext context, DbRow p) {
  final fa = context.fa;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KitH2(
              '${paymentKindLabel(fa, rs(p, 'kind'))} · ${_money(ctx, ri(p, 'amount'))}',
            ),
            if (rs(p, 'reference').isNotEmpty)
              KitKV(
                tr(fa, 'شماره پیگیری / یادداشت', 'Reference / note'),
                rs(p, 'reference'),
              ),
            KitButton(
              tr(fa, 'حذف عملیات', 'Delete operation'),
              key: Key('payments.delete.${ri(p, 'id')}'),
              icon: 'close',
              danger: true,
              onPressed: () => _deletePayment(ctx, p),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// payments.html
// ---------------------------------------------------------------------------

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key});

  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  final _search = TextEditingController();
  String _kind = '';
  String _sort = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter() async {
    final fa = context.fa;
    final v = await _pickOption(
      context,
      title: tr(fa, 'فیلتر', 'Filter'),
      current: _kind,
      options: [
        ('', tr(fa, 'همه انواع', 'All kinds')),
        for (final k in ['receipt', 'payment', 'transfer', 'expense', 'income'])
          (k, paymentKindLabel(fa, k)),
      ],
      extra: [
        const SizedBox(height: 8),
        KitSectionHead(tr(fa, 'صفحات مرتبط', 'Related screens')),
        Builder(
          builder: (ctx) => KitRecord(
            key: const Key('payments.open-expenses'),
            leadingIcon: 'wallet',
            title: tr(fa, 'هزینه و درآمد', 'Expenses & income'),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ExpensesPage()),
              );
            },
          ),
        ),
        Builder(
          builder: (ctx) => KitRecord(
            key: const Key('payments.open-transfer'),
            leadingIcon: 'arrow',
            title: tr(fa, 'انتقال وجه', 'Cash transfer'),
            divider: false,
            onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CashTransferPage(),
                ),
              );
            },
          ),
        ),
      ],
    );
    if (v != null && mounted) setState(() => _kind = v);
  }

  Future<void> _sortSheet() async {
    final v = await _pickOption(
      context,
      title: tr(context.fa, 'مرتب‌سازی', 'Sort'),
      current: _sort,
      options: _sortOptions(context.fa),
    );
    if (v != null && mounted) setState(() => _sort = v);
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'دریافت و پرداخت', 'Receipts & payments'),
      bottomNav: const _TreasuryNav(),
      children: [
        ..._listHead(
          context,
          prefix: 'payments',
          search: _search,
          onSearch: () => setState(() {}),
          newLabel: tr(fa, 'دریافت / پرداخت جدید', 'New receipt / payment'),
          onNew: () => context.push('/payment-edit/receipt'),
          filtered: _kind.isNotEmpty,
          sorted: _sort.isNotEmpty,
          onAll: () => setState(() {
            _kind = '';
            _sort = '';
            _search.clear();
          }),
          onFilter: _filter,
          onSort: _sortSheet,
        ),
        AsyncView<List<DbRow>>(
          future: () => app.repo.payments(kind: _kind),
          builder: (context, all) {
            final rows = _sortRows(
              all
                  .where(
                    (p) => _matches(_search.text, [
                      'P-${ri(p, 'id')}',
                      rs(p, 'contact_name'),
                      rs(p, 'cash_name'),
                      rs(p, 'to_cash_name'),
                      rs(p, 'reference'),
                      rs(p, 'category'),
                      paymentKindLabel(fa, rs(p, 'kind')),
                      ri(p, 'amount'),
                    ]),
                  )
                  .toList(),
              _sort,
              dateField: 'date',
            );
            if (rows.isEmpty) {
              return EmptyState(
                faText: 'عملیات خزانه‌ای ثبت نشده است.',
                enText: 'No treasury operations yet.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final p in rows) _PaymentCard(p)],
            );
          },
        ),
      ],
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard(this.p);
  final DbRow p;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final number = 'P-${ri(p, 'id')}';
    final date = _date(context, rs(p, 'date'));
    final person = rs(p, 'contact_name');
    final account = _accountOf(p);
    return KitSection(
      children: [
        KitRecord(
          key: Key('payments.open.${ri(p, 'id')}'),
          title: number,
          subtitle: [date, person].where((s) => s.isNotEmpty).join(' · '),
          status: account,
          showChevron: false,
          onTap: () => _paymentActions(context, p),
        ),
        KitKV(tr(fa, 'شماره', 'Number'), number),
        KitKV(tr(fa, 'تاریخ', 'Date'), date),
        KitKV(tr(fa, 'شخص', 'Contact'), person.isEmpty ? '—' : person),
        KitKV(tr(fa, 'نوع', 'Type'), paymentKindLabel(fa, rs(p, 'kind'))),
        KitKV(tr(fa, 'مبلغ', 'Amount'), _money(context, ri(p, 'amount'))),
        KitKV(tr(fa, 'حساب', 'Account'), account.isEmpty ? '—' : account),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// payment-edit.html  (route /payment-edit/:kind)
// ---------------------------------------------------------------------------

/// Route entry for /payment-edit/:kind. receipt/payment show the
/// payment-edit mockup; expense/income show expense-edit; transfer
/// shows cash-transfer.
class PaymentEditPage extends StatelessWidget {
  const PaymentEditPage({super.key, required this.kind});
  final String kind;

  @override
  Widget build(BuildContext context) => switch (kind) {
    'expense' || 'income' => ExpenseEditPage(kind: kind),
    'transfer' => const CashTransferPage(),
    _ => _ReceiptPaymentForm(kind: kind == 'payment' ? 'payment' : 'receipt'),
  };
}

class _ReceiptPaymentForm extends StatefulWidget {
  const _ReceiptPaymentForm({required this.kind});
  final String kind;

  @override
  State<_ReceiptPaymentForm> createState() => _ReceiptPaymentFormState();
}

class _ReceiptPaymentFormState extends State<_ReceiptPaymentForm> {
  late String _kind = widget.kind;
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _contacts = const [];
  List<DbRow> _cash = const [];
  List<DbRow> _sales = const [];
  List<DbRow> _purchases = const [];
  int? _contactId;
  int? _cashId;
  int? _documentId;
  String _dateIso = todayIso();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = context.app;
      try {
        _contacts = await app.repo.contacts();
        _cash = await app.repo.cashAccounts();
        _sales = await app.repo.documents('sale');
        _purchases = await app.repo.documents('purchase');
      } catch (e) {
        if (mounted) showError(context, e);
      }
      if (_cash.isNotEmpty) _cashId = ri(_cash.first, 'id');
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  List<DbRow> get _documents {
    if (_contactId == null) return const [];
    final src = _kind == 'receipt' ? _sales : _purchases;
    return src
        .where(
          (d) =>
              (d['contact_id'] as num?)?.toInt() == _contactId &&
              rs(d, 'status') != 'void' &&
              rs(d, 'status') != 'draft',
        )
        .toList();
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    if (_contactId == null) {
      showError(context, tr(fa, 'شخص را انتخاب کنید.', 'Select a contact.'));
      return;
    }
    final amount = parseMoney(_amount.text, toman: app.toman);
    if (amount == null || amount <= 0) {
      showError(
        context,
        tr(fa, 'مبلغ معتبر وارد کنید.', 'Enter a valid amount.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.recordPayment(
        kind: _kind,
        amount: amount,
        date: _dateIso,
        contactId: _contactId,
        cashAccountId: _cashId,
        documentId: _documentId,
        reference: _reference.text.trim(),
        // The note becomes the journal description.
        category: _note.text.trim(),
      );
      app.bump();
      if (mounted) Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final docs = _documents;
    final docIds = docs.map((d) => ri(d, 'id')).toSet();
    return KitPage(
      title: tr(fa, 'ثبت دریافت یا پرداخت', 'Record receipt or payment'),
      bottomNav: const _TreasuryNav(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات اصلی', 'Main details'),
                children: [
                  KitSelect<String>(
                    fieldKey: const Key('payment-edit.kind'),
                    label: tr(fa, 'نوع', 'Type'),
                    value: _kind,
                    items: [
                      ('receipt', paymentKindLabel(fa, 'receipt')),
                      ('payment', paymentKindLabel(fa, 'payment')),
                    ],
                    onChanged: (v) => setState(() {
                      _kind = v ?? 'receipt';
                      _documentId = null;
                    }),
                  ),
                  KitSelect<int>(
                    fieldKey: const Key('payment-edit.contact'),
                    label: tr(fa, 'شخص', 'Contact'),
                    value: _contactId,
                    items: [
                      for (final c in _contacts) (ri(c, 'id'), rs(c, 'name')),
                    ],
                    onChanged: (v) => setState(() {
                      _contactId = v;
                      _documentId = null;
                    }),
                  ),
                  KitField(
                    fieldKey: const Key('payment-edit.amount'),
                    label: tr(fa, 'مبلغ', 'Amount'),
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    suffix: _unitSuffix(context),
                  ),
                  KitSelect<int>(
                    fieldKey: const Key('payment-edit.cash'),
                    label: tr(fa, 'حساب', 'Account'),
                    value: _cashId,
                    items: [
                      for (final c in _cash) (ri(c, 'id'), rs(c, 'name')),
                    ],
                    onChanged: (v) => setState(() => _cashId = v),
                  ),
                  KitSelect<int>(
                    key: ValueKey('payment-edit.document.$_kind.$_contactId'),
                    fieldKey: const Key('payment-edit.document'),
                    label: tr(fa, 'فاکتور مرتبط', 'Related invoice'),
                    value: docIds.contains(_documentId) ? _documentId : null,
                    items: [
                      for (final d in docs)
                        (
                          ri(d, 'id'),
                          '${rs(d, 'number')} · ${_money(context, ri(d, 'total'))}',
                        ),
                    ],
                    onChanged: docs.isEmpty
                        ? null
                        : (v) => setState(() => _documentId = v),
                  ),
                  _DateField(
                    fieldKey: const Key('payment-edit.date'),
                    label: tr(fa, 'تاریخ', 'Date'),
                    iso: _dateIso,
                    onChanged: (v) => setState(() => _dateIso = v),
                  ),
                  KitField(
                    fieldKey: const Key('payment-edit.reference'),
                    label: tr(fa, 'شماره پیگیری', 'Tracking number'),
                    controller: _reference,
                    ltr: true,
                  ),
                  KitField(
                    fieldKey: const Key('payment-edit.note'),
                    label: tr(fa, 'یادداشت', 'Note'),
                    controller: _note,
                  ),
                ],
              ),
              KitButton(
                tr(fa, 'ثبت سند', 'Record voucher'),
                key: const Key('payment-edit.save'),
                primary: true,
                busy: _busy,
                onPressed: _save,
              ),
            ],
    );
  }
}

// ---------------------------------------------------------------------------
// cash-transfer.html
// ---------------------------------------------------------------------------

class CashTransferPage extends StatefulWidget {
  const CashTransferPage({super.key});

  @override
  State<CashTransferPage> createState() => _CashTransferPageState();
}

class _CashTransferPageState extends State<CashTransferPage> {
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _cash = const [];
  int? _fromId;
  int? _toId;
  String _dateIso = todayIso();
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        _cash = await context.app.repo.cashAccounts();
      } catch (e) {
        if (mounted) showError(context, e);
      }
      if (_cash.isNotEmpty) _fromId = ri(_cash.first, 'id');
      if (_cash.length > 1) _toId = ri(_cash[1], 'id');
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    final amount = parseMoney(_amount.text, toman: app.toman);
    if (amount == null || amount <= 0) {
      showError(
        context,
        tr(fa, 'مبلغ معتبر وارد کنید.', 'Enter a valid amount.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.recordPayment(
        kind: 'transfer',
        amount: amount,
        date: _dateIso,
        cashAccountId: _fromId,
        toCashAccountId: _toId,
        reference: _note.text.trim(),
      );
      app.bump();
      if (mounted) Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final items = [for (final c in _cash) (ri(c, 'id'), rs(c, 'name'))];
    return KitPage(
      title: tr(fa, 'انتقال وجه', 'Cash transfer'),
      bottomNav: const _TreasuryNav(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات اصلی', 'Main details'),
                children: [
                  KitSelect<int>(
                    fieldKey: const Key('payment-edit.cash'),
                    label: tr(fa, 'حساب مبدأ', 'From account'),
                    value: _fromId,
                    items: items,
                    onChanged: (v) => setState(() => _fromId = v),
                  ),
                  KitSelect<int>(
                    fieldKey: const Key('payment-edit.to-cash'),
                    label: tr(fa, 'حساب مقصد', 'To account'),
                    value: _toId,
                    items: items,
                    onChanged: (v) => setState(() => _toId = v),
                  ),
                  KitField(
                    fieldKey: const Key('payment-edit.amount'),
                    label: tr(fa, 'مبلغ', 'Amount'),
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    suffix: _unitSuffix(context),
                  ),
                  _DateField(
                    fieldKey: const Key('cash-transfer.date'),
                    label: tr(fa, 'تاریخ', 'Date'),
                    iso: _dateIso,
                    onChanged: (v) => setState(() => _dateIso = v),
                  ),
                  KitField(
                    fieldKey: const Key('cash-transfer.note'),
                    label: tr(fa, 'یادداشت', 'Note'),
                    controller: _note,
                  ),
                ],
              ),
              KitButton(
                tr(fa, 'ثبت انتقال', 'Record transfer'),
                key: const Key('payment-edit.save'),
                primary: true,
                busy: _busy,
                onPressed: _save,
              ),
            ],
    );
  }
}

// ---------------------------------------------------------------------------
// expenses.html
// ---------------------------------------------------------------------------

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key});

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  final _search = TextEditingController();
  String _kind = '';
  String _sort = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter() async {
    final fa = context.fa;
    final v = await _pickOption(
      context,
      title: tr(fa, 'فیلتر', 'Filter'),
      current: _kind,
      options: [
        ('', tr(fa, 'هزینه و درآمد', 'Expenses & income')),
        ('expense', paymentKindLabel(fa, 'expense')),
        ('income', paymentKindLabel(fa, 'income')),
      ],
    );
    if (v != null && mounted) setState(() => _kind = v);
  }

  Future<void> _sortSheet() async {
    final v = await _pickOption(
      context,
      title: tr(context.fa, 'مرتب‌سازی', 'Sort'),
      current: _sort,
      options: _sortOptions(context.fa),
    );
    if (v != null && mounted) setState(() => _sort = v);
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'هزینه و درآمد', 'Expenses & income'),
      bottomNav: const _TreasuryNav(),
      children: [
        ..._listHead(
          context,
          prefix: 'expenses',
          search: _search,
          onSearch: () => setState(() {}),
          newLabel: tr(fa, 'ثبت هزینه / درآمد', 'Record expense / income'),
          onNew: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ExpenseEditPage(
                kind: _kind == 'income' ? 'income' : 'expense',
              ),
            ),
          ),
          filtered: _kind.isNotEmpty,
          sorted: _sort.isNotEmpty,
          onAll: () => setState(() {
            _kind = '';
            _sort = '';
            _search.clear();
          }),
          onFilter: _filter,
          onSort: _sortSheet,
        ),
        AsyncView<List<DbRow>>(
          future: () => app.repo.payments(),
          builder: (context, all) {
            final rows = _sortRows(
              all.where((p) {
                final k = rs(p, 'kind');
                if (k != 'expense' && k != 'income') return false;
                if (_kind.isNotEmpty && k != _kind) return false;
                return _matches(_search.text, [
                  rs(p, 'category'),
                  rs(p, 'reference'),
                  rs(p, 'cash_name'),
                  paymentKindLabel(fa, k),
                  ri(p, 'amount'),
                ]);
              }).toList(),
              _sort,
              dateField: 'date',
            );
            if (rows.isEmpty) {
              return EmptyState(
                faText: 'هزینه یا درآمدی ثبت نشده است.',
                enText: 'No expenses or income yet.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final p in rows) _ExpenseCard(p)],
            );
          },
        ),
      ],
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard(this.p);
  final DbRow p;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final date = _date(context, rs(p, 'date'));
    final category = rs(p, 'category');
    final note = rs(p, 'reference');
    final desc = [category, note].where((s) => s.isNotEmpty).join(' — ');
    final kind = paymentKindLabel(fa, rs(p, 'kind'));
    final account = rs(p, 'cash_name');
    return KitSection(
      children: [
        KitRecord(
          key: Key('expenses.open.${ri(p, 'id')}'),
          title: date,
          subtitle: [desc, kind].where((s) => s.isNotEmpty).join(' · '),
          status: account,
          showChevron: false,
          onTap: () => _paymentActions(context, p),
        ),
        KitKV(tr(fa, 'تاریخ', 'Date'), date),
        KitKV(tr(fa, 'شرح', 'Description'), desc.isEmpty ? '—' : desc),
        KitKV(tr(fa, 'نوع', 'Type'), kind),
        KitKV(tr(fa, 'مبلغ', 'Amount'), _money(context, ri(p, 'amount'))),
        KitKV(tr(fa, 'حساب', 'Account'), account.isEmpty ? '—' : account),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// expense-edit.html
// ---------------------------------------------------------------------------

class ExpenseEditPage extends StatefulWidget {
  const ExpenseEditPage({super.key, this.kind = 'expense'});

  /// expense | income
  final String kind;

  @override
  State<ExpenseEditPage> createState() => _ExpenseEditPageState();
}

class _ExpenseEditPageState extends State<ExpenseEditPage> {
  late String _kind = widget.kind == 'income' ? 'income' : 'expense';
  String _category = 'rent';
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _cash = const [];
  int? _cashId;
  String _dateIso = todayIso();
  final _amount = TextEditingController();
  final _note = TextEditingController();

  static String _categoryLabel(bool fa, String c) => switch (c) {
    'rent' => tr(fa, 'اجاره', 'Rent'),
    'shipping' => tr(fa, 'حمل', 'Shipping'),
    _ => tr(fa, 'سایر', 'Other'),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        _cash = await context.app.repo.cashAccounts();
      } catch (e) {
        if (mounted) showError(context, e);
      }
      if (_cash.isNotEmpty) _cashId = ri(_cash.first, 'id');
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    final amount = parseMoney(_amount.text, toman: app.toman);
    if (amount == null || amount <= 0) {
      showError(
        context,
        tr(fa, 'مبلغ معتبر وارد کنید.', 'Enter a valid amount.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.recordPayment(
        kind: _kind,
        amount: amount,
        date: _dateIso,
        cashAccountId: _cashId,
        category: _categoryLabel(fa, _category),
        reference: _note.text.trim(),
      );
      app.bump();
      if (mounted) Navigator.of(context).maybePop();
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
      title: tr(fa, 'ثبت هزینه / درآمد', 'Record expense / income'),
      bottomNav: const _TreasuryNav(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات اصلی', 'Main details'),
                children: [
                  KitSelect<String>(
                    fieldKey: const Key('expense-edit.kind'),
                    label: tr(fa, 'نوع', 'Type'),
                    value: _kind,
                    items: [
                      ('expense', paymentKindLabel(fa, 'expense')),
                      ('income', paymentKindLabel(fa, 'income')),
                    ],
                    onChanged: (v) => setState(() => _kind = v ?? 'expense'),
                  ),
                  KitSelect<String>(
                    fieldKey: const Key('expense-edit.category'),
                    label: tr(fa, 'دسته', 'Category'),
                    value: _category,
                    items: [
                      for (final c in ['rent', 'shipping', 'other'])
                        (c, _categoryLabel(fa, c)),
                    ],
                    onChanged: (v) => setState(() => _category = v ?? 'other'),
                  ),
                  KitField(
                    fieldKey: const Key('payment-edit.amount'),
                    label: tr(fa, 'مبلغ', 'Amount'),
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    suffix: _unitSuffix(context),
                  ),
                  KitSelect<int>(
                    fieldKey: const Key('payment-edit.cash'),
                    label: tr(fa, 'حساب', 'Account'),
                    value: _cashId,
                    items: [
                      for (final c in _cash) (ri(c, 'id'), rs(c, 'name')),
                    ],
                    onChanged: (v) => setState(() => _cashId = v),
                  ),
                  _DateField(
                    fieldKey: const Key('expense-edit.date'),
                    label: tr(fa, 'تاریخ', 'Date'),
                    iso: _dateIso,
                    onChanged: (v) => setState(() => _dateIso = v),
                  ),
                  KitField(
                    fieldKey: const Key('expense-edit.note'),
                    label: tr(fa, 'یادداشت', 'Note'),
                    controller: _note,
                  ),
                ],
              ),
              KitButton(
                tr(fa, 'ثبت سند', 'Record voucher'),
                key: const Key('payment-edit.save'),
                primary: true,
                busy: _busy,
                onPressed: _save,
              ),
            ],
    );
  }
}

// ---------------------------------------------------------------------------
// cheques.html
// ---------------------------------------------------------------------------

class ChequesPage extends StatefulWidget {
  const ChequesPage({super.key});

  @override
  State<ChequesPage> createState() => _ChequesPageState();
}

class _ChequesPageState extends State<ChequesPage> {
  final _search = TextEditingController();
  String _filter = '';
  String _sort = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filterSheet() async {
    final fa = context.fa;
    final v = await _pickOption(
      context,
      title: tr(fa, 'فیلتر', 'Filter'),
      current: _filter,
      options: [
        ('', tr(fa, 'همه چک‌ها', 'All cheques')),
        ('kind:received', _chequeKindLabel(fa, 'received')),
        ('kind:issued', _chequeKindLabel(fa, 'issued')),
        for (final s in ['pending', 'cleared', 'bounced', 'cancelled'])
          ('status:$s', chequeStatusLabel(fa, s)),
      ],
    );
    if (v != null && mounted) setState(() => _filter = v);
  }

  Future<void> _sortSheet() async {
    final v = await _pickOption(
      context,
      title: tr(context.fa, 'مرتب‌سازی', 'Sort'),
      current: _sort,
      options: _sortOptions(context.fa, due: true),
    );
    if (v != null && mounted) setState(() => _sort = v);
  }

  bool _passes(DbRow ch) {
    if (_filter.startsWith('kind:')) {
      return rs(ch, 'kind') == _filter.substring(5);
    }
    if (_filter.startsWith('status:')) {
      return rs(ch, 'status') == _filter.substring(7);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'چک‌ها', 'Cheques'),
      bottomNav: const _TreasuryNav(),
      children: [
        ..._listHead(
          context,
          prefix: 'cheques',
          search: _search,
          onSearch: () => setState(() {}),
          newLabel: tr(fa, 'چک جدید', 'New cheque'),
          onNew: () => context.push('/cheque-edit'),
          filtered: _filter.isNotEmpty,
          sorted: _sort.isNotEmpty,
          onAll: () => setState(() {
            _filter = '';
            _sort = '';
            _search.clear();
          }),
          onFilter: _filterSheet,
          onSort: _sortSheet,
        ),
        AsyncView<List<DbRow>>(
          future: () => app.repo.cheques(),
          builder: (context, all) {
            final rows = _sortRows(
              all
                  .where(_passes)
                  .where(
                    (ch) => _matches(_search.text, [
                      rs(ch, 'number'),
                      rs(ch, 'contact_name'),
                      rs(ch, 'bank'),
                      chequeStatusLabel(fa, rs(ch, 'status')),
                      _chequeKindLabel(fa, rs(ch, 'kind')),
                      ri(ch, 'amount'),
                    ]),
                  )
                  .toList(),
              _sort,
              dateField: 'due_date',
              dateAscDefault: true,
            );
            if (rows.isEmpty) {
              return EmptyState(
                faText: 'چکی ثبت نشده است.',
                enText: 'No cheques yet.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final ch in rows)
                  _ChequeCard(
                    ch,
                    onTap: rs(ch, 'status') == 'pending'
                        ? () => _transitionSheet(context, ch)
                        : null,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _transitionSheet(BuildContext context, DbRow ch) async {
    final fa = context.fa;
    final app = context.app;
    final cash = await app.repo.cashAccounts();
    if (!context.mounted) return;
    int? cashId = cash.isEmpty ? null : ri(cash.first, 'id');
    Future<void> run(BuildContext ctx, String t, {int? cashAccountId}) async {
      try {
        await app.repo.chequeTransition(
          ri(ch, 'id'),
          t,
          cashAccountId: cashAccountId,
        );
        app.bump();
        if (ctx.mounted) Navigator.pop(ctx);
      } catch (e) {
        if (ctx.mounted) showError(ctx, e);
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              16 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KitH2('${tr(fa, 'چک', 'Cheque')} ${rs(ch, 'number')}'),
                const SizedBox(height: 4),
                KitKV(tr(fa, 'شخص', 'Contact'), rs(ch, 'contact_name')),
                KitKV(tr(fa, 'مبلغ', 'Amount'), _money(ctx, ri(ch, 'amount'))),
                KitSelect<int>(
                  label: tr(fa, 'صندوق / بانک تسویه', 'Settlement account'),
                  value: cashId,
                  items: [for (final c in cash) (ri(c, 'id'), rs(c, 'name'))],
                  onChanged: (v) => setState(() => cashId = v),
                ),
                KitButton(
                  tr(fa, 'وصول / پاس شدن', 'Clear'),
                  key: const Key('cheque.clear'),
                  icon: 'check',
                  primary: true,
                  onPressed: () => run(ctx, 'clear', cashAccountId: cashId),
                ),
                KitButton(
                  tr(fa, 'برگشت خوردن', 'Bounce'),
                  key: const Key('cheque.bounce'),
                  icon: 'return',
                  margin: const EdgeInsets.only(bottom: 10),
                  onPressed: () => run(ctx, 'bounce'),
                ),
                KitButton(
                  tr(fa, 'لغو چک', 'Cancel cheque'),
                  key: const Key('cheque.cancel'),
                  icon: 'close',
                  danger: true,
                  margin: EdgeInsets.zero,
                  onPressed: () => run(ctx, 'cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChequeCard extends StatelessWidget {
  const _ChequeCard(this.ch, {this.onTap});
  final DbRow ch;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final number = rs(ch, 'number');
    final person = rs(ch, 'contact_name');
    final kind = _chequeKindLabel(fa, rs(ch, 'kind'));
    final statusKey = rs(ch, 'status');
    final status = chequeStatusLabel(fa, statusKey);
    return KitSection(
      children: [
        KitRecord(
          key: Key('cheques.open.${ri(ch, 'id')}'),
          title: fa ? toFaDigits(number) : number,
          subtitle: [person, kind].where((s) => s.isNotEmpty).join(' · '),
          status: status,
          statusColor: statusKey == 'bounced' || statusKey == 'cancelled'
              ? const Color(0xFFB74242)
              : null,
          showChevron: false,
          onTap: onTap,
        ),
        KitKV(tr(fa, 'شماره', 'Number'), fa ? toFaDigits(number) : number),
        KitKV(tr(fa, 'شخص', 'Contact'), person.isEmpty ? '—' : person),
        KitKV(tr(fa, 'نوع', 'Type'), kind),
        KitKV(tr(fa, 'سررسید', 'Due date'), _date(context, rs(ch, 'due_date'))),
        KitKV(tr(fa, 'مبلغ', 'Amount'), _money(context, ri(ch, 'amount'))),
        KitKV(tr(fa, 'وضعیت', 'Status'), status),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// cheque-edit.html
// ---------------------------------------------------------------------------

class ChequeEditPage extends StatefulWidget {
  const ChequeEditPage({super.key});

  @override
  State<ChequeEditPage> createState() => _ChequeEditPageState();
}

class _ChequeEditPageState extends State<ChequeEditPage> {
  String _kind = 'received';
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _contacts = const [];
  int? _contactId;
  String _dueIso = todayIso();
  final _number = TextEditingController();
  final _bank = TextEditingController();
  final _amount = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        _contacts = await context.app.repo.contacts();
      } catch (e) {
        if (mounted) showError(context, e);
      }
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _number.dispose();
    _bank.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final fa = context.fa;
    if (_contactId == null) {
      showError(context, tr(fa, 'شخص را انتخاب کنید.', 'Select a contact.'));
      return;
    }
    final amount = parseMoney(_amount.text, toman: app.toman);
    if (amount == null || amount <= 0) {
      showError(
        context,
        tr(fa, 'مبلغ معتبر وارد کنید.', 'Enter a valid amount.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.recordCheque(
        kind: _kind,
        contactId: _contactId!,
        number: normalizeDigits(_number.text),
        bank: _bank.text,
        amount: amount,
        dueDate: _dueIso,
        date: todayIso(),
      );
      app.bump();
      if (mounted) Navigator.of(context).maybePop();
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
      title: tr(fa, 'ثبت چک', 'Record cheque'),
      bottomNav: const _TreasuryNav(),
      children: !_loaded
          ? const [
              Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات اصلی', 'Main details'),
                children: [
                  KitSelect<String>(
                    fieldKey: const Key('cheque-edit.kind'),
                    label: tr(fa, 'نوع', 'Type'),
                    value: _kind,
                    items: [
                      ('received', _chequeKindLabel(fa, 'received')),
                      ('issued', _chequeKindLabel(fa, 'issued')),
                    ],
                    onChanged: (v) => setState(() => _kind = v ?? 'received'),
                  ),
                  KitSelect<int>(
                    fieldKey: const Key('cheque-edit.contact'),
                    label: tr(fa, 'شخص', 'Contact'),
                    value: _contactId,
                    items: [
                      for (final c in _contacts) (ri(c, 'id'), rs(c, 'name')),
                    ],
                    onChanged: (v) => setState(() => _contactId = v),
                  ),
                  KitField(
                    fieldKey: const Key('cheque-edit.number'),
                    label: tr(fa, 'شماره چک', 'Cheque number'),
                    controller: _number,
                    keyboardType: TextInputType.number,
                  ),
                  KitField(
                    fieldKey: const Key('cheque-edit.bank'),
                    label: tr(fa, 'بانک', 'Bank'),
                    controller: _bank,
                  ),
                  KitField(
                    fieldKey: const Key('cheque-edit.amount'),
                    label: tr(fa, 'مبلغ', 'Amount'),
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    suffix: _unitSuffix(context),
                  ),
                  _DateField(
                    fieldKey: const Key('cheque-edit.due'),
                    label: tr(fa, 'سررسید', 'Due date'),
                    iso: _dueIso,
                    onChanged: (v) => setState(() => _dueIso = v),
                  ),
                ],
              ),
              KitButton(
                tr(fa, 'ذخیره چک', 'Save cheque'),
                key: const Key('cheque-edit.save'),
                primary: true,
                busy: _busy,
                onPressed: _save,
              ),
            ],
    );
  }
}
