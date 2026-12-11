import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/export.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_assets.dart';
import '../widgets/kit_ui.dart';
import 'documents.dart' show amountDigits, currencyUnit;
import 'invoice_pdf.dart' show pdfTheme;
import 'scanner.dart';
import 'treasury.dart' show CashTransferPage, paymentKindLabel;

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

String docKindLabel(bool fa, String kind) => switch (kind) {
  'sale' => tr(fa, 'فروش', 'Sale'),
  'purchase' => tr(fa, 'خرید', 'Purchase'),
  'sale_return' => tr(fa, 'برگشت از فروش', 'Sale return'),
  'purchase_return' => tr(fa, 'برگشت خرید', 'Purchase return'),
  'quote' => tr(fa, 'پیش‌فاکتور', 'Quote'),
  _ => kind,
};

String docStatusLabel(bool fa, String status) => switch (status) {
  'draft' => tr(fa, 'پیش‌نویس', 'Draft'),
  'posted' => tr(fa, 'ثبت‌شده', 'Posted'),
  'void' => tr(fa, 'باطل‌شده', 'Void'),
  _ => status,
};

String _digits(bool fa, String s) => fa ? toFaDigits(s) : s;

String _orDash(String s) => s.trim().isEmpty ? '—' : s;

String _activeLabel(bool fa, bool archived) =>
    archived ? tr(fa, 'بایگانی', 'Archived') : tr(fa, 'فعال', 'Active');

/// Bottom sheet listing [items]; returns the picked value or null.
Future<T?> _pickOption<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> items,
  required T current,
  String keyPrefix = 'option',
}) {
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          KitH2(title),
          for (final (v, label) in items)
            KitButton(
              label,
              key: Key('$keyPrefix.$v'),
              primary: v == current,
              margin: const EdgeInsets.symmetric(vertical: 6),
              onPressed: () => Navigator.pop(ctx, v),
            ),
        ],
      ),
    ),
  );
}

/// The list header every catalog list shares: search, optional primary
/// button, and the «همه / فیلتر / مرتب‌سازی» chips.
List<Widget> _listHeader(
  BuildContext context, {
  required String prefix,
  required ValueChanged<String> onSearch,
  required bool isDefault,
  required bool filtered,
  required bool sorted,
  required VoidCallback onAll,
  required VoidCallback onFilter,
  required VoidCallback onSort,
  String? newLabel,
  VoidCallback? onNew,
  Widget? afterNew,
}) {
  final fa = context.fa;
  return [
    KitSearch(
      hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
      fieldKey: Key('$prefix.search'),
      onChanged: onSearch,
    ),
    if (newLabel != null)
      KitButton(
        newLabel,
        key: Key('$prefix.new'),
        icon: 'plus',
        primary: true,
        onPressed: onNew,
      ),
    ?afterNew,
    KitChips([
      KitChip(
        tr(fa, 'همه', 'All'),
        key: Key('$prefix.chip-all'),
        selected: isDefault,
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
    ], firstSelected: false),
  ];
}

/// Caches a future per data revision + [key] so rebuilds do not re-query.
class _FutureCache<T> {
  int _rev = -1;
  Object? _key;
  Future<T>? _future;

  Future<T> get(int rev, Object? key, Future<T> Function() load) {
    if (_future == null || rev != _rev || key != _key) {
      _rev = rev;
      _key = key;
      _future = load();
    }
    return _future!;
  }
}

/// Rebuilds on data changes and shows [builder] once [future] resolves.
class _Loaded<T> extends StatelessWidget {
  const _Loaded({
    required this.cache,
    required this.cacheKey,
    required this.load,
    required this.builder,
  });
  final _FutureCache<T> cache;
  final Object? cacheKey;
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) builder;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => FutureBuilder<T>(
        future: cache.get(app.dataRevision, cacheKey, load),
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              faText: 'خطا: ${snap.error}',
              enText: 'Error: ${snap.error}',
            );
          }
          if (!snap.hasData) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return builder(context, snap.data as T);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Contacts (contacts.html)
// ---------------------------------------------------------------------------

String _contactType(bool fa, DbRow c) {
  final cu = rb(c, 'is_customer');
  final su = rb(c, 'is_supplier');
  if (cu && su) return tr(fa, 'هر دو', 'Both');
  if (cu) return tr(fa, 'مشتری', 'Customer');
  if (su) return tr(fa, 'تأمین‌کننده', 'Supplier');
  return '—';
}

/// «۳٬۲۰۰٬۰۰۰ بدهکار» / «… بستانکار» / «۰» from receivable − payable.
String _balanceText(bool fa, bool toman, int net) {
  if (net == 0) return _digits(fa, '0');
  final v = amountDigits(net.abs(), fa: fa, toman: toman);
  return net > 0
      ? '$v ${tr(fa, 'بدهکار', 'Dr')}'
      : '$v ${tr(fa, 'بستانکار', 'Cr')}';
}

typedef _ContactsData = ({List<DbRow> rows, Map<int, int> net});

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  String _search = '';
  String _filter = 'all';
  String _sort = 'name';
  final _cache = _FutureCache<_ContactsData>();

  Future<_ContactsData> _load() async {
    final repo = context.app.repo;
    final rows = await repo.contacts(
      search: _search,
      archived: _filter == 'archived',
    );
    final net = <int, int>{
      for (final b in await repo.contactBalances())
        ri(b, 'id'): ri(b, 'receivable') - ri(b, 'payable'),
    };
    return (rows: rows, net: net);
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'اشخاص', 'Contacts'),
      children: [
        ..._listHeader(
          context,
          prefix: 'contacts',
          onSearch: (v) => setState(() => _search = v),
          isDefault: _filter == 'all' && _sort == 'name',
          filtered: _filter != 'all',
          sorted: _sort != 'name',
          onAll: () => setState(() {
            _filter = 'all';
            _sort = 'name';
          }),
          onFilter: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'فیلتر', 'Filter'),
              keyPrefix: 'contacts.filter',
              current: _filter,
              items: [
                ('all', tr(fa, 'همه', 'All')),
                ('customer', tr(fa, 'مشتری', 'Customers')),
                ('supplier', tr(fa, 'تأمین‌کننده', 'Suppliers')),
                ('debtor', tr(fa, 'بدهکار', 'Debtors')),
                ('creditor', tr(fa, 'بستانکار', 'Creditors')),
                ('archived', tr(fa, 'بایگانی‌شده', 'Archived')),
              ],
            );
            if (v != null) setState(() => _filter = v);
          },
          onSort: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'مرتب‌سازی', 'Sort'),
              keyPrefix: 'contacts.sort',
              current: _sort,
              items: [
                ('name', tr(fa, 'نام', 'Name')),
                ('code', tr(fa, 'کد', 'Code')),
                ('balance', tr(fa, 'مانده حساب', 'Balance')),
              ],
            );
            if (v != null) setState(() => _sort = v);
          },
          newLabel: tr(fa, 'شخص جدید', 'New contact'),
          onNew: () => context.push('/contact-edit/0'),
        ),
        _Loaded<_ContactsData>(
          cache: _cache,
          cacheKey: '$_search|${_filter == 'archived'}',
          load: _load,
          builder: (context, data) {
            final archived = _filter == 'archived';
            int net(DbRow c) => data.net[ri(c, 'id')] ?? 0;
            final rows = data.rows.where((c) {
              return switch (_filter) {
                'customer' => rb(c, 'is_customer'),
                'supplier' => rb(c, 'is_supplier'),
                'debtor' => net(c) > 0,
                'creditor' => net(c) < 0,
                _ => true,
              };
            }).toList();
            if (_sort == 'code') {
              rows.sort((a, b) => rs(a, 'code').compareTo(rs(b, 'code')));
            } else if (_sort == 'balance') {
              rows.sort((a, b) => net(b).abs().compareTo(net(a).abs()));
            }
            if (rows.isEmpty) {
              return const EmptyState(
                faText: 'شخصی ثبت نشده است.',
                enText: 'No contacts yet.',
              );
            }
            return Column(
              children: [
                for (final c in rows)
                  KitSection(
                    children: [
                      KitRecord(
                        key: Key('contacts.open.${ri(c, 'id')}'),
                        title: rs(c, 'name'),
                        subtitle: [
                          if (rs(c, 'phone').isNotEmpty)
                            _digits(fa, rs(c, 'phone')),
                          _contactType(fa, c),
                        ].join(' · '),
                        status: _activeLabel(fa, archived),
                        onTap: () => context.push('/contact/${ri(c, 'id')}'),
                      ),
                      KitKV(
                        tr(fa, 'کد', 'Code'),
                        _digits(fa, _orDash(rs(c, 'code'))),
                      ),
                      KitKV(tr(fa, 'نام شخص', 'Name'), rs(c, 'name')),
                      KitKV(
                        tr(fa, 'شماره تماس', 'Phone'),
                        _digits(fa, _orDash(rs(c, 'phone'))),
                      ),
                      KitKV(tr(fa, 'نوع', 'Type'), _contactType(fa, c)),
                      KitKV(
                        tr(fa, 'مانده حساب', 'Balance'),
                        _balanceText(fa, app.toman, net(c)),
                      ),
                      KitKV(
                        tr(fa, 'وضعیت', 'Status'),
                        _activeLabel(fa, archived),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Contact profile (contact.html)
// ---------------------------------------------------------------------------

/// One row of a contact's account history (documents + payments).
typedef _HistoryRow = ({
  String title,
  String date,
  String number,
  int amount,
  int? documentId,
});

typedef _ContactData = ({DbRow? contact, int net, List<_HistoryRow> history});

class ContactDetailPage extends StatefulWidget {
  const ContactDetailPage({super.key, required this.id});
  final int id;

  @override
  State<ContactDetailPage> createState() => _ContactDetailPageState();
}

class _ContactDetailPageState extends State<ContactDetailPage> {
  final _cache = _FutureCache<_ContactData>();
  bool _busy = false;

  Future<_ContactData> _load() async {
    final repo = context.app.repo;
    final fa = context.fa;
    final contact = await repo.contact(widget.id);
    final bal = (await repo.contactBalances())
        .where((b) => ri(b, 'id') == widget.id)
        .toList();
    final net = bal.isEmpty
        ? 0
        : ri(bal.first, 'receivable') - ri(bal.first, 'payable');
    final docs = await repo.q(
      'SELECT * FROM documents WHERE contact_id=? '
      'ORDER BY date DESC, id DESC LIMIT 100',
      [widget.id],
    );
    final pays = await repo.q(
      'SELECT * FROM payments WHERE contact_id=? '
      'ORDER BY date DESC, id DESC LIMIT 100',
      [widget.id],
    );
    final history = <_HistoryRow>[
      for (final d in docs)
        (
          title: rs(d, 'status') == 'posted'
              ? docKindLabel(fa, rs(d, 'kind'))
              : '${docKindLabel(fa, rs(d, 'kind'))} (${docStatusLabel(fa, rs(d, 'status'))})',
          date: rs(d, 'date'),
          number: rs(d, 'number'),
          amount: ri(d, 'total'),
          documentId: ri(d, 'id'),
        ),
      for (final p in pays)
        (
          title: paymentKindLabel(fa, rs(p, 'kind')),
          date: rs(p, 'date'),
          number: rs(p, 'reference').isNotEmpty
              ? rs(p, 'reference')
              : '#${ri(p, 'id')}',
          amount: ri(p, 'amount'),
          documentId: null,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return (contact: contact, net: net, history: history);
  }

  Future<void> _paySheet() async {
    final fa = context.fa;
    final kind = await _pickOption(
      context,
      title: tr(fa, 'دریافت / پرداخت', 'Receive / pay'),
      keyPrefix: 'contact.payment-kind',
      current: '',
      items: [
        ('receipt', tr(fa, 'دریافت', 'Receive')),
        ('payment', tr(fa, 'پرداخت', 'Pay')),
      ],
    );
    if (kind != null && mounted) await context.push('/payment-edit/$kind');
  }

  Future<void> _returnSheet() async {
    final fa = context.fa;
    final kind = await _pickOption(
      context,
      title: tr(fa, 'مرجوعی', 'Return'),
      keyPrefix: 'contact.return-kind',
      current: '',
      items: [
        ('sale_return', docKindLabel(fa, 'sale_return')),
        ('purchase_return', docKindLabel(fa, 'purchase_return')),
      ],
    );
    if (kind != null && mounted) await context.push('/document-edit/$kind/0');
  }

  Future<void> _statement(_ContactData data, {required bool print}) async {
    final c = data.contact;
    if (c == null) return;
    final app = context.app;
    final fa = context.fa;
    setState(() => _busy = true);
    try {
      final bytes = await _buildStatementPdf(
        contact: c,
        net: data.net,
        history: data.history,
        fa: fa,
        toman: app.toman,
        jalali: app.jalali,
      );
      final name = 'statement-${ri(c, 'id')}.pdf';
      if (print) {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
      } else {
        await shareBytes(bytes, fileName: name, mimeType: 'application/pdf');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setArchived(bool archived) async {
    final app = context.app;
    final ok = await confirmDialog(
      context,
      actionId: 'contact.archive',
      titleFa: archived ? 'بایگانی شخص؟' : 'بازگردانی شخص؟',
      titleEn: archived ? 'Archive contact?' : 'Restore contact?',
    );
    if (!ok || !mounted) return;
    await app.repo.setContactArchived(widget.id, archived);
    app.bump();
    if (mounted && archived) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => FutureBuilder<_ContactData>(
        future: _cache.get(app.dataRevision, null, _load),
        builder: (context, snap) {
          final data = snap.data;
          final c = data?.contact;
          return KitPage(
            title: c == null
                ? tr(fa, 'پرونده شخص', 'Contact profile')
                : tr(fa, 'پرونده ${rs(c, 'name')}', '${rs(c, 'name')} profile'),
            children: [
              if (data == null)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (c == null)
                const EmptyState(
                  faText: 'شخص یافت نشد.',
                  enText: 'Contact not found.',
                )
              else
                ..._body(fa, app.toman, app.jalali, data, c),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _body(
    bool fa,
    bool toman,
    bool jalali,
    _ContactData data,
    DbRow c,
  ) {
    final net = data.net;
    final archived = rb(c, 'archived');
    return [
      KitMetrics([
        KitMetric(
          net >= 0
              ? tr(fa, 'مانده بدهکار', 'Debit balance')
              : tr(fa, 'مانده بستانکار', 'Credit balance'),
          amountDigits(net.abs(), fa: fa, toman: toman),
          currencyUnit(fa, toman),
          key: const Key('contact.balance'),
        ),
      ]),
      KitSection(
        title: tr(fa, 'عملیات شخص', 'Contact actions'),
        children: [
          KitTiles([
            KitTileItem(
              tr(fa, 'فروش', 'Sale'),
              'receipt',
              () => context.push('/document-edit/sale/0'),
              key: const Key('contact.new-sale'),
            ),
            KitTileItem(
              tr(fa, 'خرید', 'Purchase'),
              'cart',
              () => context.push('/document-edit/purchase/0'),
              key: const Key('contact.new-purchase'),
            ),
            KitTileItem(
              tr(fa, 'دریافت / پرداخت', 'Receive / pay'),
              'wallet',
              _paySheet,
              key: const Key('contact.receive'),
            ),
            KitTileItem(
              tr(fa, 'مرجوعی', 'Return'),
              'return',
              _returnSheet,
              key: const Key('contact.return'),
            ),
            KitTileItem(
              tr(fa, 'ویرایش', 'Edit'),
              'edit',
              () => context.push('/contact-edit/${widget.id}'),
              key: const Key('contact.edit'),
            ),
            KitTileItem(
              tr(fa, 'صورت‌حساب', 'Statement'),
              'print',
              _busy ? null : () => _statement(data, print: true),
              key: const Key('contact.statement'),
            ),
          ]),
        ],
      ),
      KitSection(
        title: tr(fa, 'گردش حساب', 'Account activity'),
        children: [
          if (data.history.isEmpty)
            const EmptyState(
              faText: 'گردشی برای این شخص ثبت نشده است.',
              enText: 'No activity for this contact.',
            ),
          for (final h in data.history)
            KitRecord(
              key: h.documentId == null
                  ? null
                  : Key('contact.document.${h.documentId}'),
              title: h.title,
              subtitle:
                  '${formatDate(h.date, fa: fa, jalali: jalali)} · ${h.number}',
              status: amountDigits(h.amount, fa: fa, toman: toman),
              showChevron: false,
              onTap: h.documentId == null
                  ? null
                  : () => context.push('/document/${h.documentId}'),
            ),
        ],
      ),
      KitButton(
        tr(fa, 'خروجی PDF', 'Export PDF'),
        key: const Key('contact.pdf'),
        icon: 'pdf',
        busy: _busy,
        onPressed: _busy ? null : () => _statement(data, print: false),
      ),
      KitButton(
        archived
            ? tr(fa, 'بازگردانی', 'Restore')
            : tr(fa, 'بایگانی', 'Archive'),
        key: const Key('contact.archive'),
        icon: 'folder',
        onPressed: () => _setArchived(!archived),
      ),
    ];
  }
}

/// Contact statement («صورت‌حساب») as a PDF with the embedded Vazirmatn.
Future<Uint8List> _buildStatementPdf({
  required DbRow contact,
  required int net,
  required List<_HistoryRow> history,
  required bool fa,
  required bool toman,
  required bool jalali,
}) async {
  final theme = await pdfTheme();
  final doc = pw.Document(creator: 'Helium', producer: 'Helium');
  final dir = fa ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  pw.Widget cell(String s, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Text(
      s,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
  final unit = currencyUnit(fa, toman);
  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        textDirection: dir,
        theme: theme,
      ),
      build: (_) => [
        pw.Text(
          tr(
            fa,
            'صورت‌حساب ${rs(contact, 'name')}',
            'Statement — ${rs(contact, 'name')}',
          ),
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          [
            if (rs(contact, 'phone').isNotEmpty) rs(contact, 'phone'),
            if (rs(contact, 'company').isNotEmpty) rs(contact, 'company'),
            formatDate(todayIso(), fa: fa, jalali: jalali),
          ].join(' · '),
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 12),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey500),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                cell(tr(fa, 'تاریخ', 'Date'), bold: true),
                cell(tr(fa, 'شرح', 'Description'), bold: true),
                cell(tr(fa, 'شماره', 'Number'), bold: true),
                cell('${tr(fa, 'مبلغ', 'Amount')} ($unit)', bold: true),
              ],
            ),
            for (final h in history)
              pw.TableRow(
                children: [
                  cell(formatDate(h.date, fa: fa, jalali: jalali)),
                  cell(h.title),
                  cell(h.number),
                  cell(amountDigits(h.amount, fa: fa, toman: toman)),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          '${net >= 0 ? tr(fa, 'مانده بدهکار', 'Debit balance') : tr(fa, 'مانده بستانکار', 'Credit balance')}: '
          '${amountDigits(net.abs(), fa: fa, toman: toman)} $unit',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
  return doc.save();
}

// ---------------------------------------------------------------------------
// Contact edit (contact-edit.html)
// ---------------------------------------------------------------------------

class ContactEditPage extends StatefulWidget {
  const ContactEditPage({super.key, required this.id});
  final int id;

  @override
  State<ContactEditPage> createState() => _ContactEditPageState();
}

class _ContactEditPageState extends State<ContactEditPage> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _company = TextEditingController();
  final _phone = TextEditingController();
  final _nationalId = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  final _creditLimit = TextEditingController(text: '0');

  /// customer | supplier | both
  String _type = 'customer';
  int _gen = 0;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.id > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final c = await context.app.repo.contact(widget.id);
        if (!mounted) return;
        setState(() {
          if (c != null) {
            _name.text = rs(c, 'name');
            _code.text = rs(c, 'code');
            _company.text = rs(c, 'company');
            _phone.text = rs(c, 'phone');
            _nationalId.text = rs(c, 'national_id');
            _address.text = rs(c, 'address');
            _notes.text = rs(c, 'notes');
            final limit = ri(c, 'credit_limit');
            _creditLimit.text = '${context.app.toman ? limit ~/ 10 : limit}';
            final cu = rb(c, 'is_customer');
            final su = rb(c, 'is_supplier');
            _type = cu && su ? 'both' : (su ? 'supplier' : 'customer');
            _gen++;
          }
          _loaded = true;
        });
      });
    } else {
      _loaded = true;
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _code,
      _company,
      _phone,
      _nationalId,
      _address,
      _notes,
      _creditLimit,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final creditLimit = parseMoney(_creditLimit.text, toman: app.toman) ?? 0;
    setState(() => _busy = true);
    try {
      await app.repo.saveContact({
        'credit_limit': creditLimit,
        'id': widget.id,
        'name': _name.text,
        'code': _code.text,
        'company': _company.text,
        'phone': normalizeDigits(_phone.text),
        'national_id': normalizeDigits(_nationalId.text),
        'address': _address.text,
        'notes': _notes.text,
        'is_customer': _type == 'supplier' ? 0 : 1,
        'is_supplier': _type == 'customer' ? 0 : 1,
      });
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
      title: widget.id > 0
          ? tr(fa, 'ویرایش شخص', 'Edit contact')
          : tr(fa, 'شخص جدید', 'New contact'),
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          KitSection(
            title: tr(fa, 'اطلاعات اصلی', 'Main details'),
            children: [
              KitField(
                label: tr(fa, 'نام و نام خانوادگی', 'Full name'),
                hint: tr(fa, 'نام و نام خانوادگی', 'Full name'),
                fieldKey: const Key('contact-edit.name'),
                controller: _name,
              ),
              KitSelect<String>(
                key: ValueKey('contact-edit.type.$_gen'),
                fieldKey: const Key('contact-edit.type'),
                label: tr(fa, 'نوع شخص', 'Contact type'),
                value: _type,
                items: [
                  ('customer', tr(fa, 'مشتری', 'Customer')),
                  ('supplier', tr(fa, 'تأمین‌کننده', 'Supplier')),
                  ('both', tr(fa, 'هر دو', 'Both')),
                ],
                onChanged: (v) => setState(() => _type = v ?? _type),
              ),
              KitField(
                label: tr(fa, 'شماره موبایل', 'Mobile number'),
                hint: tr(fa, 'شماره موبایل', 'Mobile number'),
                fieldKey: const Key('contact-edit.phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                ltr: true,
              ),
              KitField(
                label: tr(fa, 'کد ملی', 'National ID'),
                hint: tr(fa, 'کد ملی', 'National ID'),
                fieldKey: const Key('contact-edit.national-id'),
                controller: _nationalId,
                keyboardType: TextInputType.number,
                ltr: true,
              ),
              KitField(
                label: tr(fa, 'نام شرکت', 'Company'),
                hint: tr(fa, 'نام شرکت', 'Company'),
                fieldKey: const Key('contact-edit.company'),
                controller: _company,
              ),
              KitField(
                label:
                    '${tr(fa, 'سقف اعتبار', 'Credit limit')} (${currencyUnit(fa, context.app.toman)})',
                hint: tr(fa, 'سقف اعتبار', 'Credit limit'),
                fieldKey: const Key('contact-edit.credit-limit'),
                controller: _creditLimit,
                keyboardType: TextInputType.number,
                ltr: true,
              ),
              KitField(
                label: tr(fa, 'کد شخص', 'Contact code'),
                hint: tr(fa, 'کد شخص', 'Contact code'),
                fieldKey: const Key('contact-edit.code'),
                controller: _code,
                ltr: true,
              ),
              KitField(
                label: tr(fa, 'آدرس', 'Address'),
                hint: tr(fa, 'آدرس', 'Address'),
                fieldKey: const Key('contact-edit.address'),
                controller: _address,
              ),
              KitField(
                label: tr(fa, 'یادداشت', 'Notes'),
                hint: tr(fa, 'یادداشت', 'Notes'),
                fieldKey: const Key('contact-edit.notes'),
                controller: _notes,
              ),
            ],
          ),
          KitButton(
            tr(fa, 'ذخیره شخص', 'Save contact'),
            key: const Key('contact-edit.save'),
            primary: true,
            busy: _busy,
            onPressed: _busy ? null : _save,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Products (products.html)
// ---------------------------------------------------------------------------

/// موجود / کمبود / ناموجود (or خدمت for services).
String _stockStatus(bool fa, DbRow p) {
  if (rb(p, 'is_service')) return tr(fa, 'خدمت', 'Service');
  final stock = ri(p, 'stock_milli');
  if (stock <= 0) return tr(fa, 'ناموجود', 'Out of stock');
  final low = ri(p, 'low_stock_milli');
  if (low > 0 && stock <= low) return tr(fa, 'کمبود', 'Low');
  return tr(fa, 'موجود', 'In stock');
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String _search = '';
  String _filter = 'all';
  String _sort = 'name';
  final _cache = _FutureCache<List<DbRow>>();

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'کالا و خدمات', 'Products & services'),
      children: [
        ..._listHeader(
          context,
          prefix: 'products',
          onSearch: (v) => setState(() => _search = v),
          isDefault: _filter == 'all' && _sort == 'name',
          filtered: _filter != 'all',
          sorted: _sort != 'name',
          onAll: () => setState(() {
            _filter = 'all';
            _sort = 'name';
          }),
          onFilter: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'فیلتر', 'Filter'),
              keyPrefix: 'products.filter',
              current: _filter,
              items: [
                ('all', tr(fa, 'همه', 'All')),
                ('goods', tr(fa, 'کالا', 'Goods')),
                ('service', tr(fa, 'خدمت', 'Services')),
                ('low', tr(fa, 'کمبود', 'Low stock')),
                ('out', tr(fa, 'ناموجود', 'Out of stock')),
                ('archived', tr(fa, 'بایگانی‌شده', 'Archived')),
              ],
            );
            if (v != null) setState(() => _filter = v);
          },
          onSort: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'مرتب‌سازی', 'Sort'),
              keyPrefix: 'products.sort',
              current: _sort,
              items: [
                ('name', tr(fa, 'نام کالا', 'Name')),
                ('sku', tr(fa, 'کد کالا', 'Code')),
                ('stock', tr(fa, 'موجودی', 'Stock')),
                ('price', tr(fa, 'قیمت فروش', 'Sale price')),
              ],
            );
            if (v != null) setState(() => _sort = v);
          },
          newLabel: tr(fa, 'کالای جدید', 'New product'),
          onNew: () => context.push('/product-edit/0'),
        ),
        _Loaded<List<DbRow>>(
          cache: _cache,
          cacheKey: '$_search|${_filter == 'archived'}',
          load: () => app.repo.products(
            search: _search,
            archived: _filter == 'archived',
          ),
          builder: (context, all) {
            final rows = all.where((p) {
              final service = rb(p, 'is_service');
              final stock = ri(p, 'stock_milli');
              final low = ri(p, 'low_stock_milli');
              return switch (_filter) {
                'goods' => !service,
                'service' => service,
                'low' => !service && stock > 0 && low > 0 && stock <= low,
                'out' => !service && stock <= 0,
                _ => true,
              };
            }).toList();
            switch (_sort) {
              case 'sku':
                rows.sort((a, b) => rs(a, 'sku').compareTo(rs(b, 'sku')));
              case 'stock':
                rows.sort(
                  (a, b) =>
                      ri(b, 'stock_milli').compareTo(ri(a, 'stock_milli')),
                );
              case 'price':
                rows.sort(
                  (a, b) => ri(b, 'sale_price').compareTo(ri(a, 'sale_price')),
                );
            }
            if (rows.isEmpty) {
              return const EmptyState(
                faText: 'کالایی ثبت نشده است.',
                enText: 'No products yet.',
              );
            }
            final archived = _filter == 'archived';
            return Column(
              children: [
                for (final p in rows) _productCard(fa, app.toman, p, archived),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _productCard(bool fa, bool toman, DbRow p, bool archived) {
    final service = rb(p, 'is_service');
    final qty = service ? '—' : formatQty(ri(p, 'stock_milli'), fa: fa);
    final status = archived
        ? tr(fa, 'بایگانی', 'Archived')
        : _stockStatus(fa, p);
    final out = !service && ri(p, 'stock_milli') <= 0;
    return KitSection(
      children: [
        KitRecord(
          key: Key('products.open.${ri(p, 'id')}'),
          title: rs(p, 'name'),
          subtitle: '${rs(p, 'unit')} · $qty',
          status: status,
          statusColor: out && !archived ? const Color(0xFFB3261E) : null,
          onTap: () => context.push('/product-edit/${ri(p, 'id')}'),
        ),
        KitKV(tr(fa, 'کد کالا', 'Code'), _orDash(rs(p, 'sku')), valueLtr: true),
        KitKV(tr(fa, 'نام کالا', 'Name'), rs(p, 'name')),
        KitKV(tr(fa, 'واحد', 'Unit'), rs(p, 'unit')),
        KitKV(tr(fa, 'موجودی', 'Stock'), qty),
        KitKV(
          tr(fa, 'قیمت فروش', 'Sale price'),
          amountDigits(ri(p, 'sale_price'), fa: fa, toman: toman),
        ),
        KitKV(tr(fa, 'وضعیت', 'Status'), status),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Product edit (product-edit.html)
// ---------------------------------------------------------------------------

class ProductEditPage extends StatefulWidget {
  const ProductEditPage({super.key, required this.id, this.initialBarcode});
  final int id;

  /// Pre-fills the barcode (e.g. «تعریف کالای جدید» from an unknown scan).
  final String? initialBarcode;

  @override
  State<ProductEditPage> createState() => _ProductEditPageState();
}

class _ProductEditPageState extends State<ProductEditPage> {
  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _barcode = TextEditingController();
  final _category = TextEditingController();
  final _purchase = TextEditingController();
  final _sale = TextEditingController();
  final _taxPct = TextEditingController(text: '0');
  final _lowStock = TextEditingController(text: '0');
  final _note = TextEditingController();
  String _unit = 'عدد';
  bool _service = false;
  int _gen = 0;
  bool _loaded = false;
  bool _busy = false;

  static const _units = ['عدد', 'کیلو', 'متر'];

  @override
  void initState() {
    super.initState();
    _barcode.text = widget.initialBarcode ?? '';
    if (widget.id > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final app = context.app;
        final p = await app.repo.product(widget.id);
        if (!mounted) return;
        setState(() {
          if (p != null) {
            _name.text = rs(p, 'name');
            _sku.text = rs(p, 'sku');
            _barcode.text = rs(p, 'barcode');
            _category.text = rs(p, 'category');
            _unit = rs(p, 'unit').isEmpty ? 'عدد' : rs(p, 'unit');
            _purchase.text =
                '${app.toman ? ri(p, 'purchase_price') ~/ 10 : ri(p, 'purchase_price')}';
            _sale.text =
                '${app.toman ? ri(p, 'sale_price') ~/ 10 : ri(p, 'sale_price')}';
            _taxPct.text = '${ri(p, 'tax_bps') / 100}';
            _lowStock.text = formatQty(ri(p, 'low_stock_milli'), fa: false);
            _service = rb(p, 'is_service');
            _note.text = rs(p, 'note');
            _gen++;
          }
          _loaded = true;
        });
      });
    } else {
      _loaded = true;
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _sku,
      _barcode,
      _category,
      _purchase,
      _sale,
      _taxPct,
      _lowStock,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final purchase = parseMoney(_purchase.text, toman: app.toman) ?? 0;
    final sale = parseMoney(_sale.text, toman: app.toman) ?? 0;
    final taxBps = ((double.tryParse(normalizeDigits(_taxPct.text)) ?? 0) * 100)
        .round();
    setState(() => _busy = true);
    try {
      await app.repo.saveProduct({
        'id': widget.id,
        'name': _name.text,
        'sku': _sku.text,
        'barcode': sanitizeCode(_barcode.text),
        'category': _category.text,
        'unit': _unit,
        'is_service': _service ? 1 : 0,
        'purchase_price': purchase,
        'sale_price': sale,
        'tax_bps': taxBps,
        'low_stock_milli': parseQty(_lowStock.text) ?? 0,
        'note': _note.text,
      });
      app.bump();
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manageCodes() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _ProductCodePage(
          productName: _name.text.trim(),
          productId: widget.id,
          initialCode: _barcode.text.trim(),
        ),
      ),
    );
    if (result != null && mounted) setState(() => _barcode.text = result);
  }

  Future<void> _archive() async {
    final app = context.app;
    final ok = await confirmDialog(
      context,
      actionId: 'product.archive',
      titleFa: 'بایگانی کالا؟',
      titleEn: 'Archive product?',
    );
    if (!ok || !mounted) return;
    await app.repo.setProductArchived(widget.id, true);
    app.bump();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final unit = currencyUnit(fa, context.app.toman);
    return KitPage(
      title: widget.id > 0
          ? tr(fa, 'شناسنامه کالا', 'Product details')
          : tr(fa, 'کالای جدید', 'New product'),
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          KitSection(
            title: tr(fa, 'اطلاعات اصلی', 'Main details'),
            children: [
              KitField(
                label: tr(fa, 'نام کالا', 'Product name'),
                hint: tr(fa, 'نام کالا', 'Product name'),
                fieldKey: const Key('product-edit.name'),
                controller: _name,
              ),
              KitField(
                label: tr(fa, 'کد کالا', 'Product code'),
                hint: tr(fa, 'کد کالا', 'Product code'),
                fieldKey: const Key('product-edit.sku'),
                controller: _sku,
                ltr: true,
              ),
              KitField(
                label: tr(fa, 'بارکد', 'Barcode'),
                hint: tr(fa, 'بارکد', 'Barcode'),
                fieldKey: const Key('product-edit.barcode'),
                controller: _barcode,
                ltr: true,
                suffix: IconButton(
                  key: const Key('product-edit.scan-barcode'),
                  tooltip: tr(fa, 'اسکن بارکد', 'Scan barcode'),
                  icon: const KitIcon('scan'),
                  // bindProductCode mode: stages the raw code in the
                  // field only; uniqueness is enforced on save.
                  onPressed: () async {
                    final code = await scanCode(context);
                    if (code != null && mounted) {
                      setState(() => _barcode.text = code);
                    }
                  },
                ),
              ),
              KitSelect<bool>(
                key: ValueKey('product-edit.type.$_gen'),
                fieldKey: const Key('product-edit.service'),
                label: tr(fa, 'نوع', 'Type'),
                value: _service,
                items: [
                  (false, tr(fa, 'کالا', 'Goods')),
                  (true, tr(fa, 'خدمت', 'Service')),
                ],
                onChanged: (v) => setState(() => _service = v ?? _service),
              ),
              KitSelect<String>(
                key: ValueKey('product-edit.unit.$_gen'),
                fieldKey: const Key('product-edit.unit'),
                label: tr(fa, 'واحد', 'Unit'),
                value: _unit,
                items: [
                  for (final u in {..._units, _unit}) (u, u),
                ],
                onChanged: (v) => setState(() => _unit = v ?? _unit),
              ),
              KitField(
                label: '${tr(fa, 'قیمت خرید', 'Purchase price')} ($unit)',
                hint: tr(fa, 'قیمت خرید', 'Purchase price'),
                fieldKey: const Key('product-edit.purchase-price'),
                controller: _purchase,
                keyboardType: TextInputType.number,
                ltr: true,
              ),
              KitField(
                label: '${tr(fa, 'قیمت فروش', 'Sale price')} ($unit)',
                hint: tr(fa, 'قیمت فروش', 'Sale price'),
                fieldKey: const Key('product-edit.sale-price'),
                controller: _sale,
                keyboardType: TextInputType.number,
                ltr: true,
              ),
              if (!_service)
                KitField(
                  label: tr(fa, 'حداقل موجودی', 'Minimum stock'),
                  hint: tr(fa, 'حداقل موجودی', 'Minimum stock'),
                  fieldKey: const Key('product-edit.low-stock'),
                  controller: _lowStock,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  ltr: true,
                ),
              KitField(
                label: tr(fa, 'یادداشت', 'Note'),
                hint: tr(fa, 'یادداشت', 'Note'),
                fieldKey: const Key('product-edit.note'),
                controller: _note,
              ),
              KitField(
                label: tr(fa, 'دسته‌بندی', 'Category'),
                hint: tr(fa, 'دسته‌بندی', 'Category'),
                fieldKey: const Key('product-edit.category'),
                controller: _category,
              ),
              KitField(
                label: tr(fa, 'درصد مالیات', 'Tax percent'),
                hint: tr(fa, 'درصد مالیات', 'Tax percent'),
                fieldKey: const Key('product-edit.tax'),
                controller: _taxPct,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                ltr: true,
              ),
            ],
          ),
          KitButton(
            tr(fa, 'ذخیره کالا', 'Save product'),
            key: const Key('product-edit.save'),
            primary: true,
            busy: _busy,
            onPressed: _busy ? null : _save,
          ),
          KitButton(
            tr(fa, 'مدیریت بارکد کالا', 'Manage product barcode'),
            key: const Key('product-edit.codes'),
            icon: 'qr',
            onPressed: _manageCodes,
          ),
          if (widget.id > 0) ...[
            KitButton(
              tr(fa, 'کاردکس کالا', 'Stock card (Kardex)'),
              key: const Key('product-edit.kardex'),
              icon: 'chart',
              onPressed: () => context.push('/kardex/${widget.id}'),
            ),
            KitButton(
              tr(fa, 'بایگانی', 'Archive'),
              key: const Key('product-edit.archive'),
              icon: 'folder',
              onPressed: _archive,
            ),
          ],
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Product barcode (product-code.html)
// ---------------------------------------------------------------------------

String _codeFormat(String code) {
  if (RegExp(r'^\d+$').hasMatch(code)) {
    switch (code.length) {
      case 13:
        return 'EAN-13';
      case 8:
        return 'EAN-8';
      case 12:
        return 'UPC-A';
    }
  }
  return 'CODE';
}

/// Stages the product's barcode (the schema keeps one code per
/// product). Pops the new code ('' = removed) or null on cancel; the
/// product is written when «ذخیره کالا» saves it (uniqueness checked
/// there).
class _ProductCodePage extends StatefulWidget {
  const _ProductCodePage({
    required this.productName,
    required this.productId,
    required this.initialCode,
  });
  final String productName;
  final int productId;
  final String initialCode;

  @override
  State<_ProductCodePage> createState() => _ProductCodePageState();
}

class _ProductCodePageState extends State<_ProductCodePage> {
  late String _code = widget.initialCode;
  final _input = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final fa = context.fa;
    final code = sanitizeCode(_input.text);
    if (code.isEmpty) {
      setState(() => _error = tr(fa, 'کد را وارد کنید.', 'Enter a code.'));
      return;
    }
    if (!checksumOk(code)) {
      setState(
        () => _error = tr(
          fa,
          'رقم کنترل بارکد نامعتبر است.',
          'Invalid barcode check digit.',
        ),
      );
      return;
    }
    final other = await context.app.repo.productByBarcode(code);
    if (!mounted) return;
    if (other != null && ri(other, 'id') != widget.productId) {
      setState(
        () => _error = tr(
          fa,
          'این بارکد قبلاً برای «${rs(other, 'name')}» ثبت شده است.',
          'This barcode is already used by "${rs(other, 'name')}".',
        ),
      );
      return;
    }
    setState(() {
      _code = code;
      _error = null;
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPage(
      title: tr(fa, 'بارکدهای کالا', 'Product barcodes'),
      children: [
        KitSection(
          title: widget.productName.isEmpty
              ? tr(fa, 'کالای جدید', 'New product')
              : widget.productName,
          children: [
            if (_code.isEmpty)
              KitRecord(
                title: tr(fa, 'بدون بارکد', 'No barcode'),
                showChevron: false,
              )
            else
              KitRecord(
                title: _codeFormat(_code),
                showChevron: false,
                trailing: Text(
                  _code,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            KitButton(
              tr(fa, 'حذف کد انتخاب‌شده', 'Remove selected code'),
              key: const Key('product-code.remove'),
              onPressed: _code.isEmpty
                  ? null
                  : () => setState(() => _code = ''),
            ),
            KitField(
              label: tr(fa, 'کد جدید', 'New code'),
              fieldKey: const Key('product-code.input'),
              controller: _input,
              ltr: true,
              error: _error,
            ),
            KitButton(
              tr(fa, 'افزودن کد', 'Add code'),
              key: const Key('product-code.add'),
              primary: true,
              onPressed: _add,
            ),
            KitButton(
              tr(fa, 'خواندن کد با دوربین', 'Read code with camera'),
              key: const Key('product-code.scan'),
              icon: 'scan',
              onPressed: () async {
                final code = await scanCode(context);
                if (code == null || !mounted) return;
                _input.text = code;
                await _add();
              },
            ),
            KitButton(
              tr(fa, 'ذخیره تغییرات', 'Save changes'),
              key: const Key('product-code.save'),
              onPressed: () => Navigator.of(context).pop(_code),
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('product-code.cancel'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Warehouses (warehouses.html) & cash accounts (cash.html)
// ---------------------------------------------------------------------------

/// Bottom-sheet editor shared by warehouses and cash accounts.
/// Returns 'save' / 'archive' / 'restore' or null.
class _EditSheet extends StatefulWidget {
  const _EditSheet({
    required this.title,
    required this.nameLabel,
    required this.name,
    required this.prefix,
    required this.archiveKey,
    this.kind,
    this.kindItems,
    this.code,
    this.archived,
  });
  final String title;
  final String nameLabel;
  final TextEditingController name;
  final String prefix;
  final Key archiveKey;

  /// For cash accounts: the selected kind (cash | bank), edited in place.
  final ValueNotifier<String>? kind;

  /// Options for [kind]; defaults to cash / bank.
  final List<(String, String)>? kindItems;

  /// For warehouses: the warehouse code.
  final TextEditingController? code;

  /// Null for a new row; otherwise its archived flag.
  final bool? archived;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final kind = widget.kind;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            KitH2(widget.title),
            if (widget.code != null)
              KitField(
                label: tr(fa, 'کد', 'Code'),
                hint: tr(fa, 'کد', 'Code'),
                fieldKey: Key('${widget.prefix}.code'),
                controller: widget.code!,
                ltr: true,
              ),
            KitField(
              label: widget.nameLabel,
              fieldKey: Key('${widget.prefix}.name'),
              controller: widget.name,
            ),
            if (kind != null)
              KitSelect<String>(
                fieldKey: Key('${widget.prefix}.kind'),
                label: tr(fa, 'نوع', 'Type'),
                value: kind.value,
                items:
                    widget.kindItems ??
                    [
                      ('cash', tr(fa, 'نقد', 'Cash')),
                      ('bank', tr(fa, 'بانک', 'Bank')),
                    ],
                onChanged: (v) {
                  if (v != null) setState(() => kind.value = v);
                },
              ),
            KitButton(
              tr(fa, 'ذخیره', 'Save'),
              key: Key('${widget.prefix}.save'),
              primary: true,
              onPressed: () => Navigator.pop(context, 'save'),
            ),
            if (widget.archived != null)
              KitButton(
                widget.archived!
                    ? tr(fa, 'بازگردانی', 'Restore')
                    : tr(fa, 'بایگانی', 'Archive'),
                key: widget.archiveKey,
                icon: 'folder',
                onPressed: () => Navigator.pop(
                  context,
                  widget.archived! ? 'restore' : 'archive',
                ),
              ),
            KitButton(
              tr(fa, 'لغو', 'Cancel'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _WarehousesData = ({List<DbRow> rows, Map<int, int> items});

class WarehousesPage extends StatefulWidget {
  const WarehousesPage({super.key});

  @override
  State<WarehousesPage> createState() => _WarehousesPageState();
}

class _WarehousesPageState extends State<WarehousesPage> {
  String _search = '';
  String _filter = 'active';
  String _sort = 'name';
  final _cache = _FutureCache<_WarehousesData>();

  Future<_WarehousesData> _load() async {
    final repo = context.app.repo;
    final rows = await repo.warehouses(archived: _filter == 'archived');
    final counts = await repo.q(
      'SELECT warehouse_id, COUNT(*) AS n FROM stock_balances '
      'WHERE qty_milli<>0 GROUP BY warehouse_id',
    );
    return (
      rows: rows,
      items: {for (final c in counts) ri(c, 'warehouse_id'): ri(c, 'n')},
    );
  }

  Future<void> _edit(DbRow? w, bool archived) async {
    final fa = context.fa;
    final app = context.app;
    final id = w == null ? null : ri(w, 'id');
    final controller = TextEditingController(
      text: w == null ? '' : rs(w, 'name'),
    );
    final code = TextEditingController(text: w == null ? '' : rs(w, 'code'));
    final sellable = ValueNotifier<String>(
      w == null || rb(w, 'sellable') ? '1' : '0',
    );
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditSheet(
        title: id == null
            ? tr(fa, 'انبار جدید', 'New warehouse')
            : tr(fa, 'ویرایش انبار', 'Edit warehouse'),
        nameLabel: tr(fa, 'نام انبار', 'Warehouse name'),
        name: controller,
        code: code,
        kind: sellable,
        kindItems: [
          ('1', tr(fa, 'قابل فروش', 'Sellable')),
          ('0', tr(fa, 'غیرقابل فروش', 'Not sellable')),
        ],
        prefix: 'warehouse-edit',
        archiveKey: Key('warehouses.archive.${id ?? 0}'),
        archived: id == null ? null : archived,
      ),
    );
    final text = controller.text;
    final codeText = normalizeDigits(code.text);
    final isSellable = sellable.value == '1';
    controller.dispose();
    code.dispose();
    sellable.dispose();
    if (action == null || !mounted) return;
    try {
      if (action == 'save') {
        await app.repo.saveWarehouse(
          id,
          text,
          code: codeText,
          sellable: isSellable,
        );
      } else if (id != null) {
        await app.repo.setWarehouseArchived(id, action == 'archive');
      }
      app.bump();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPage(
      title: tr(fa, 'انبارها', 'Warehouses'),
      children: [
        ..._listHeader(
          context,
          prefix: 'warehouses',
          onSearch: (v) => setState(() => _search = v),
          isDefault: _filter == 'active' && _sort == 'name',
          filtered: _filter != 'active',
          sorted: _sort != 'name',
          onAll: () => setState(() {
            _filter = 'active';
            _sort = 'name';
          }),
          onFilter: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'فیلتر', 'Filter'),
              keyPrefix: 'warehouses.filter',
              current: _filter,
              items: [
                ('active', tr(fa, 'فعال', 'Active')),
                ('stocked', tr(fa, 'دارای موجودی', 'With stock')),
                ('archived', tr(fa, 'بایگانی‌شده', 'Archived')),
              ],
            );
            if (v != null) setState(() => _filter = v);
          },
          onSort: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'مرتب‌سازی', 'Sort'),
              keyPrefix: 'warehouses.sort',
              current: _sort,
              items: [
                ('name', tr(fa, 'نام انبار', 'Name')),
                ('items', tr(fa, 'تعداد اقلام', 'Item count')),
              ],
            );
            if (v != null) setState(() => _sort = v);
          },
          newLabel: tr(fa, 'انبار جدید', 'New warehouse'),
          onNew: () => _edit(null, false),
        ),
        _Loaded<_WarehousesData>(
          cache: _cache,
          cacheKey: _filter == 'archived',
          load: _load,
          builder: (context, data) {
            final archived = _filter == 'archived';
            final q = normalizeForSearch(_search);
            int n(DbRow w) => data.items[ri(w, 'id')] ?? 0;
            final rows = data.rows
                .where(
                  (w) =>
                      (q.isEmpty ||
                          normalizeForSearch(rs(w, 'name')).contains(q) ||
                          rs(w, 'code').toLowerCase().contains(q)) &&
                      (_filter != 'stocked' || n(w) > 0),
                )
                .toList();
            if (_sort == 'items') rows.sort((a, b) => n(b).compareTo(n(a)));
            if (rows.isEmpty) {
              return const EmptyState(
                faText: 'انباری پیدا نشد.',
                enText: 'No warehouses found.',
              );
            }
            return Column(
              children: [
                for (final w in rows)
                  KitSection(
                    children: [
                      KitRecord(
                        key: Key('warehouses.open.${ri(w, 'id')}'),
                        title: rs(w, 'code').isEmpty
                            ? rs(w, 'name')
                            : _digits(fa, rs(w, 'code')),
                        subtitle: '${rs(w, 'name')} · ${_sellableLabel(fa, w)}',
                        status: _activeLabel(fa, archived),
                        showChevron: false,
                        onTap: () => _edit(w, archived),
                      ),
                      if (rs(w, 'code').isNotEmpty)
                        KitKV(tr(fa, 'کد', 'Code'), _digits(fa, rs(w, 'code'))),
                      KitKV(tr(fa, 'نام انبار', 'Name'), rs(w, 'name')),
                      KitKV(tr(fa, 'نوع', 'Type'), _sellableLabel(fa, w)),
                      KitKV(
                        tr(fa, 'تعداد اقلام', 'Items'),
                        _digits(fa, '${n(w)}'),
                      ),
                      KitKV(
                        tr(fa, 'وضعیت', 'Status'),
                        _activeLabel(fa, archived),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

String _sellableLabel(bool fa, DbRow w) => rb(w, 'sellable')
    ? tr(fa, 'قابل فروش', 'Sellable')
    : tr(fa, 'غیرقابل فروش', 'Not sellable');

String _cashKindLabel(bool fa, String kind) =>
    kind == 'bank' ? tr(fa, 'بانک', 'Bank') : tr(fa, 'نقد', 'Cash');

class CashAccountsPage extends StatefulWidget {
  const CashAccountsPage({super.key});

  @override
  State<CashAccountsPage> createState() => _CashAccountsPageState();
}

class _CashAccountsPageState extends State<CashAccountsPage> {
  String _search = '';
  String _filter = 'all';
  String _sort = 'name';
  final _cache = _FutureCache<List<DbRow>>();

  Future<void> _edit(int? id) => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => CashAccountEditPage(id: id ?? 0)),
  );

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'صندوق و بانک', 'Cash & bank'),
      children: [
        ..._listHeader(
          context,
          prefix: 'cash',
          onSearch: (v) => setState(() => _search = v),
          isDefault: _filter == 'all' && _sort == 'name',
          filtered: _filter != 'all',
          sorted: _sort != 'name',
          onAll: () => setState(() {
            _filter = 'all';
            _sort = 'name';
          }),
          onFilter: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'فیلتر', 'Filter'),
              keyPrefix: 'cash.filter',
              current: _filter,
              items: [
                ('all', tr(fa, 'همه', 'All')),
                ('cash', tr(fa, 'نقد', 'Cash')),
                ('bank', tr(fa, 'بانک', 'Bank')),
                ('archived', tr(fa, 'بایگانی‌شده', 'Archived')),
              ],
            );
            if (v != null) setState(() => _filter = v);
          },
          onSort: () async {
            final v = await _pickOption(
              context,
              title: tr(fa, 'مرتب‌سازی', 'Sort'),
              keyPrefix: 'cash.sort',
              current: _sort,
              items: [
                ('name', tr(fa, 'نام حساب', 'Name')),
                ('balance', tr(fa, 'موجودی', 'Balance')),
              ],
            );
            if (v != null) setState(() => _sort = v);
          },
          newLabel: tr(fa, 'حساب جدید', 'New account'),
          onNew: () => _edit(null),
          afterNew: KitButton(
            tr(fa, 'انتقال وجه', 'Transfer funds'),
            key: const Key('cash.transfer'),
            icon: 'transfer',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const CashTransferPage()),
            ),
          ),
        ),
        _Loaded<List<DbRow>>(
          cache: _cache,
          cacheKey: _filter == 'archived',
          load: () => app.repo.cashAccounts(archived: _filter == 'archived'),
          builder: (context, all) {
            final archived = _filter == 'archived';
            final q = normalizeForSearch(_search);
            final rows = all
                .where(
                  (c) =>
                      (q.isEmpty ||
                          normalizeForSearch(rs(c, 'name')).contains(q)) &&
                      (_filter == 'all' ||
                          _filter == 'archived' ||
                          (_filter == 'bank') == (rs(c, 'kind') == 'bank')),
                )
                .toList();
            if (_sort == 'balance') {
              rows.sort((a, b) => ri(b, 'balance').compareTo(ri(a, 'balance')));
            }
            if (rows.isEmpty) {
              return const EmptyState(
                faText: 'حسابی پیدا نشد.',
                enText: 'No accounts found.',
              );
            }
            return Column(
              children: [
                for (final c in rows)
                  KitSection(
                    children: [
                      KitRecord(
                        key: Key('cash.open.${ri(c, 'id')}'),
                        title: rs(c, 'name'),
                        subtitle:
                            '${_cashKindLabel(fa, rs(c, 'kind'))} · ${amountDigits(ri(c, 'balance'), fa: fa, toman: app.toman)}',
                        status: _activeLabel(fa, archived),
                        showChevron: false,
                        onTap: () => _edit(ri(c, 'id')),
                      ),
                      KitKV(tr(fa, 'نام حساب', 'Name'), rs(c, 'name')),
                      KitKV(
                        tr(fa, 'نوع', 'Type'),
                        _cashKindLabel(fa, rs(c, 'kind')),
                      ),
                      if (rs(c, 'number').isNotEmpty)
                        KitKV(
                          tr(fa, 'شماره حساب', 'Account number'),
                          rs(c, 'number'),
                          valueLtr: true,
                        ),
                      KitKV(
                        tr(fa, 'موجودی', 'Balance'),
                        amountDigits(
                          ri(c, 'balance'),
                          fa: fa,
                          toman: app.toman,
                        ),
                      ),
                      KitKV(
                        tr(fa, 'وضعیت', 'Status'),
                        _activeLabel(fa, archived),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// New / edit cash or bank account — pages/cash-account-edit.html.
/// Name, type (cash | bank), account number (bank only) and, for a new
/// account, an opening balance posted atomically against capital.
class CashAccountEditPage extends StatefulWidget {
  const CashAccountEditPage({super.key, required this.id});
  final int id;

  @override
  State<CashAccountEditPage> createState() => _CashAccountEditPageState();
}

class _CashAccountEditPageState extends State<CashAccountEditPage> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _opening = TextEditingController(text: '0');
  String _kind = 'cash';
  bool _archived = false;
  int _gen = 0;
  bool _loaded = false;
  bool _busy = false;

  bool get _isNew => widget.id <= 0;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    if (_isNew) {
      _loaded = true;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final c = await context.app.repo.cashAccount(widget.id);
        if (!mounted) return;
        setState(() {
          if (c != null) {
            _name.text = rs(c, 'name');
            _number.text = rs(c, 'number');
            _kind = rs(c, 'kind') == 'bank' ? 'bank' : 'cash';
            _archived = rb(c, 'archived');
            _gen++;
          }
          _loaded = true;
        });
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    final opening = _isNew
        ? (parseMoney(_opening.text, toman: app.toman) ?? -1)
        : 0;
    if (opening < 0) {
      showError(
        context,
        tr(app.fa, 'مانده اولیه نامعتبر است.', 'Invalid opening balance.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.saveCashAccount(
        _isNew ? null : widget.id,
        _name.text,
        _kind,
        number: normalizeDigits(_number.text),
        opening: opening,
      );
      app.bump();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleArchive() async {
    final app = context.app;
    try {
      await app.repo.setCashArchived(widget.id, !_archived);
      app.bump();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: _isNew
          ? tr(fa, 'حساب جدید', 'New account')
          : tr(fa, 'ویرایش حساب', 'Edit account'),
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          KitSection(
            title: tr(fa, 'اطلاعات حساب', 'Account details'),
            children: [
              KitField(
                label: tr(fa, 'نام حساب', 'Account name'),
                fieldKey: const Key('cash-account-edit.name'),
                controller: _name,
              ),
              KitSelect<String>(
                key: ValueKey('cash-account-edit.type.$_gen'),
                fieldKey: const Key('cash-account-edit.type'),
                label: tr(fa, 'نوع حساب', 'Account type'),
                value: _kind,
                items: [
                  ('cash', tr(fa, 'صندوق', 'Cash')),
                  ('bank', tr(fa, 'بانک', 'Bank')),
                ],
                onChanged: (v) => setState(() => _kind = v ?? _kind),
              ),
              if (_kind == 'bank')
                KitField(
                  label: tr(fa, 'شماره حساب', 'Account number'),
                  fieldKey: const Key('cash-account-edit.number'),
                  controller: _number,
                  keyboardType: TextInputType.number,
                  ltr: true,
                ),
              if (_isNew)
                KitField(
                  label:
                      '${tr(fa, 'مانده اولیه', 'Opening balance')} (${currencyUnit(fa, app.toman)})',
                  hint: tr(fa, 'مانده اولیه', 'Opening balance'),
                  fieldKey: const Key('cash-account-edit.opening'),
                  controller: _opening,
                  keyboardType: TextInputType.number,
                  ltr: true,
                ),
            ],
          ),
          KitButton(
            _isNew
                ? tr(fa, 'ایجاد حساب', 'Create account')
                : tr(fa, 'ذخیره حساب', 'Save account'),
            key: const Key('cash-account-edit.save'),
            primary: true,
            busy: _busy,
            onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
          ),
          if (!_isNew)
            KitButton(
              _archived
                  ? tr(fa, 'بازگردانی', 'Restore')
                  : tr(fa, 'بایگانی', 'Archive'),
              key: Key('cash.archive.${widget.id}'),
              icon: 'folder',
              onPressed: _toggleArchive,
            ),
        ],
      ],
    );
  }
}
