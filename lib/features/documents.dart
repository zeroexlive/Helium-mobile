import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../data/repository.dart';
import '../widgets/common.dart';
import 'catalog.dart' show docKindLabel, docStatusLabel;
import 'scanner.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key, required this.kind});
  final String kind;

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(docKindLabel(fa, widget.kind))),
      floatingActionButton: FloatingActionButton.extended(
        key: Key('documents.${widget.kind}.new'),
        onPressed: () => context.push('/document-edit/${widget.kind}/0'),
        icon: KitIcon('plus'),
        label: Text(tr(fa, 'سند جدید', 'New document')),
      ),
      body: Column(
        children: [
          SearchField(
            actionId: 'documents.search',
            onChanged: (v) => setState(() => _search = v),
          ),
          Expanded(
            child: AsyncView<List<DbRow>>(
              future: () => app.repo.documents(widget.kind, search: _search),
              builder: (context, rows) {
                if (rows.isEmpty) {
                  return EmptyState(
                    faText: 'سندی ثبت نشده است.',
                    enText: 'No documents yet.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final d = rows[i];
                    return Card(
                      child: ListTile(
                        key: Key('documents.open.${ri(d, 'id')}'),
                        leading: const CircleAvatar(child: KitIcon('receipt')),
                        title: Text(
                          '${docKindLabel(fa, widget.kind)} ${rs(d, 'number')}',
                        ),
                        subtitle: Text(
                          [
                            rs(d, 'contact_name'),
                            formatDate(
                              rs(d, 'date'),
                              fa: fa,
                              jalali: app.jalali,
                            ),
                            docStatusLabel(fa, rs(d, 'status')),
                          ].where((s) => s.isNotEmpty).join(' • '),
                        ),
                        trailing: MoneyText(ri(d, 'total')),
                        onTap: () => context.push('/document/${ri(d, 'id')}'),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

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
  int? _contactId;
  int? _warehouseId;
  int? _sourceDocumentId;
  final _date = TextEditingController(text: todayIso());
  final _due = TextEditingController();
  final _note = TextEditingController();
  final _reason = TextEditingController();
  final List<_LineState> _lines = [];

  bool get _isReturn =>
      widget.kind == 'sale_return' || widget.kind == 'purchase_return';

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
    _reason.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  String _moneyText(int minor) {
    final app = context.app;
    return '${app.toman ? minor ~/ 10 : minor}';
  }

  Future<void> _load() async {
    final app = context.app;
    _contacts = await app.repo.contacts();
    _products = await app.repo.products();
    _warehouses = await app.repo.warehouses();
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
        _reason.text = rs(doc, 'reason');
        final lines = await app.repo.documentLines(widget.id);
        for (final l in lines) {
          _lines.add(
            _LineState(
              productId: ri(l, 'product_id'),
              productName: rs(l, 'product_name'),
              qty: TextEditingController(
                text: formatQty(ri(l, 'qty_milli'), fa: false),
              ),
              price: TextEditingController(
                text: _moneyText(ri(l, 'unit_price')),
              ),
              discount: TextEditingController(
                text: _moneyText(ri(l, 'discount')),
              ),
              taxPct: TextEditingController(text: '${ri(l, 'tax_bps') / 100}'),
              sourceLineId: l['source_line_id'] as int?,
            ),
          );
        }
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _loadSourceLines(int sourceId) async {
    final app = context.app;
    final source = await app.repo.document(sourceId);
    final lines = await app.repo.returnableLines(sourceId);
    for (final l in _lines) {
      l.dispose();
    }
    _lines.clear();
    if (source != null) {
      _contactId = source['contact_id'] as int?;
      _warehouseId = source['warehouse_id'] as int? ?? _warehouseId;
    }
    for (final l in lines) {
      final remaining = ri(l, 'remaining_milli');
      if (remaining <= 0) continue;
      _lines.add(
        _LineState(
          productId: ri(l, 'product_id'),
          productName: rs(l, 'product_name'),
          qty: TextEditingController(text: formatQty(remaining, fa: false)),
          price: TextEditingController(text: _moneyText(ri(l, 'unit_price'))),
          discount: TextEditingController(text: '0'),
          taxPct: TextEditingController(text: '${ri(l, 'tax_bps') / 100}'),
          sourceLineId: ri(l, 'id'),
          maxQtyMilli: remaining,
        ),
      );
    }
    setState(() {});
  }

  List<LineInput> _lineInputs() {
    final app = context.app;
    return _lines.map((l) {
      return LineInput(
        productId: l.productId,
        qtyMilli: parseQty(l.qty.text) ?? 0,
        unitPrice: parseMoney(l.price.text, toman: app.toman) ?? 0,
        discount: parseMoney(l.discount.text, toman: app.toman) ?? 0,
        taxBps: ((double.tryParse(normalizeDigits(l.taxPct.text)) ?? 0) * 100)
            .round(),
        sourceLineId: l.sourceLineId,
      );
    }).toList();
  }

  Future<int?> _save() async {
    final app = context.app;
    if (_contactId == null) {
      showError(
        context,
        tr(context.fa, 'شخص را انتخاب کنید.', 'Select a contact.'),
      );
      return null;
    }
    if (_warehouseId == null) {
      showError(
        context,
        tr(context.fa, 'انبار را انتخاب کنید.', 'Select a warehouse.'),
      );
      return null;
    }
    final lines = _lineInputs();
    for (var i = 0; i < lines.length; i++) {
      final max = _lines[i].maxQtyMilli;
      if (max != null && lines[i].qtyMilli > max) {
        showError(
          context,
          tr(
            context.fa,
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
      date: _date.text.trim(),
      dueDate: _due.text.trim(),
      lines: lines,
      sourceDocumentId: _sourceDocumentId,
      reason: _reason.text.trim(),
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

  Future<void> _post() async {
    final app = context.app;
    setState(() => _busy = true);
    try {
      final id = await _save();
      if (id == null) return;
      await app.repo.postDocument(id);
      app.bump();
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

  /// productLookup scanner mode: resolves an exact registered code to
  /// a product and returns it to this draft. Never posts or moves stock.
  Future<void> _scanLine() async {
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
    final existing = _lines.where((l) => l.productId == pid).toList();
    if (existing.isNotEmpty) {
      final inc = await confirmDialog(
        context,
        actionId: 'scan.repeat',
        titleFa: 'افزایش مقدار؟',
        titleEn: 'Increase quantity?',
        bodyFa: '${rs(product, 'name')} در فاکتور هست. یک عدد اضافه شود؟',
        bodyEn: '${rs(product, 'name')} is already on this draft. Add one more?',
      );
      if (!inc || !mounted) return;
      final l = existing.first;
      final q = parseQty(l.qty.text) ?? 0;
      setState(() {
        l.qty.text = formatQty(q + 1000, fa: false).replaceAll(',', '');
      });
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

  Future<void> _addLine() async {
    final fa = context.fa;
    var search = '';
    final picked = await showModalBottomSheet<DbRow>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final rows = _products.where((p) {
            final s = normalizeForSearch(search);
            return s.isEmpty ||
                normalizeForSearch(rs(p, 'name')).contains(s) ||
                rs(p, 'barcode').contains(search.trim()) ||
                rs(p, 'sku').contains(search.trim());
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      key: const Key('document-edit.product-search'),
                      autofocus: true,
                      onChanged: (v) => setState(() => search = v),
                      decoration: InputDecoration(
                        hintText: tr(
                          fa,
                          'جستجوی کالا یا بارکد…',
                          'Search product or barcode…',
                        ),
                        prefixIcon: KitIcon('search'),
                      ),
                    ),
                  ),
                  Flexible(
                    child: rows.isEmpty
                        ? EmptyState(
                            faText:
                                'کالایی یافت نشد. ابتدا کالا را تعریف کنید.',
                            enText: 'No product found. Create it first.',
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: rows.length,
                            itemBuilder: (ctx, i) {
                              final p = rows[i];
                              return ListTile(
                                key: Key(
                                  'document-edit.product.${ri(p, 'id')}',
                                ),
                                title: Text(rs(p, 'name')),
                                subtitle: Text(
                                  '${tr(fa, 'موجودی', 'Stock')}: ${formatQty(ri(p, 'stock_milli'), fa: fa)}',
                                ),
                                trailing: MoneyText(
                                  ri(
                                    p,
                                    widget.kind == 'purchase'
                                        ? 'purchase_price'
                                        : 'sale_price',
                                  ),
                                ),
                                onTap: () => Navigator.pop(ctx, p),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    _appendProduct(picked);
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(title: Text(docKindLabel(fa, widget.kind))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final inputs = _lineInputs();
    final subtotal = inputs.fold(0, (a, l) => a + l.gross);
    final discount = inputs.fold(0, (a, l) => a + l.discount);
    final tax = inputs.fold(0, (a, l) => a + l.tax);
    final total = inputs.fold(0, (a, l) => a + l.total);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${docKindLabel(fa, widget.kind)}${widget.id > 0 ? '' : ' ${tr(fa, 'جدید', 'new')}'}',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isReturn)
            RowPicker(
              key: const Key('return-edit.source'),
              labelFa: 'فاکتور مرجع',
              labelEn: 'Original invoice',
              rows: _sourceDocs,
              value: _sourceDocumentId,
              labelOf: (d) =>
                  '${docKindLabel(fa, rs(d, 'kind'))} ${rs(d, 'number')} — ${rs(d, 'contact_name')}',
              onChanged: (v) {
                setState(() => _sourceDocumentId = v);
                if (v != null) _loadSourceLines(v);
              },
            ),
          RowPicker(
            key: const Key('document-edit.contact'),
            labelFa: 'شخص',
            labelEn: 'Contact',
            rows: _contacts,
            value: _contactId,
            onChanged: (v) => setState(() => _contactId = v),
          ),
          RowPicker(
            key: const Key('document-edit.warehouse'),
            labelFa: 'انبار',
            labelEn: 'Warehouse',
            rows: _warehouses,
            value: _warehouseId,
            onChanged: (v) => setState(() => _warehouseId = v),
          ),
          Row(
            children: [
              Expanded(
                child: TextFieldX(
                  key: const Key('document-edit.date'),
                  controller: _date,
                  labelFa: 'تاریخ (YYYY-MM-DD)',
                  labelEn: 'Date (YYYY-MM-DD)',
                  textDirection: TextDirection.ltr,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFieldX(
                  controller: _due,
                  labelFa: 'سررسید (اختیاری)',
                  labelEn: 'Due date (optional)',
                  textDirection: TextDirection.ltr,
                ),
              ),
            ],
          ),
          if (_isReturn)
            TextFieldX(
              controller: _reason,
              labelFa: 'دلیل مرجوعی',
              labelEn: 'Return reason',
            ),
          SectionTitle(tr(fa, 'ردیف‌ها', 'Lines')),
          ..._lines.asMap().entries.map((entry) {
            final i = entry.key;
            final l = entry.value;
            return Card(
              key: Key('document-edit.line.$i'),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.productName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          key: Key('document-edit.line.$i.remove'),
                          icon: KitIcon('close'),
                          onPressed: () => setState(() {
                            _lines.removeAt(i).dispose();
                          }),
                        ),
                      ],
                    ),
                    if (l.maxQtyMilli != null)
                      Text(
                        '${tr(fa, 'حداکثر قابل برگشت', 'Max returnable')}: ${formatQty(l.maxQtyMilli!, fa: fa)}',
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFieldX(
                            controller: l.qty,
                            labelFa: 'مقدار',
                            labelEn: 'Quantity',
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFieldX(
                            controller: l.price,
                            labelFa: 'قیمت واحد',
                            labelEn: 'Unit price',
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFieldX(
                            controller: l.discount,
                            labelFa: 'تخفیف ردیف',
                            labelEn: 'Line discount',
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFieldX(
                            controller: l.taxPct,
                            labelFa: 'مالیات ٪',
                            labelEn: 'Tax %',
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: MoneyText(
                        inputs[i].total,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (!_isReturn)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('document-edit.add-line'),
                    onPressed: _addLine,
                    icon: KitIcon('plus'),
                    label: Text(tr(fa, 'افزودن کالا', 'Add product')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('document-edit.scan'),
                    onPressed: _scanLine,
                    icon: KitIcon('scan'),
                    label: Text(tr(fa, 'اسکن بارکد', 'Scan barcode')),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _totalRow(fa, 'جمع', 'Subtotal', subtotal, app.toman),
                  _totalRow(fa, 'تخفیف', 'Discount', discount, app.toman),
                  _totalRow(fa, 'مالیات', 'Tax', tax, app.toman),
                  const Divider(),
                  _totalRow(
                    fa,
                    'مبلغ قابل پرداخت',
                    'Total',
                    total,
                    app.toman,
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          TextFieldX(controller: _note, labelFa: 'یادداشت', labelEn: 'Note'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('document-edit.save-draft'),
                  onPressed: _busy ? null : _saveDraft,
                  child: Text(tr(fa, 'ذخیره پیش‌نویس', 'Save draft')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('document-edit.post'),
                  onPressed: _busy || widget.kind == 'quote' ? null : _post,
                  child: Text(
                    widget.kind == 'quote'
                        ? tr(
                            fa,
                            'پیش‌فاکتور ثبت قطعی ندارد',
                            'Quotes are not posted',
                          )
                        : tr(fa, 'ثبت قطعی', 'Post'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _totalRow(
    bool fa,
    String faLabel,
    String enLabel,
    int minor,
    bool toman, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            tr(fa, faLabel, enLabel),
            style: bold
                ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)
                : null,
          ),
          MoneyText(
            minor,
            style: bold
                ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)
                : null,
          ),
        ],
      ),
    );
  }
}

class DocumentDetailPage extends StatelessWidget {
  const DocumentDetailPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'جزئیات سند', 'Document details'))),
      body: AsyncView<({DbRow? doc, List<DbRow> lines, List<DbRow> journals})>(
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
            return EmptyState(
              faText: 'سند یافت نشد.',
              enText: 'Document not found.',
            );
          }
          final status = rs(d, 'status');
          final kind = rs(d, 'kind');
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  title: Text(
                    '${docKindLabel(fa, kind)} ${rs(d, 'number')}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  subtitle: Text(
                    [
                      rs(d, 'contact_name'),
                      rs(d, 'warehouse_name'),
                      formatDate(rs(d, 'date'), fa: fa, jalali: app.jalali),
                      docStatusLabel(fa, status),
                    ].where((s) => s.isNotEmpty).join(' • '),
                  ),
                  trailing: MoneyText(
                    ri(d, 'total'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
              ...data.lines.map(
                (l) => Card(
                  child: ListTile(
                    title: Text(rs(l, 'product_name')),
                    subtitle: Text(
                      '${formatQty(ri(l, 'qty_milli'), fa: fa)} ${rs(l, 'product_unit')} × ${formatMoney(ri(l, 'unit_price'), fa: fa, toman: app.toman)}',
                    ),
                    trailing: MoneyText(ri(l, 'line_total')),
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _row(fa, 'جمع', 'Subtotal', ri(d, 'subtotal')),
                      _row(fa, 'تخفیف', 'Discount', ri(d, 'discount')),
                      _row(fa, 'مالیات', 'Tax', ri(d, 'tax')),
                      if (ri(d, 'cogs_total') != 0)
                        _row(fa, 'بهای تمام‌شده', 'COGS', ri(d, 'cogs_total')),
                      const Divider(),
                      _row(fa, 'مبلغ کل', 'Total', ri(d, 'total'), bold: true),
                    ],
                  ),
                ),
              ),
              if (rs(d, 'note').isNotEmpty)
                Card(child: ListTile(title: Text(rs(d, 'note')))),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (status == 'draft')
                    FilledButton.icon(
                      key: const Key('document.edit'),
                      onPressed: () => context.push('/document-edit/$kind/$id'),
                      icon: KitIcon('edit'),
                      label: Text(tr(fa, 'ویرایش پیش‌نویس', 'Edit draft')),
                    ),
                  if (status == 'draft' && kind != 'quote')
                    FilledButton.icon(
                      key: const Key('document.post'),
                      onPressed: () async {
                        try {
                          await app.repo.postDocument(id);
                          app.bump();
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      },
                      icon: KitIcon('check'),
                      label: Text(tr(fa, 'ثبت قطعی', 'Post')),
                    ),
                  if (kind == 'quote')
                    FilledButton.icon(
                      key: const Key('document.convert'),
                      onPressed: () async {
                        try {
                          final newId = await app.repo.duplicateDocument(
                            id,
                            asKind: 'sale',
                          );
                          app.bump();
                          if (context.mounted) {
                            context.push('/document-edit/sale/$newId');
                          }
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      },
                      icon: KitIcon('arrow'),
                      label: Text(
                        tr(
                          fa,
                          'تبدیل به فاکتور فروش',
                          'Convert to sale invoice',
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    key: const Key('document.pdf'),
                    onPressed: () => context.push('/document-pdf/$id'),
                    icon: KitIcon('pdf'),
                    label: Text(
                      tr(fa, 'PDF / چاپ / اشتراک', 'PDF / print / share'),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('document.duplicate'),
                    onPressed: () async {
                      try {
                        final newId = await app.repo.duplicateDocument(id);
                        app.bump();
                        if (context.mounted) {
                          context.push('/document-edit/$kind/$newId');
                        }
                      } catch (e) {
                        if (context.mounted) showError(context, e);
                      }
                    },
                    icon: KitIcon('share'),
                    label: Text(
                      tr(fa, 'تکثیر به پیش‌نویس', 'Duplicate as draft'),
                    ),
                  ),
                  if (status == 'posted' &&
                      (kind == 'sale' || kind == 'purchase'))
                    OutlinedButton.icon(
                      key: const Key('document.return'),
                      onPressed: () =>
                          context.push('/document-edit/${kind}_return/0'),
                      icon: KitIcon('return'),
                      label: Text(tr(fa, 'ثبت مرجوعی', 'Record return')),
                    ),
                  if (status == 'posted')
                    OutlinedButton.icon(
                      key: const Key('document.receive-pay'),
                      onPressed: () => context.push(
                        '/payment-edit/${kind == 'purchase' || kind == 'sale_return' ? 'payment' : 'receipt'}',
                      ),
                      icon: KitIcon('wallet'),
                      label: Text(
                        kind == 'purchase' || kind == 'sale_return'
                            ? tr(fa, 'پرداخت', 'Pay')
                            : tr(fa, 'دریافت', 'Receive'),
                      ),
                    ),
                  if (status == 'posted')
                    OutlinedButton.icon(
                      key: const Key('document.void'),
                      onPressed: () async {
                        final ok = await confirmDialog(
                          context,
                          actionId: 'document.void',
                          titleFa: 'ابطال سند؟',
                          titleEn: 'Void document?',
                          bodyFa:
                              'سند برگشتی ثبت می‌شود و سند اصلی حذف نمی‌شود.',
                          bodyEn: 'A reversal is posted; the original is kept.',
                          destructive: true,
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await app.repo.voidDocument(id, 'voided in app');
                          app.bump();
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      },
                      icon: KitIcon('close'),
                      label: Text(tr(fa, 'ابطال', 'Void')),
                    ),
                  if (status == 'draft')
                    OutlinedButton.icon(
                      key: const Key('document.delete-draft'),
                      onPressed: () async {
                        final ok = await confirmDialog(
                          context,
                          actionId: 'document.delete-draft',
                          titleFa: 'حذف پیش‌نویس؟',
                          titleEn: 'Delete draft?',
                          destructive: true,
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await app.repo.deleteDraft(id);
                          app.bump();
                          if (context.mounted) context.pop();
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      },
                      icon: KitIcon('close'),
                      label: Text(tr(fa, 'حذف پیش‌نویس', 'Delete draft')),
                    ),
                ],
              ),
              if (data.journals.isNotEmpty) ...[
                SectionTitle(tr(fa, 'اسناد حسابداری مرتبط', 'Linked journals')),
                ...data.journals.map(
                  (j) => Card(
                    child: ListTile(
                      key: Key('document.journal.${ri(j, 'id')}'),
                      title: Text(rs(j, 'note')),
                      subtitle: Text(
                        formatDate(rs(j, 'date'), fa: fa, jalali: app.jalali),
                      ),
                      onTap: () => context.push('/journal/${ri(j, 'id')}'),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _row(
    bool fa,
    String faLabel,
    String enLabel,
    int minor, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            tr(fa, faLabel, enLabel),
            style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
          ),
          MoneyText(
            minor,
            style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
          ),
        ],
      ),
    );
  }
}
