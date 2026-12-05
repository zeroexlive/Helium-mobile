import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';

String paymentKindLabel(bool fa, String kind) => switch (kind) {
  'receipt' => tr(fa, 'دریافت', 'Receipt'),
  'payment' => tr(fa, 'پرداخت', 'Payment'),
  'transfer' => tr(fa, 'انتقال وجه', 'Transfer'),
  'expense' => tr(fa, 'هزینه', 'Expense'),
  'income' => tr(fa, 'درآمد', 'Income'),
  _ => kind,
};

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'دریافت و پرداخت', 'Receipts & payments')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('payments.new'),
        onPressed: () => context.push('/payment-edit/receipt'),
        icon: const Icon(Icons.add),
        label: Text(tr(fa, 'عملیات جدید', 'New operation')),
      ),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.payments(),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'عملیات خزانه‌ای ثبت نشده است.',
              enText: 'No treasury operations yet.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final p = rows[i];
              return Card(
                child: ListTile(
                  key: Key('payments.open.${ri(p, 'id')}'),
                  leading: const CircleAvatar(child: Icon(Icons.payments)),
                  title: Text(
                    '${paymentKindLabel(fa, rs(p, 'kind'))}${rs(p, 'category').isEmpty ? '' : ' — ${rs(p, 'category')}'}',
                  ),
                  subtitle: Text(
                    [
                      rs(p, 'contact_name'),
                      rs(p, 'cash_name'),
                      if (rs(p, 'to_cash_name').isNotEmpty)
                        '→ ${rs(p, 'to_cash_name')}',
                      formatDate(rs(p, 'date'), fa: fa, jalali: app.jalali),
                    ].where((s) => s.isNotEmpty).join(' • '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(ri(p, 'amount')),
                      IconButton(
                        key: Key('payments.delete.${ri(p, 'id')}'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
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
                          } catch (e) {
                            if (context.mounted) showError(context, e);
                          }
                        },
                      ),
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

class PaymentEditPage extends StatefulWidget {
  const PaymentEditPage({super.key, required this.kind});
  final String kind;

  @override
  State<PaymentEditPage> createState() => _PaymentEditPageState();
}

class _PaymentEditPageState extends State<PaymentEditPage> {
  late String _kind = widget.kind;
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _contacts = const [];
  List<DbRow> _cash = const [];
  int? _contactId;
  int? _cashId;
  int? _toCashId;
  final _amount = TextEditingController();
  final _date = TextEditingController(text: todayIso());
  final _reference = TextEditingController();
  final _category = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = context.app;
      _contacts = await app.repo.contacts();
      _cash = await app.repo.cashAccounts();
      if (_cash.isNotEmpty) _cashId = ri(_cash.first, 'id');
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _date.dispose();
    _reference.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final amount = parseMoney(_amount.text, toman: app.toman);
    if (amount == null || amount <= 0) {
      showError(
        context,
        tr(context.fa, 'مبلغ معتبر وارد کنید.', 'Enter a valid amount.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.recordPayment(
        kind: _kind,
        amount: amount,
        date: _date.text.trim(),
        contactId: _contactId,
        cashAccountId: _cashId,
        toCashAccountId: _toCashId,
        reference: _reference.text.trim(),
        category: _category.text.trim(),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          tr(fa, 'ثبت دریافت یا پرداخت', 'Record treasury operation'),
        ),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final k in [
                      'receipt',
                      'payment',
                      'transfer',
                      'expense',
                      'income',
                    ])
                      ChoiceChip(
                        key: Key('payment-edit.kind.$k'),
                        label: Text(paymentKindLabel(fa, k)),
                        selected: _kind == k,
                        onSelected: (_) => setState(() => _kind = k),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_kind == 'receipt' || _kind == 'payment')
                  RowPicker(
                    key: const Key('payment-edit.contact'),
                    labelFa: 'شخص',
                    labelEn: 'Contact',
                    rows: _contacts,
                    value: _contactId,
                    onChanged: (v) => setState(() => _contactId = v),
                  ),
                RowPicker(
                  key: const Key('payment-edit.cash'),
                  labelFa: _kind == 'transfer' ? 'صندوق مبدأ' : 'صندوق / بانک',
                  labelEn: _kind == 'transfer' ? 'From account' : 'Cash / bank',
                  rows: _cash,
                  value: _cashId,
                  onChanged: (v) => setState(() => _cashId = v),
                ),
                if (_kind == 'transfer')
                  RowPicker(
                    key: const Key('payment-edit.to-cash'),
                    labelFa: 'صندوق مقصد',
                    labelEn: 'To account',
                    rows: _cash,
                    value: _toCashId,
                    onChanged: (v) => setState(() => _toCashId = v),
                  ),
                TextFieldX(
                  key: const Key('payment-edit.amount'),
                  controller: _amount,
                  labelFa:
                      'مبلغ (${app.toman ? tr(fa, 'تومان', 'Toman') : tr(fa, 'ریال', 'IRR')})',
                  labelEn: 'Amount (${app.toman ? 'Toman' : 'IRR'})',
                  keyboardType: TextInputType.number,
                ),
                TextFieldX(
                  controller: _date,
                  labelFa: 'تاریخ (YYYY-MM-DD)',
                  labelEn: 'Date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
                if (_kind == 'expense' || _kind == 'income')
                  TextFieldX(
                    controller: _category,
                    labelFa: 'دسته‌بندی',
                    labelEn: 'Category',
                  ),
                TextFieldX(
                  controller: _reference,
                  labelFa: 'مرجع / توضیح',
                  labelEn: 'Reference / note',
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('payment-edit.save'),
                  onPressed: _busy ? null : _save,
                  child: Text(tr(fa, 'ثبت', 'Record')),
                ),
              ],
            ),
    );
  }
}

// ---------------- Cheques ----------------

class ChequesPage extends StatelessWidget {
  const ChequesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'چک‌ها', 'Cheques'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('cheques.new'),
        onPressed: () => context.push('/cheque-edit'),
        icon: const Icon(Icons.add),
        label: Text(tr(fa, 'چک جدید', 'New cheque')),
      ),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.cheques(),
        builder: (context, rows) {
          if (rows.isEmpty) {
            return EmptyState(
              faText: 'چکی ثبت نشده است.',
              enText: 'No cheques yet.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final ch = rows[i];
              final status = rs(ch, 'status');
              return Card(
                child: ListTile(
                  key: Key('cheques.open.${ri(ch, 'id')}'),
                  leading: const CircleAvatar(
                    child: Icon(Icons.account_balance_wallet_outlined),
                  ),
                  title: Text(
                    '${rs(ch, 'kind') == 'received' ? tr(fa, 'چک دریافتی', 'Received cheque') : tr(fa, 'چک پرداختی', 'Issued cheque')} ${rs(ch, 'number')}',
                  ),
                  subtitle: Text(
                    [
                      rs(ch, 'contact_name'),
                      rs(ch, 'bank'),
                      '${tr(fa, 'سررسید', 'Due')}: ${formatDate(rs(ch, 'due_date'), fa: fa, jalali: app.jalali)}',
                      chequeStatusLabel(fa, status),
                    ].where((s) => s.isNotEmpty).join(' • '),
                  ),
                  trailing: MoneyText(ri(ch, 'amount')),
                  onTap: status == 'pending'
                      ? () => _transitionSheet(context, ch)
                      : null,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _transitionSheet(BuildContext context, DbRow ch) async {
    final fa = context.fa;
    final app = context.app;
    final cash = await app.repo.cashAccounts();
    if (!context.mounted) return;
    int? cashId = cash.isEmpty ? null : ri(cash.first, 'id');
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${tr(fa, 'چک', 'Cheque')} ${rs(ch, 'number')}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                RowPicker(
                  labelFa: 'صندوق / بانک تسویه',
                  labelEn: 'Settlement account',
                  rows: cash,
                  value: cashId,
                  onChanged: (v) => setState(() => cashId = v),
                ),
                FilledButton(
                  key: const Key('cheque.clear'),
                  onPressed: () async {
                    try {
                      await app.repo.chequeTransition(
                        ri(ch, 'id'),
                        'clear',
                        cashAccountId: cashId,
                      );
                      app.bump();
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      if (ctx.mounted) showError(ctx, e);
                    }
                  },
                  child: Text(tr(fa, 'وصول / پاس شدن', 'Clear')),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('cheque.bounce'),
                  onPressed: () async {
                    try {
                      await app.repo.chequeTransition(ri(ch, 'id'), 'bounce');
                      app.bump();
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      if (ctx.mounted) showError(ctx, e);
                    }
                  },
                  child: Text(tr(fa, 'برگشت خوردن', 'Bounce')),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('cheque.cancel'),
                  onPressed: () async {
                    try {
                      await app.repo.chequeTransition(ri(ch, 'id'), 'cancel');
                      app.bump();
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      if (ctx.mounted) showError(ctx, e);
                    }
                  },
                  child: Text(tr(fa, 'لغو چک', 'Cancel cheque')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String chequeStatusLabel(bool fa, String status) => switch (status) {
  'pending' => tr(fa, 'در جریان', 'Pending'),
  'cleared' => tr(fa, 'وصول‌شده', 'Cleared'),
  'bounced' => tr(fa, 'برگشتی', 'Bounced'),
  'cancelled' => tr(fa, 'لغوشده', 'Cancelled'),
  _ => status,
};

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
  final _number = TextEditingController();
  final _bank = TextEditingController();
  final _amount = TextEditingController();
  final _due = TextEditingController(text: todayIso());
  final _date = TextEditingController(text: todayIso());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _contacts = await context.app.repo.contacts();
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _number.dispose();
    _bank.dispose();
    _amount.dispose();
    _due.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    if (_contactId == null) {
      showError(
        context,
        tr(context.fa, 'شخص را انتخاب کنید.', 'Select a contact.'),
      );
      return;
    }
    final amount = parseMoney(_amount.text, toman: app.toman);
    if (amount == null || amount <= 0) {
      showError(
        context,
        tr(context.fa, 'مبلغ معتبر وارد کنید.', 'Enter a valid amount.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.recordCheque(
        kind: _kind,
        contactId: _contactId!,
        number: _number.text,
        bank: _bank.text,
        amount: amount,
        dueDate: _due.text.trim(),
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
      appBar: AppBar(title: Text(tr(fa, 'ثبت چک', 'Record cheque'))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SegmentedButton<String>(
                  key: const Key('cheque-edit.kind'),
                  segments: [
                    ButtonSegment(
                      value: 'received',
                      label: Text(tr(fa, 'دریافتی', 'Received')),
                    ),
                    ButtonSegment(
                      value: 'issued',
                      label: Text(tr(fa, 'پرداختی', 'Issued')),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => setState(() => _kind = s.first),
                ),
                const SizedBox(height: 16),
                RowPicker(
                  key: const Key('cheque-edit.contact'),
                  labelFa: 'شخص',
                  labelEn: 'Contact',
                  rows: _contacts,
                  value: _contactId,
                  onChanged: (v) => setState(() => _contactId = v),
                ),
                TextFieldX(
                  key: const Key('cheque-edit.number'),
                  controller: _number,
                  labelFa: 'شماره چک',
                  labelEn: 'Cheque number',
                  textDirection: TextDirection.ltr,
                ),
                TextFieldX(controller: _bank, labelFa: 'بانک', labelEn: 'Bank'),
                TextFieldX(
                  key: const Key('cheque-edit.amount'),
                  controller: _amount,
                  labelFa: 'مبلغ',
                  labelEn: 'Amount',
                  keyboardType: TextInputType.number,
                ),
                TextFieldX(
                  controller: _date,
                  labelFa: 'تاریخ ثبت (YYYY-MM-DD)',
                  labelEn: 'Record date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
                TextFieldX(
                  controller: _due,
                  labelFa: 'سررسید (YYYY-MM-DD)',
                  labelEn: 'Due date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
                FilledButton(
                  key: const Key('cheque-edit.save'),
                  onPressed: _busy ? null : _save,
                  child: Text(tr(fa, 'ثبت چک', 'Record cheque')),
                ),
              ],
            ),
    );
  }
}
