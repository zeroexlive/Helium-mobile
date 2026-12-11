import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import '../widgets/kit_assets.dart';
import 'catalog.dart' show docKindLabel;
import 'invoice_pdf.dart';
import 'scanner.dart';

// ---------------------------------------------------------------------------
// Shared helpers for the documents group (sales / purchases / returns /
// quotes, invoice view, PDF and print screens).
// ---------------------------------------------------------------------------

/// The kit's `.nav` shown on pushed document screens (the mockups show the
/// five-destination bar with no active item). Each item jumps to the
/// matching shell branch.
class DocumentsNavBar extends StatelessWidget {
  const DocumentsNavBar({super.key});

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
        KitNavItem(
          tr(fa, 'خانه', 'Home'),
          'dashboard',
          key: const Key('docnav.home'),
        ),
        KitNavItem(
          tr(fa, 'عملیات', 'Operations'),
          'more',
          key: const Key('docnav.operations'),
        ),
        KitNavItem(
          tr(fa, 'گزارش‌ها', 'Reports'),
          'chart',
          key: const Key('docnav.reports'),
        ),
        KitNavItem(
          tr(fa, 'انبار', 'Inventory'),
          'box',
          key: const Key('docnav.inventory'),
        ),
        KitNavItem(
          tr(fa, 'حساب من', 'My Account'),
          'user',
          key: const Key('docnav.account'),
        ),
      ],
    );
  }
}

/// Amount without its unit (the unit is in the label, e.g. «مبلغ (تومان)»).
/// A toman amount that is not a whole toman falls back to the exact IRR
/// value with its unit so nothing is silently rounded.
String amountDigits(int minor, {required bool fa, required bool toman}) {
  if (toman && minor % 10 != 0) {
    return formatMoney(minor, fa: fa, toman: toman);
  }
  final s = groupThousands(toman ? minor ~/ 10 : minor);
  return fa ? toFaDigits(s) : s;
}

String currencyUnit(bool fa, bool toman) =>
    toman ? tr(fa, 'تومان', 'Toman') : tr(fa, 'ریال', 'IRR');

/// «مشتری» for sales-side documents, «تأمین‌کننده» for purchase-side.
String counterpartyLabel(bool fa, String kind) =>
    kind == 'purchase' || kind == 'purchase_return'
    ? tr(fa, 'تأمین‌کننده', 'Supplier')
    : tr(fa, 'مشتری', 'Customer');

bool isInvoiceKind(String kind) => kind == 'sale' || kind == 'purchase';

// ---------------------------------------------------------------------------
// sales / purchases (kit: sales.html, purchases.html)
// ---------------------------------------------------------------------------

enum _DocFilter { all, draft, posted, settled, voided }

enum _DocSort { newest, oldest, amountHigh, amountLow }

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key, required this.kind});
  final String kind;

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  String _search = '';
  _DocFilter _filter = _DocFilter.all;
  _DocSort _sort = _DocSort.newest;

  String _filterLabel(bool fa, _DocFilter f) => switch (f) {
    _DocFilter.all => tr(fa, 'همه', 'All'),
    _DocFilter.draft => tr(fa, 'پیش‌نویس', 'Draft'),
    _DocFilter.posted => tr(fa, 'قطعی', 'Posted'),
    _DocFilter.settled => tr(fa, 'تسویه', 'Settled'),
    _DocFilter.voided => tr(fa, 'باطل‌شده', 'Void'),
  };

  String _sortLabel(bool fa, _DocSort s) => switch (s) {
    _DocSort.newest => tr(fa, 'جدیدترین', 'Newest first'),
    _DocSort.oldest => tr(fa, 'قدیمی‌ترین', 'Oldest first'),
    _DocSort.amountHigh => tr(fa, 'بیشترین مبلغ', 'Highest amount'),
    _DocSort.amountLow => tr(fa, 'کمترین مبلغ', 'Lowest amount'),
  };

  Future<T?> _choose<T>(String title, List<(T, String)> options, T current) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Kit.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KitH2(title),
              const SizedBox(height: 4),
              for (final (v, label) in options)
                KitRecord(
                  key: Key('documents.option.$v'),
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

  String _statusOf(DbRow d, int remaining, bool fa) {
    final status = rs(d, 'status');
    if (status == 'draft') return tr(fa, 'پیش‌نویس', 'Draft');
    if (status == 'void' || status == 'voided') {
      return tr(fa, 'باطل‌شده', 'Void');
    }
    if (status == 'posted' && isInvoiceKind(rs(d, 'kind')) && remaining <= 0) {
      return tr(fa, 'تسویه', 'Settled');
    }
    return tr(fa, 'قطعی', 'Posted');
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final title = switch (widget.kind) {
      'sale' => tr(fa, 'فروش', 'Sales'),
      'purchase' => tr(fa, 'خرید', 'Purchases'),
      _ => docKindLabel(fa, widget.kind),
    };
    return KitPage(
      title: title,
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSearch(
          fieldKey: const Key('documents.search'),
          hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
          onChanged: (v) => setState(() => _search = v),
        ),
        KitButton(
          tr(fa, 'سند جدید', 'New document'),
          key: Key('documents.${widget.kind}.new'),
          icon: 'plus',
          primary: true,
          margin: EdgeInsets.zero,
          onPressed: () => context.push('/document-edit/${widget.kind}/0'),
        ),
        KitChips([
          KitChip(
            tr(fa, 'همه', 'All'),
            key: const Key('documents.filter.all'),
            selected: _filter == _DocFilter.all && _sort == _DocSort.newest,
            onTap: () => setState(() {
              _filter = _DocFilter.all;
              _sort = _DocSort.newest;
            }),
          ),
          KitChip(
            _filter == _DocFilter.all
                ? tr(fa, 'فیلتر', 'Filter')
                : '${tr(fa, 'فیلتر', 'Filter')}: ${_filterLabel(fa, _filter)}',
            key: const Key('documents.filter'),
            selected: _filter != _DocFilter.all,
            onTap: () async {
              final v = await _choose<_DocFilter>(
                tr(fa, 'فیلتر وضعیت', 'Filter by status'),
                [for (final f in _DocFilter.values) (f, _filterLabel(fa, f))],
                _filter,
              );
              if (v != null && mounted) setState(() => _filter = v);
            },
          ),
          KitChip(
            _sort == _DocSort.newest
                ? tr(fa, 'مرتب‌سازی', 'Sort')
                : '${tr(fa, 'مرتب‌سازی', 'Sort')}: ${_sortLabel(fa, _sort)}',
            key: const Key('documents.sort'),
            selected: _sort != _DocSort.newest,
            onTap: () async {
              final v = await _choose<_DocSort>(tr(fa, 'مرتب‌سازی', 'Sort'), [
                for (final s in _DocSort.values) (s, _sortLabel(fa, s)),
              ], _sort);
              if (v != null && mounted) setState(() => _sort = v);
            },
          ),
        ], firstSelected: false),
        AsyncView<({List<DbRow> docs, Map<int, int> paid})>(
          future: () async {
            final docs = await app.repo.documents(widget.kind, search: _search);
            final paidRows = await app.repo.q(
              'SELECT document_id, SUM(amount) AS paid FROM payments '
              'WHERE document_id IS NOT NULL GROUP BY document_id',
            );
            return (
              docs: docs,
              paid: {
                for (final p in paidRows) ri(p, 'document_id'): ri(p, 'paid'),
              },
            );
          },
          builder: (context, data) {
            int remainingOf(DbRow d) {
              final st = rs(d, 'status');
              if (st == 'void' || st == 'voided') return 0;
              final r = ri(d, 'total') - (data.paid[ri(d, 'id')] ?? 0);
              return r < 0 ? 0 : r;
            }

            var rows = data.docs.where((d) {
              final st = rs(d, 'status');
              final rem = remainingOf(d);
              return switch (_filter) {
                _DocFilter.all => true,
                _DocFilter.draft => st == 'draft',
                _DocFilter.posted =>
                  st == 'posted' && (!isInvoiceKind(widget.kind) || rem > 0),
                _DocFilter.settled =>
                  st == 'posted' && isInvoiceKind(widget.kind) && rem <= 0,
                _DocFilter.voided => st == 'void' || st == 'voided',
              };
            }).toList();
            int cmpDate(DbRow a, DbRow b) {
              final c = rs(a, 'date').compareTo(rs(b, 'date'));
              return c != 0 ? c : ri(a, 'id').compareTo(ri(b, 'id'));
            }

            rows.sort(
              (a, b) => switch (_sort) {
                _DocSort.newest => cmpDate(b, a),
                _DocSort.oldest => cmpDate(a, b),
                _DocSort.amountHigh => ri(b, 'total').compareTo(ri(a, 'total')),
                _DocSort.amountLow => ri(a, 'total').compareTo(ri(b, 'total')),
              },
            );
            rows = rows.toList();
            if (rows.isEmpty) {
              return const KitSection(
                children: [
                  EmptyState(
                    faText: 'سندی ثبت نشده است.',
                    enText: 'No documents yet.',
                  ),
                ],
              );
            }
            final unit = currencyUnit(fa, app.toman);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final d in rows)
                  Builder(
                    builder: (context) {
                      final rem = remainingOf(d);
                      final status = _statusOf(d, rem, fa);
                      final number = fa
                          ? toFaDigits(rs(d, 'number'))
                          : rs(d, 'number');
                      final date = formatDate(
                        rs(d, 'date'),
                        fa: fa,
                        jalali: app.jalali,
                      );
                      final contact = rs(d, 'contact_name');
                      return KitSection(
                        children: [
                          KitRecord(
                            key: Key('documents.open.${ri(d, 'id')}'),
                            title: number,
                            subtitle: [
                              date,
                              contact,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            status: status,
                            statusColor:
                                rs(d, 'status') == 'void' ||
                                    rs(d, 'status') == 'voided'
                                ? const Color(0xFFB74242)
                                : null,
                            onTap: () =>
                                context.push('/document/${ri(d, 'id')}'),
                          ),
                          KitKV(tr(fa, 'شماره سند', 'Document no.'), number),
                          KitKV(tr(fa, 'تاریخ', 'Date'), date),
                          KitKV(
                            tr(fa, 'طرف حساب', 'Counterparty'),
                            contact.isEmpty ? '—' : contact,
                          ),
                          KitKV(
                            tr(fa, 'مبلغ ($unit)', 'Amount ($unit)'),
                            amountDigits(
                              ri(d, 'total'),
                              fa: fa,
                              toman: app.toman,
                            ),
                          ),
                          KitKV(
                            tr(fa, 'مانده', 'Balance'),
                            amountDigits(rem, fa: fa, toman: app.toman),
                          ),
                          KitKV(tr(fa, 'وضعیت', 'Status'), status),
                        ],
                      );
                    },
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
// sale-edit / purchase-edit / return-edit / quotation
// ---------------------------------------------------------------------------

class _LineState {
  _LineState({
    required this.productId,
    required this.productName,
    required this.qty,
    required this.price,
    required this.discount,
    required this.taxPct,
    this.sourceLineId,
    this.maxQtyMilli,
  });
  int productId;
  String productName;
  TextEditingController qty;
  TextEditingController price;

  /// Per-line discount as loaded; the document-level «تخفیف» field is
  /// distributed over the lines on save.
  TextEditingController discount;
  TextEditingController taxPct;
  int? sourceLineId;
  int? maxQtyMilli;

  void dispose() {
    qty.dispose();
    price.dispose();
    discount.dispose();
    taxPct.dispose();
  }
}

enum _Settle { credit, cash, mixed }

class DocumentEditPage extends StatefulWidget {
  const DocumentEditPage({super.key, required this.kind, required this.id});
  final String kind;
  final int id;

  @override
  State<DocumentEditPage> createState() => _DocumentEditPageState();
}

class _DocumentEditPageState extends State<DocumentEditPage> {
  bool _loaded = false;
  bool _busy = false;
  List<DbRow> _contacts = const [];
  List<DbRow> _products = const [];
  List<DbRow> _warehouses = const [];
  List<DbRow> _sourceDocs = const [];
  List<DbRow> _cashAccounts = const [];

  /// Eligible original lines (with remaining_milli) of the source invoice.
  List<DbRow> _returnable = const [];
  int? _contactId;
  int? _warehouseId;
  int? _sourceDocumentId;
  String _reason = '';
  _Settle _settle = _Settle.credit;
  final _date = TextEditingController(text: todayIso());
  final _due = TextEditingController();
  final _note = TextEditingController();
  final _docDiscount = TextEditingController(text: '0');
  final _settleAmount = TextEditingController(text: '0');
  final List<_LineState> _lines = [];

  bool get _isReturn =>
      widget.kind == 'sale_return' || widget.kind == 'purchase_return';
  bool get _isQuote => widget.kind == 'quote';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _date.dispose();
    _due.dispose();
    _note.dispose();
    _docDiscount.dispose();
    _settleAmount.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  String _moneyText(int minor) {
    final app = context.app;
    return '${app.toman ? minor ~/ 10 : minor}';
  }

  String _qtyText(int milli) => formatQty(milli, fa: false).replaceAll(',', '');

  Future<void> _load() async {
    final app = context.app;
    try {
      _contacts = await app.repo.contacts();
      _products = await app.repo.products();
      _warehouses = await app.repo.warehouses();
      _cashAccounts = await app.repo.cashAccounts();
      if (_warehouses.isNotEmpty) _warehouseId = ri(_warehouses.first, 'id');
      if (_isReturn) {
        final srcKind = widget.kind == 'sale_return' ? 'sale' : 'purchase';
        _sourceDocs = (await app.repo.documents(
          srcKind,
        )).where((d) => rs(d, 'status') == 'posted').toList();
      }
      if (widget.id > 0) {
        final doc = await app.repo.document(widget.id);
        if (doc != null) {
          _contactId = doc['contact_id'] as int?;
          _warehouseId = doc['warehouse_id'] as int? ?? _warehouseId;
          _sourceDocumentId = doc['source_document_id'] as int?;
          _date.text = rs(doc, 'date');
          _due.text = rs(doc, 'due_date');
          _note.text = rs(doc, 'note');
          _reason = rs(doc, 'reason');
          if (_isReturn && _sourceDocumentId != null) {
            _returnable = await app.repo.returnableLines(_sourceDocumentId!);
          }
          final lines = await app.repo.documentLines(widget.id);
          var discountSum = 0;
          for (final l in lines) {
            discountSum += ri(l, 'discount');
            final srcLine = l['source_line_id'] as int?;
            int? maxQty;
            if (srcLine != null) {
              for (final r in _returnable) {
                if (ri(r, 'id') == srcLine) maxQty = ri(r, 'remaining_milli');
              }
            }
            _lines.add(
              _LineState(
                productId: ri(l, 'product_id'),
                productName: rs(l, 'product_name'),
                qty: TextEditingController(text: _qtyText(ri(l, 'qty_milli'))),
                price: TextEditingController(
                  text: _moneyText(ri(l, 'unit_price')),
                ),
                discount: TextEditingController(
                  text: _moneyText(ri(l, 'discount')),
                ),
                taxPct: TextEditingController(
                  text: '${ri(l, 'tax_bps') / 100}',
                ),
                sourceLineId: srcLine,
                maxQtyMilli: maxQty,
              ),
            );
          }
          _docDiscount.text = _moneyText(discountSum);
        }
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _loadSourceLines(int sourceId) async {
    final app = context.app;
    final source = await app.repo.document(sourceId);
    final lines = await app.repo.returnableLines(sourceId);
    if (!mounted) return;
    for (final l in _lines) {
      l.dispose();
    }
    _lines.clear();
    _returnable = lines;
    _docDiscount.text = '0';
    if (source != null) {
      _contactId = source['contact_id'] as int?;
      _warehouseId = source['warehouse_id'] as int? ?? _warehouseId;
    }
    for (final l in lines) {
      final remaining = ri(l, 'remaining_milli');
      if (remaining <= 0) continue;
      _lines.add(_returnLine(l, remaining));
    }
    setState(() {});
  }

  _LineState _returnLine(DbRow l, int qtyMilli) => _LineState(
    productId: ri(l, 'product_id'),
    productName: rs(l, 'product_name'),
    qty: TextEditingController(text: _qtyText(qtyMilli)),
    price: TextEditingController(text: _moneyText(ri(l, 'unit_price'))),
    discount: TextEditingController(text: '0'),
    taxPct: TextEditingController(text: '${ri(l, 'tax_bps') / 100}'),
    sourceLineId: ri(l, 'id'),
    maxQtyMilli: ri(l, 'remaining_milli'),
  );

  int _docDiscountMinor() =>
      parseMoney(_docDiscount.text, toman: context.app.toman) ?? 0;

  /// Line inputs with the document-level discount distributed over the
  /// lines in proportion to their gross amounts (integer arithmetic; the
  /// rounding remainder goes to the largest line).
  List<LineInput> _lineInputs() {
    final app = context.app;
    final list = _lines.map((l) {
      return LineInput(
        productId: l.productId,
        qtyMilli: parseQty(l.qty.text) ?? 0,
        unitPrice: parseMoney(l.price.text, toman: app.toman) ?? 0,
        discount: 0,
        taxBps: ((double.tryParse(normalizeDigits(l.taxPct.text)) ?? 0) * 100)
            .round(),
        sourceLineId: l.sourceLineId,
      );
    }).toList();
    final d = _docDiscountMinor();
    if (d > 0 && list.isNotEmpty) {
      final subtotal = list.fold(0, (a, l) => a + l.gross);
      if (subtotal > 0) {
        var used = 0;
        var maxI = 0;
        for (var i = 0; i < list.length; i++) {
          final share =
              (BigInt.from(d) *
                      BigInt.from(list[i].gross) ~/
                      BigInt.from(subtotal))
                  .toInt();
          list[i].discount = share;
          used += share;
          if (list[i].gross > list[maxI].gross) maxI = i;
        }
        list[maxI].discount += d - used;
      } else {
        list.first.discount = d;
      }
    }
    return list;
  }

  Future<int?> _save() async {
    final app = context.app;
    final fa = context.fa;
    if (_isReturn && _sourceDocumentId == null) {
      showError(
        context,
        tr(fa, 'فاکتور مبدأ را انتخاب کنید.', 'Select the original invoice.'),
      );
      return null;
    }
    if (_contactId == null) {
      showError(context, tr(fa, 'شخص را انتخاب کنید.', 'Select a contact.'));
      return null;
    }
    if (_warehouseId == null) {
      showError(
        context,
        tr(fa, 'انبار را انتخاب کنید.', 'Select a warehouse.'),
      );
      return null;
    }
    final d = parseMoney(_docDiscount.text, toman: app.toman);
    if (_docDiscount.text.trim().isNotEmpty && (d == null || d < 0)) {
      showError(context, tr(fa, 'تخفیف معتبر نیست.', 'Invalid discount.'));
      return null;
    }
    final lines = _lineInputs();
    final subtotal = lines.fold(0, (a, l) => a + l.gross);
    if ((d ?? 0) > subtotal) {
      showError(
        context,
        tr(
          fa,
          'تخفیف از جمع اقلام بیشتر است.',
          'Discount exceeds the line total.',
        ),
      );
      return null;
    }
    for (var i = 0; i < lines.length; i++) {
      final max = _lines[i].maxQtyMilli;
      if (max != null && lines[i].qtyMilli > max) {
        showError(
          context,
          tr(
            fa,
            'مقدار مرجوعی بیش از مقدار مجاز است.',
            'Return quantity exceeds the allowed amount.',
          ),
        );
        return null;
      }
    }
    final id = await app.repo.saveDraft(
      id: widget.id > 0 ? widget.id : null,
      kind: widget.kind,
      contactId: _contactId,
      warehouseId: _warehouseId,
      date: normalizeDigits(_date.text.trim()),
      dueDate: _due.text.trim(),
      lines: lines,
      sourceDocumentId: _sourceDocumentId,
      reason: _reason,
      note: _note.text.trim(),
    );
    app.bump();
    return id;
  }

  Future<void> _saveDraft() async {
    setState(() => _busy = true);
    try {
      final id = await _save();
      if (id != null && mounted) {
        showOk(context, 'پیش‌نویس ذخیره شد.', 'Draft saved.');
        context.pop();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _payKind =>
      widget.kind == 'purchase' || widget.kind == 'sale_return'
      ? 'payment'
      : 'receipt';

  Future<void> _post() async {
    final app = context.app;
    final fa = context.fa;
    // Settlement is validated before anything is written.
    var settleAmount = 0;
    if (_settle != _Settle.credit) {
      final a = parseMoney(_settleAmount.text, toman: app.toman);
      if (a == null || a < 0) {
        showError(context, tr(fa, 'مبلغ معتبر نیست.', 'Invalid amount.'));
        return;
      }
      final total = _lineInputs().fold(0, (s, l) => s + l.total);
      if (a > total) {
        showError(
          context,
          tr(
            fa,
            'مبلغ دریافت / پرداخت از جمع سند بیشتر است.',
            'Settled amount exceeds the document total.',
          ),
        );
        return;
      }
      if (a > 0 && _cashAccounts.isEmpty) {
        showError(
          context,
          tr(
            fa,
            'برای تسویه، ابتدا یک صندوق یا حساب بانکی تعریف کنید.',
            'Create a cash or bank account first.',
          ),
        );
        return;
      }
      settleAmount = a;
    }
    setState(() => _busy = true);
    try {
      final id = await _save();
      if (id == null) return;
      await app.repo.postDocument(id);
      app.bump();
      if (settleAmount > 0) {
        try {
          await app.repo.recordPayment(
            kind: _payKind,
            amount: settleAmount,
            date: normalizeDigits(_date.text.trim()),
            contactId: _contactId,
            cashAccountId: ri(_cashAccounts.first, 'id'),
            documentId: id,
          );
          app.bump();
        } catch (e) {
          if (mounted) showError(context, e);
        }
      }
      if (mounted) {
        showOk(context, 'سند ثبت شد.', 'Document posted.');
        context.pushReplacement('/document/$id');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// productLookup scanner mode (returnLineLookup for returns): resolves an
  /// exact registered code to a product and returns it to this draft.
  /// Never posts or moves stock.
  Future<void> _scanLine() async {
    final fa = context.fa;
    if (_isReturn && _sourceDocumentId == null) {
      showError(
        context,
        tr(
          fa,
          'ابتدا فاکتور مبدأ را انتخاب کنید.',
          'Select the original invoice first.',
        ),
      );
      return;
    }
    final code = await scanCode(context);
    if (code == null || !mounted) return;
    final product = await context.app.repo.productByBarcode(code);
    if (!mounted) return;
    if (product == null) {
      final manual = await confirmDialog(
        context,
        actionId: 'scan.unknown-code',
        titleFa: 'کد ناشناخته',
        titleEn: 'Unknown code',
        bodyFa: 'کالایی با کد $code ثبت نشده است. جستجوی دستی؟',
        bodyEn: 'No product is registered with code $code. Search manually?',
      );
      if (manual && mounted) await _addLine();
      return;
    }
    final pid = ri(product, 'id');
    if (_isReturn) {
      final eligible = _returnable
          .where(
            (r) => ri(r, 'product_id') == pid && ri(r, 'remaining_milli') > 0,
          )
          .toList();
      if (eligible.isEmpty) {
        showError(
          context,
          tr(
            fa,
            'این کالا در فاکتور مبدأ قابل برگشت نیست.',
            'This product is not returnable on the original invoice.',
          ),
        );
        return;
      }
      final src = eligible.first;
      final present = _lines
          .where((l) => l.sourceLineId == ri(src, 'id'))
          .toList();
      if (present.isEmpty) {
        setState(() => _lines.add(_returnLine(src, 1000)));
        return;
      }
      final l = present.first;
      final q = parseQty(l.qty.text) ?? 0;
      final max = l.maxQtyMilli ?? ri(src, 'remaining_milli');
      if (q + 1000 > max) {
        showError(
          context,
          tr(
            fa,
            'مقدار مرجوعی بیش از مقدار مجاز است.',
            'Return quantity exceeds the allowed amount.',
          ),
        );
        return;
      }
      final inc = await confirmDialog(
        context,
        actionId: 'scan.repeat',
        titleFa: 'افزایش مقدار؟',
        titleEn: 'Increase quantity?',
        bodyFa: '${rs(product, 'name')} در سند هست. یک عدد اضافه شود؟',
        bodyEn:
            '${rs(product, 'name')} is already on this draft. Add one more?',
      );
      if (!inc || !mounted) return;
      setState(() => l.qty.text = _qtyText(q + 1000));
      return;
    }
    final existing = _lines.where((l) => l.productId == pid).toList();
    if (existing.isNotEmpty) {
      final inc = await confirmDialog(
        context,
        actionId: 'scan.repeat',
        titleFa: 'افزایش مقدار؟',
        titleEn: 'Increase quantity?',
        bodyFa: '${rs(product, 'name')} در فاکتور هست. یک عدد اضافه شود؟',
        bodyEn:
            '${rs(product, 'name')} is already on this draft. Add one more?',
      );
      if (!inc || !mounted) return;
      final l = existing.first;
      final q = parseQty(l.qty.text) ?? 0;
      setState(() => l.qty.text = _qtyText(q + 1000));
      return;
    }
    _appendProduct(product);
  }

  void _appendProduct(DbRow picked) {
    final price = ri(
      picked,
      widget.kind == 'purchase' ? 'purchase_price' : 'sale_price',
    );
    setState(() {
      _lines.add(
        _LineState(
          productId: ri(picked, 'id'),
          productName: rs(picked, 'name'),
          qty: TextEditingController(text: '1'),
          price: TextEditingController(text: _moneyText(price)),
          discount: TextEditingController(text: '0'),
          taxPct: TextEditingController(text: '${ri(picked, 'tax_bps') / 100}'),
        ),
      );
    });
  }

  /// Product chooser (kit: product-picker) as a bottom sheet. For returns
  /// it lists only eligible lines of the original invoice.
  Future<void> _addLine() async {
    final fa = context.fa;
    final app = context.app;
    if (_isReturn && _sourceDocumentId == null) {
      showError(
        context,
        tr(
          fa,
          'ابتدا فاکتور مبدأ را انتخاب کنید.',
          'Select the original invoice first.',
        ),
      );
      return;
    }
    var search = '';
    final source = _isReturn
        ? _returnable
              .where(
                (r) =>
                    ri(r, 'remaining_milli') > 0 &&
                    !_lines.any((l) => l.sourceLineId == ri(r, 'id')),
              )
              .toList()
        : _products;
    final picked = await showModalBottomSheet<DbRow>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Kit.dark(context) ? Kit.dBg : Kit.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final s = normalizeForSearch(search);
          final rows = source.where((p) {
            final name = rs(p, _isReturn ? 'product_name' : 'name');
            return s.isEmpty ||
                normalizeForSearch(name).contains(s) ||
                rs(p, 'barcode').contains(search.trim()) ||
                rs(p, 'sku').contains(search.trim());
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.75,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: KitH2(tr(fa, 'جست‌وجوی کالا', 'Find product')),
                    ),
                    KitSearch(
                      fieldKey: const Key('document-edit.product-search'),
                      hint: tr(
                        fa,
                        'جست‌وجوی کالا یا بارکد…',
                        'Search product or barcode…',
                      ),
                      onChanged: (v) => setSheet(() => search = v),
                    ),
                    Flexible(
                      child: rows.isEmpty
                          ? SingleChildScrollView(
                              child: EmptyState(
                                faText: _isReturn
                                    ? 'ردیف قابل برگشتی باقی نمانده است.'
                                    : 'کالایی یافت نشد. ابتدا کالا را تعریف کنید.',
                                enText: _isReturn
                                    ? 'No returnable lines left.'
                                    : 'No product found. Create it first.',
                              ),
                            )
                          : KitSection(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              children: [
                                Flexible(
                                  child: ListView.builder(
                                    shrinkWrap: true,
                                    itemCount: rows.length,
                                    itemBuilder: (ctx, i) {
                                      final p = rows[i];
                                      final pid = ri(
                                        p,
                                        _isReturn ? 'product_id' : 'id',
                                      );
                                      return KitRecord(
                                        key: Key('document-edit.product.$pid'),
                                        title: rs(
                                          p,
                                          _isReturn ? 'product_name' : 'name',
                                        ),
                                        subtitle: _isReturn
                                            ? '${tr(fa, 'قابل برگشت', 'Returnable')}: ${formatQty(ri(p, 'remaining_milli'), fa: fa)} ${rs(p, 'product_unit')}'
                                            : '${tr(fa, 'موجودی', 'Stock')}: ${formatQty(ri(p, 'stock_milli'), fa: fa)}',
                                        status: formatMoney(
                                          ri(
                                            p,
                                            _isReturn
                                                ? 'unit_price'
                                                : widget.kind == 'purchase'
                                                ? 'purchase_price'
                                                : 'sale_price',
                                          ),
                                          fa: fa,
                                          toman: app.toman,
                                        ),
                                        divider: i < rows.length - 1,
                                        onTap: () => Navigator.pop(ctx, p),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    if (_isReturn) {
      setState(
        () => _lines.add(_returnLine(picked, ri(picked, 'remaining_milli'))),
      );
    } else {
      _appendProduct(picked);
    }
  }

  Future<void> _pickDate() async {
    final current = DateTime.tryParse(normalizeDigits(_date.text.trim()));
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date.text =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
  }

  String _title(bool fa) => switch (widget.kind) {
    'sale' => tr(fa, 'فاکتور فروش', 'Sales invoice'),
    'purchase' => tr(fa, 'فاکتور خرید', 'Purchase invoice'),
    'sale_return' => tr(fa, 'سند مرجوعی', 'Return document'),
    'purchase_return' => tr(fa, 'سند مرجوعی خرید', 'Purchase return'),
    'quote' => tr(fa, 'پیش‌فاکتور', 'Quotation'),
    _ => docKindLabel(fa, widget.kind),
  };

  List<(int, String)> _idItems(
    List<DbRow> rows,
    int? value,
    String Function(DbRow) label,
  ) {
    return [for (final r in rows) (ri(r, 'id'), label(r))];
  }

  int? _valueIn(List<(int, String)> items, int? v) =>
      items.any((e) => e.$1 == v) ? v : null;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    if (!_loaded) {
      return KitPage(
        title: _title(fa),
        bottomNav: const DocumentsNavBar(),
        children: const [
          Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    final inputs = _lineInputs();
    final tax = inputs.fold(0, (a, l) => a + l.tax);
    final total = inputs.fold(0, (a, l) => a + l.total);
    final unit = currencyUnit(fa, app.toman);

    final contactItems = _idItems(_contacts, _contactId, (r) => rs(r, 'name'));
    final warehouseItems = _idItems(
      _warehouses,
      _warehouseId,
      (r) => rs(r, 'name'),
    );
    final sourceItems = _idItems(
      _sourceDocs,
      _sourceDocumentId,
      (d) =>
          '${rs(d, 'number')} — ${rs(d, 'contact_name')} — ${formatDate(rs(d, 'date'), fa: fa, jalali: app.jalali)}',
    );
    final reasonItems = <(String, String)>[
      ('سالم', tr(fa, 'سالم', 'Intact')),
      ('معیوب', tr(fa, 'معیوب', 'Defective')),
      if (_reason.isNotEmpty && _reason != 'سالم' && _reason != 'معیوب')
        (_reason, _reason),
    ];

    return KitPage(
      title: _title(fa),
      bottomNav: const DocumentsNavBar(),
      children: [
        KitNotice(
          _isReturn
              ? tr(
                  fa,
                  'سند برگشت مستقل و مرتبط با فاکتور مبدأ',
                  'A separate return document linked to the original invoice',
                )
              : tr(
                  fa,
                  'پیش‌نویس بدون اثر مالی و انبار',
                  'Drafts have no financial or stock effect',
                ),
        ),
        KitPair(
          KitButton(
            tr(fa, 'اسکن بارکد / QR', 'Scan barcode / QR'),
            key: const Key('document-edit.scan'),
            icon: 'scan',
            margin: const EdgeInsets.only(bottom: 4),
            onPressed: _busy ? null : _scanLine,
          ),
          KitButton(
            tr(fa, 'جست‌وجوی کالا', 'Find product'),
            key: const Key('document-edit.find-product'),
            icon: 'search',
            margin: const EdgeInsets.only(bottom: 4),
            onPressed: _busy ? null : _addLine,
          ),
        ),
        KitSection(
          title: tr(fa, 'اطلاعات سند', 'Document details'),
          children: [
            KitSelect<int>(
              key: ValueKey('contact-$_contactId'),
              fieldKey: const Key('document-edit.contact'),
              label: counterpartyLabel(fa, widget.kind),
              value: _valueIn(contactItems, _contactId),
              items: contactItems,
              onChanged: (v) => setState(() => _contactId = v),
            ),
            KitSelect<int>(
              key: ValueKey('warehouse-$_warehouseId'),
              fieldKey: const Key('document-edit.warehouse'),
              label: tr(fa, 'انبار', 'Warehouse'),
              value: _valueIn(warehouseItems, _warehouseId),
              items: warehouseItems,
              onChanged: (v) => setState(() => _warehouseId = v),
            ),
            if (_isReturn) ...[
              KitSelect<int>(
                key: ValueKey('source-$_sourceDocumentId'),
                fieldKey: const Key('return-edit.source'),
                label: tr(fa, 'فاکتور مبدأ', 'Original invoice'),
                value: _valueIn(sourceItems, _sourceDocumentId),
                items: sourceItems,
                onChanged: (v) {
                  setState(() => _sourceDocumentId = v);
                  if (v != null) _loadSourceLines(v);
                },
              ),
              KitSelect<String>(
                fieldKey: const Key('return-edit.reason'),
                label: tr(fa, 'علت برگشت', 'Return reason'),
                value: _reason.isEmpty ? null : _reason,
                items: reasonItems,
                onChanged: (v) => setState(() => _reason = v ?? ''),
              ),
            ],
            KitField(
              fieldKey: const Key('document-edit.date'),
              label: tr(fa, 'تاریخ', 'Date'),
              controller: _date,
              hint: 'YYYY-MM-DD',
              ltr: true,
              keyboardType: TextInputType.datetime,
              suffix: IconButton(
                key: const Key('document-edit.date-picker'),
                onPressed: _pickDate,
                icon: KitIcon(
                  'calendar',
                  size: 20,
                  color: Kit.mutedOf(context),
                ),
              ),
            ),
          ],
        ),
        KitSection(
          title: tr(fa, 'اقلام سند', 'Document items'),
          children: [
            if (_lines.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: KitSmall(
                  _isReturn && _sourceDocumentId == null
                      ? tr(
                          fa,
                          'ابتدا فاکتور مبدأ را انتخاب کنید.',
                          'Select the original invoice first.',
                        )
                      : tr(
                          fa,
                          'هنوز کالایی اضافه نشده است.',
                          'No items added yet.',
                        ),
                ),
              ),
            for (var i = 0; i < _lines.length; i++)
              _lineItem(context, i, inputs[i], unit, fa),
            KitButton(
              tr(fa, 'افزودن کالا', 'Add product'),
              key: const Key('document-edit.add-line'),
              primary: true,
              onPressed: _busy ? null : _addLine,
            ),
          ],
        ),
        KitSection(
          title: tr(fa, 'خلاصه مبلغ', 'Amount summary'),
          children: [
            KitField(
              fieldKey: const Key('document-edit.discount'),
              label: tr(fa, 'تخفیف', 'Discount'),
              controller: _docDiscount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
            KitRecord(
              key: const Key('document-edit.total'),
              title: tr(fa, 'جمع', 'Total'),
              subtitle: tax != 0
                  ? '${tr(fa, 'شامل مالیات', 'Incl. tax')} ${amountDigits(tax, fa: fa, toman: app.toman)} $unit'
                  : null,
              status: amountDigits(total, fa: fa, toman: app.toman),
              showChevron: false,
            ),
            if (!_isQuote) ...[
              KitSelect<_Settle>(
                fieldKey: const Key('document-edit.settlement'),
                label: tr(fa, 'روش تسویه', 'Settlement'),
                value: _settle,
                items: [
                  (_Settle.credit, tr(fa, 'نسیه', 'On credit')),
                  (_Settle.cash, tr(fa, 'نقد', 'Cash')),
                  (_Settle.mixed, tr(fa, 'ترکیبی', 'Mixed')),
                ],
                onChanged: (v) => setState(() {
                  _settle = v ?? _Settle.credit;
                  if (_settle == _Settle.cash) {
                    _settleAmount.text = _moneyText(total);
                  } else if (_settle == _Settle.credit) {
                    _settleAmount.text = '0';
                  }
                }),
              ),
              KitField(
                key: ValueKey('settle-amount-${_settle.name}'),
                fieldKey: const Key('document-edit.settle-amount'),
                label: tr(fa, 'مبلغ دریافت / پرداخت', 'Received / paid amount'),
                controller: _settleAmount,
                readOnly: _settle == _Settle.credit,
                keyboardType: TextInputType.number,
              ),
              if (_settle != _Settle.credit)
                KitSmall(
                  _cashAccounts.isEmpty
                      ? tr(
                          fa,
                          'صندوق یا حساب بانکی تعریف نشده است.',
                          'No cash or bank account is defined.',
                        )
                      : '${tr(fa, 'هنگام ثبت قطعی در', 'Recorded on posting to')} ${rs(_cashAccounts.first, 'name')}',
                ),
            ],
          ],
        ),
        if (!_isQuote)
          KitButton(
            tr(fa, 'ثبت قطعی', 'Post'),
            key: const Key('document-edit.post'),
            primary: true,
            busy: _busy,
            margin: const EdgeInsets.only(top: 4, bottom: 10),
            onPressed: _busy ? null : _post,
          ),
        KitButton(
          _isQuote
              ? tr(fa, 'ذخیره پیش‌فاکتور', 'Save quotation')
              : tr(fa, 'ذخیره پیش‌نویس', 'Save draft'),
          key: const Key('document-edit.save-draft'),
          primary: true,
          margin: const EdgeInsets.only(bottom: 10),
          onPressed: _busy ? null : _saveDraft,
        ),
      ],
    );
  }

  Widget _lineItem(
    BuildContext context,
    int i,
    LineInput input,
    String unit,
    bool fa,
  ) {
    final l = _lines[i];
    final taxPct = double.tryParse(normalizeDigits(l.taxPct.text)) ?? 0;
    final small = [
      unit,
      if (taxPct != 0)
        '${tr(fa, 'مالیات', 'Tax')} ${fa ? toFaDigits(_trimNum(taxPct)) : _trimNum(taxPct)}٪',
      if (l.maxQtyMilli != null)
        '${tr(fa, 'حداکثر قابل برگشت', 'Max returnable')}: ${formatQty(l.maxQtyMilli!, fa: fa)}',
    ].join(' · ');
    return KitItem(
      key: Key('document-edit.line.$i'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.productName,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Kit.textOf(context),
                  ),
                ),
              ),
              InkWell(
                key: Key('document-edit.line.$i.remove'),
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _lines.removeAt(i).dispose()),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Semantics(
                    label: tr(fa, 'حذف ردیف', 'Remove line'),
                    button: true,
                    child: KitIcon(
                      'close',
                      size: 18,
                      color: Kit.mutedOf(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
          KitPair(
            KitField(
              fieldKey: Key('document-edit.line.$i.qty'),
              label: tr(fa, 'تعداد', 'Quantity'),
              controller: l.qty,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            KitField(
              fieldKey: Key('document-edit.line.$i.price'),
              label: tr(fa, 'قیمت واحد', 'Unit price'),
              controller: l.price,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
          ),
          KitSmall(small),
        ],
      ),
    );
  }

  static String _trimNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}

// ---------------------------------------------------------------------------
// invoice-view
// ---------------------------------------------------------------------------

class DocumentDetailPage extends StatelessWidget {
  const DocumentDetailPage({super.key, required this.id});
  final int id;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return AsyncView<({DbRow? doc, List<DbRow> lines, List<DbRow> journals})>(
      future: () async {
        final doc = await app.repo.document(id);
        final lines = await app.repo.documentLines(id);
        final journals = await app.repo.q(
          'SELECT * FROM journal_entries WHERE document_id=? ORDER BY id',
          [id],
        );
        return (doc: doc, lines: lines, journals: journals);
      },
      builder: (context, data) {
        final d = data.doc;
        if (d == null) {
          return KitPage(
            title: tr(fa, 'جزئیات سند', 'Document details'),
            bottomNav: const DocumentsNavBar(),
            children: const [
              KitSection(
                children: [
                  EmptyState(
                    faText: 'سند یافت نشد.',
                    enText: 'Document not found.',
                  ),
                ],
              ),
            ],
          );
        }
        final status = rs(d, 'status');
        final kind = rs(d, 'kind');
        final isVoid = status == 'void' || status == 'voided';
        return KitPage(
          title: tr(
            fa,
            'جزئیات سند ${docKindLabel(fa, kind)}',
            '${docKindLabel(fa, kind)} details',
          ),
          bottomNav: const DocumentsNavBar(),
          children: [
            DocumentSummarySection(doc: d, lines: data.lines),
            KitButton(
              tr(fa, 'پیش‌نمایش چاپ', 'Print preview'),
              key: const Key('document.print'),
              icon: 'print',
              margin: const EdgeInsets.only(bottom: 10),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => InvoicePrintPage(id: id)),
              ),
            ),
            KitButton(
              tr(fa, 'خروجی PDF', 'Export PDF'),
              key: const Key('document.pdf'),
              icon: 'pdf',
              margin: const EdgeInsets.only(bottom: 10),
              onPressed: () => context.push('/document-pdf/$id'),
            ),
            if (isInvoiceKind(kind))
              KitButton(
                tr(fa, 'کد QR فاکتور', 'Invoice QR code'),
                key: const Key('document.qr'),
                icon: 'qr',
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => InvoiceQrPage(id: id)),
                ),
              ),
            if (status == 'draft' || (status == 'posted' && kind != 'quote'))
              KitButton(
                tr(fa, 'اصلاح سند', 'Correct document'),
                key: const Key('document.edit'),
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () async {
                  if (status == 'draft') {
                    context.push('/document-edit/$kind/$id');
                    return;
                  }
                  final ok = await confirmDialog(
                    context,
                    actionId: 'document.correct',
                    titleFa: 'اصلاح سند قطعی؟',
                    titleEn: 'Correct a posted document?',
                    bodyFa:
                        'سند فعلی باطل می‌شود (سند برگشتی ثبت می‌شود) و یک پیش‌نویس اصلاحی از آن ساخته می‌شود.',
                    bodyEn:
                        'This document is voided (a reversal is posted) and a correction draft is created from it.',
                  );
                  if (!ok || !context.mounted) return;
                  await _run(context, () async {
                    final newId = await app.repo.duplicateDocument(id);
                    try {
                      await app.repo.voidDocument(id, 'correction');
                    } catch (e) {
                      await app.repo.deleteDraft(newId);
                      rethrow;
                    }
                    app.bump();
                    if (context.mounted) {
                      context.push('/document-edit/$kind/$newId');
                    }
                  });
                },
              ),
            if (status == 'posted')
              KitButton(
                tr(fa, 'ابطال سند', 'Void document'),
                key: const Key('document.void'),
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    actionId: 'document.void',
                    titleFa: 'ابطال سند؟',
                    titleEn: 'Void document?',
                    bodyFa: 'سند برگشتی ثبت می‌شود و سند اصلی حذف نمی‌شود.',
                    bodyEn: 'A reversal is posted; the original is kept.',
                    destructive: true,
                  );
                  if (!ok || !context.mounted) return;
                  await _run(context, () async {
                    await app.repo.voidDocument(id, 'voided in app');
                    app.bump();
                  });
                },
              ),
            if (status == 'draft')
              KitButton(
                tr(fa, 'حذف پیش‌نویس', 'Delete draft'),
                key: const Key('document.delete-draft'),
                danger: true,
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    actionId: 'document.delete-draft',
                    titleFa: 'حذف پیش‌نویس؟',
                    titleEn: 'Delete draft?',
                    destructive: true,
                  );
                  if (!ok || !context.mounted) return;
                  await _run(context, () async {
                    await app.repo.deleteDraft(id);
                    app.bump();
                    if (context.mounted) context.pop();
                  });
                },
              ),
            if (status == 'posted' && isInvoiceKind(kind))
              KitButton(
                kind == 'sale'
                    ? tr(fa, 'برگشت از فروش', 'Sales return')
                    : tr(fa, 'برگشت از خرید', 'Purchase return'),
                key: const Key('document.return'),
                icon: 'return',
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () =>
                    context.push('/document-edit/${kind}_return/0'),
              ),
            // Further real actions on this document.
            if (status == 'draft' && kind != 'quote')
              KitButton(
                tr(fa, 'ثبت قطعی', 'Post'),
                key: const Key('document.post'),
                icon: 'check',
                primary: true,
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () => _run(context, () async {
                  await app.repo.postDocument(id);
                  app.bump();
                }),
              ),
            if (kind == 'quote')
              KitButton(
                tr(fa, 'تبدیل به فاکتور فروش', 'Convert to sales invoice'),
                key: const Key('document.convert'),
                icon: 'arrow',
                primary: true,
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () => _run(context, () async {
                  final newId = await app.repo.duplicateDocument(
                    id,
                    asKind: 'sale',
                  );
                  app.bump();
                  if (context.mounted) {
                    context.push('/document-edit/sale/$newId');
                  }
                }),
              ),
            if (status == 'posted')
              KitButton(
                kind == 'purchase' || kind == 'sale_return'
                    ? tr(fa, 'پرداخت', 'Pay')
                    : tr(fa, 'دریافت', 'Receive'),
                key: const Key('document.receive-pay'),
                icon: 'wallet',
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () => context.push(
                  '/payment-edit/${kind == 'purchase' || kind == 'sale_return' ? 'payment' : 'receipt'}',
                ),
              ),
            if (!isVoid)
              KitButton(
                tr(fa, 'تکثیر به پیش‌نویس', 'Duplicate as draft'),
                key: const Key('document.duplicate'),
                margin: const EdgeInsets.only(bottom: 10),
                onPressed: () => _run(context, () async {
                  final newId = await app.repo.duplicateDocument(id);
                  app.bump();
                  if (context.mounted) {
                    context.push('/document-edit/$kind/$newId');
                  }
                }),
              ),
            if (data.journals.isNotEmpty)
              KitSection(
                title: tr(fa, 'اسناد حسابداری مرتبط', 'Linked journals'),
                children: [
                  for (var i = 0; i < data.journals.length; i++)
                    KitRecord(
                      key: Key(
                        'document.journal.${ri(data.journals[i], 'id')}',
                      ),
                      title: rs(data.journals[i], 'note').isEmpty
                          ? '#${ri(data.journals[i], 'id')}'
                          : rs(data.journals[i], 'note'),
                      subtitle: formatDate(
                        rs(data.journals[i], 'date'),
                        fa: fa,
                        jalali: app.jalali,
                      ),
                      divider: i < data.journals.length - 1,
                      onTap: () => context.push(
                        '/journal/${ri(data.journals[i], 'id')}',
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
