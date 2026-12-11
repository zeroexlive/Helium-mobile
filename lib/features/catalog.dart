import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import 'scanner.dart';

// ---------------- Contacts ----------------

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'اشخاص', 'Contacts'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('contacts.new'),
        onPressed: () => context.push('/contact-edit/0'),
        icon: KitIcon('users'),
        label: Text(tr(fa, 'شخص جدید', 'New contact')),
      ),
      body: Column(
        children: [
          SearchField(
            actionId: 'contacts.search',
            onChanged: (v) => setState(() => _search = v),
          ),
          Expanded(
            child: AsyncView<List<DbRow>>(
              future: () => app.repo.contacts(search: _search),
              builder: (context, rows) {
                if (rows.isEmpty) {
                  return EmptyState(
                    faText: 'شخصی ثبت نشده است.',
                    enText: 'No contacts yet.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final c = rows[i];
                    final roles = [
                      if (rb(c, 'is_customer')) tr(fa, 'مشتری', 'Customer'),
                      if (rb(c, 'is_supplier'))
                        tr(fa, 'تأمین‌کننده', 'Supplier'),
                    ].join(' • ');
                    return Card(
                      child: ListTile(
                        key: Key('contacts.open.${ri(c, 'id')}'),
                        leading: const CircleAvatar(child: KitIcon('user')),
                        title: Text(rs(c, 'name')),
                        subtitle: Text(
                          [
                            roles,
                            if (rs(c, 'phone').isNotEmpty) rs(c, 'phone'),
                            if (rs(c, 'company').isNotEmpty) rs(c, 'company'),
                          ].join(' • '),
                        ),
                        trailing: KitIcon('chevron'),
                        onTap: () => context.push('/contact/${ri(c, 'id')}'),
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

class ContactDetailPage extends StatelessWidget {
  const ContactDetailPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'پرونده شخص', 'Contact profile'))),
      body: AsyncView<({DbRow? contact, List<DbRow> balances, List<DbRow> docs})>(
        future: () async {
          final contact = await app.repo.contact(id);
          final balances = (await app.repo.contactBalances())
              .where((b) => ri(b, 'id') == id)
              .toList();
          final docs = await app.repo.q(
            'SELECT * FROM documents WHERE contact_id=? '
            'ORDER BY date DESC, id DESC LIMIT 100',
            [id],
          );
          return (contact: contact, balances: balances, docs: docs);
        },
        builder: (context, data) {
          final c = data.contact;
          if (c == null) {
            return EmptyState(
              faText: 'شخص یافت نشد.',
              enText: 'Contact not found.',
            );
          }
          final bal = data.balances.isEmpty ? null : data.balances.first;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    radius: 28,
                    child: KitIcon('user', size: 28),
                  ),
                  title: Text(
                    rs(c, 'name'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  subtitle: Text(
                    [
                      if (rs(c, 'company').isNotEmpty) rs(c, 'company'),
                      if (rs(c, 'phone').isNotEmpty) rs(c, 'phone'),
                      if (rs(c, 'national_id').isNotEmpty) rs(c, 'national_id'),
                    ].join('\n'),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      titleFa: 'بدهکار به ما (دریافتنی)',
                      titleEn: 'Receivable',
                      icon: 'arrow',
                      value: MoneyText(bal == null ? 0 : ri(bal, 'receivable')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      titleFa: 'بدهکاریم (پرداختنی)',
                      titleEn: 'Payable',
                      icon: 'arrow',
                      value: MoneyText(bal == null ? 0 : ri(bal, 'payable')),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const Key('contact.new-sale'),
                    onPressed: () => context.push('/document-edit/sale/0'),
                    icon: KitIcon('receipt'),
                    label: Text(tr(fa, 'فروش جدید', 'New sale')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('contact.new-purchase'),
                    onPressed: () => context.push('/document-edit/purchase/0'),
                    icon: KitIcon('cart'),
                    label: Text(tr(fa, 'خرید جدید', 'New purchase')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('contact.receive'),
                    onPressed: () => context.push('/payment-edit/receipt'),
                    icon: KitIcon('wallet'),
                    label: Text(tr(fa, 'دریافت', 'Receive')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('contact.pay'),
                    onPressed: () => context.push('/payment-edit/payment'),
                    icon: KitIcon('arrow'),
                    label: Text(tr(fa, 'پرداخت', 'Pay')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('contact.edit'),
                    onPressed: () => context.push('/contact-edit/$id'),
                    icon: KitIcon('edit'),
                    label: Text(tr(fa, 'ویرایش', 'Edit')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('contact.archive'),
                    onPressed: () async {
                      final ok = await confirmDialog(
                        context,
                        actionId: 'contact.archive',
                        titleFa: 'بایگانی شخص؟',
                        titleEn: 'Archive contact?',
                      );
                      if (!ok || !context.mounted) return;
                      await app.repo.setContactArchived(id, true);
                      app.bump();
                      if (context.mounted) context.pop();
                    },
                    icon: KitIcon('folder'),
                    label: Text(tr(fa, 'بایگانی', 'Archive')),
                  ),
                ],
              ),
              SectionTitle(tr(fa, 'اسناد اخیر', 'Recent documents')),
              if (data.docs.isEmpty)
                EmptyState(
                  faText: 'سندی برای این شخص نیست.',
                  enText: 'No documents for this contact.',
                ),
              ...data.docs.map(
                (d) => Card(
                  child: ListTile(
                    key: Key('contact.document.${ri(d, 'id')}'),
                    title: Text(
                      '${docKindLabel(fa, rs(d, 'kind'))} ${rs(d, 'number')}',
                    ),
                    subtitle: Text(
                      '${formatDate(rs(d, 'date'), fa: fa, jalali: app.jalali)} • ${docStatusLabel(fa, rs(d, 'status'))}',
                    ),
                    trailing: MoneyText(ri(d, 'total')),
                    onTap: () => context.push('/document/${ri(d, 'id')}'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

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
  bool _customer = true;
  bool _supplier = false;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.id > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final c = await context.app.repo.contact(widget.id);
        if (c != null && mounted) {
          setState(() {
            _name.text = rs(c, 'name');
            _code.text = rs(c, 'code');
            _company.text = rs(c, 'company');
            _phone.text = rs(c, 'phone');
            _nationalId.text = rs(c, 'national_id');
            _address.text = rs(c, 'address');
            _notes.text = rs(c, 'notes');
            _customer = rb(c, 'is_customer');
            _supplier = rb(c, 'is_supplier');
          });
        }
        _loaded = true;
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
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.app;
    setState(() => _busy = true);
    try {
      await app.repo.saveContact({
        'id': widget.id,
        'name': _name.text,
        'code': _code.text,
        'company': _company.text,
        'phone': _phone.text,
        'national_id': _nationalId.text,
        'address': _address.text,
        'notes': _notes.text,
        'is_customer': _customer ? 1 : 0,
        'is_supplier': _supplier ? 1 : 0,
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.id > 0
              ? tr(fa, 'ویرایش شخص', 'Edit contact')
              : tr(fa, 'شخص جدید', 'New contact'),
        ),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFieldX(
                  key: const Key('contact-edit.name'),
                  controller: _name,
                  labelFa: 'نام *',
                  labelEn: 'Name *',
                ),
                TextFieldX(
                  controller: _code,
                  labelFa: 'کد',
                  labelEn: 'Code',
                  textDirection: TextDirection.ltr,
                ),
                TextFieldX(
                  controller: _company,
                  labelFa: 'شرکت',
                  labelEn: 'Company',
                ),
                TextFieldX(
                  controller: _phone,
                  labelFa: 'تلفن',
                  labelEn: 'Phone',
                  keyboardType: TextInputType.phone,
                ),
                TextFieldX(
                  controller: _nationalId,
                  labelFa: 'کد ملی / شناسه',
                  labelEn: 'National ID',
                  textDirection: TextDirection.ltr,
                ),
                TextFieldX(
                  controller: _address,
                  labelFa: 'نشانی',
                  labelEn: 'Address',
                  maxLines: 2,
                ),
                TextFieldX(
                  controller: _notes,
                  labelFa: 'یادداشت',
                  labelEn: 'Notes',
                  maxLines: 2,
                ),
                SwitchListTile(
                  key: const Key('contact-edit.customer'),
                  title: Text(tr(fa, 'مشتری', 'Customer')),
                  value: _customer,
                  onChanged: (v) => setState(() => _customer = v),
                ),
                SwitchListTile(
                  key: const Key('contact-edit.supplier'),
                  title: Text(tr(fa, 'تأمین‌کننده', 'Supplier')),
                  value: _supplier,
                  onChanged: (v) => setState(() => _supplier = v),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('contact-edit.save'),
                  onPressed: _busy ? null : _save,
                  child: Text(tr(fa, 'ذخیره', 'Save')),
                ),
              ],
            ),
    );
  }
}

// ---------------- Products ----------------

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'کالا و خدمات', 'Products & services')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('products.new'),
        onPressed: () => context.push('/product-edit/0'),
        icon: KitIcon('plus'),
        label: Text(tr(fa, 'کالای جدید', 'New product')),
      ),
      body: Column(
        children: [
          SearchField(
            actionId: 'products.search',
            onChanged: (v) => setState(() => _search = v),
          ),
          Expanded(
            child: AsyncView<List<DbRow>>(
              future: () => app.repo.products(search: _search),
              builder: (context, rows) {
                if (rows.isEmpty) {
                  return EmptyState(
                    faText: 'کالایی ثبت نشده است.',
                    enText: 'No products yet.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final p = rows[i];
                    final service = rb(p, 'is_service');
                    return Card(
                      child: ListTile(
                        key: Key('products.open.${ri(p, 'id')}'),
                        leading: CircleAvatar(
                          child: KitIcon(service ? 'settings' : 'box'),
                        ),
                        title: Text(rs(p, 'name')),
                        subtitle: Text(
                          [
                            if (rs(p, 'sku').isNotEmpty) rs(p, 'sku'),
                            if (rs(p, 'barcode').isNotEmpty) rs(p, 'barcode'),
                            if (!service)
                              '${tr(fa, 'موجودی', 'Stock')}: ${formatQty(ri(p, 'stock_milli'), fa: fa)} ${rs(p, 'unit')}',
                            if (service) tr(fa, 'خدمت', 'Service'),
                          ].join(' • '),
                        ),
                        trailing: MoneyText(ri(p, 'sale_price')),
                        onTap: () =>
                            context.push('/product-edit/${ri(p, 'id')}'),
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

class ProductEditPage extends StatefulWidget {
  const ProductEditPage({super.key, required this.id});
  final int id;

  @override
  State<ProductEditPage> createState() => _ProductEditPageState();
}

class _ProductEditPageState extends State<ProductEditPage> {
  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _barcode = TextEditingController();
  final _category = TextEditingController();
  final _unit = TextEditingController(text: 'عدد');
  final _purchase = TextEditingController();
  final _sale = TextEditingController();
  final _taxPct = TextEditingController(text: '0');
  final _lowStock = TextEditingController(text: '0');
  bool _service = false;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.id > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final app = context.app;
        final p = await app.repo.product(widget.id);
        if (p != null && mounted) {
          setState(() {
            _name.text = rs(p, 'name');
            _sku.text = rs(p, 'sku');
            _barcode.text = rs(p, 'barcode');
            _category.text = rs(p, 'category');
            _unit.text = rs(p, 'unit');
            _purchase.text =
                '${app.toman ? ri(p, 'purchase_price') ~/ 10 : ri(p, 'purchase_price')}';
            _sale.text =
                '${app.toman ? ri(p, 'sale_price') ~/ 10 : ri(p, 'sale_price')}';
            _taxPct.text = '${ri(p, 'tax_bps') / 100}';
            _lowStock.text = formatQty(ri(p, 'low_stock_milli'), fa: false);
            _service = rb(p, 'is_service');
          });
        }
        _loaded = true;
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
      _unit,
      _purchase,
      _sale,
      _taxPct,
      _lowStock,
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
        'barcode': _barcode.text,
        'category': _category.text,
        'unit': _unit.text,
        'is_service': _service ? 1 : 0,
        'purchase_price': purchase,
        'sale_price': sale,
        'tax_bps': taxBps,
        'low_stock_milli': parseQty(_lowStock.text) ?? 0,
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
    final app = context.app;
    final unit = app.toman ? tr(fa, 'تومان', 'Toman') : tr(fa, 'ریال', 'IRR');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.id > 0
              ? tr(fa, 'شناسنامه کالا', 'Product details')
              : tr(fa, 'کالای جدید', 'New product'),
        ),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFieldX(
                  key: const Key('product-edit.name'),
                  controller: _name,
                  labelFa: 'نام *',
                  labelEn: 'Name *',
                ),
                TextFieldX(
                  controller: _sku,
                  labelFa: 'کد کالا (SKU)',
                  labelEn: 'SKU',
                  textDirection: TextDirection.ltr,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFieldX(
                        key: const Key('product-edit.barcode'),
                        controller: _barcode,
                        labelFa: 'بارکد',
                        labelEn: 'Barcode',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    IconButton(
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
                  ],
                ),
                TextFieldX(
                  controller: _category,
                  labelFa: 'دسته‌بندی',
                  labelEn: 'Category',
                ),
                TextFieldX(controller: _unit, labelFa: 'واحد', labelEn: 'Unit'),
                SwitchListTile(
                  key: const Key('product-edit.service'),
                  title: Text(
                    tr(fa, 'خدمت (بدون موجودی)', 'Service (no stock)'),
                  ),
                  value: _service,
                  onChanged: (v) => setState(() => _service = v),
                ),
                TextFieldX(
                  controller: _purchase,
                  labelFa: 'قیمت خرید پیش‌فرض ($unit)',
                  labelEn: 'Default purchase price ($unit)',
                  keyboardType: TextInputType.number,
                ),
                TextFieldX(
                  controller: _sale,
                  labelFa: 'قیمت فروش پیش‌فرض ($unit)',
                  labelEn: 'Default sale price ($unit)',
                  keyboardType: TextInputType.number,
                ),
                TextFieldX(
                  controller: _taxPct,
                  labelFa: 'درصد مالیات',
                  labelEn: 'Tax percent',
                  keyboardType: TextInputType.number,
                ),
                if (!_service)
                  TextFieldX(
                    controller: _lowStock,
                    labelFa: 'حداقل موجودی (هشدار)',
                    labelEn: 'Minimum stock (alert)',
                    keyboardType: TextInputType.number,
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('product-edit.save'),
                  onPressed: _busy ? null : _save,
                  child: Text(tr(fa, 'ذخیره', 'Save')),
                ),
                if (widget.id > 0) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('product-edit.kardex'),
                    onPressed: () => context.push('/kardex/${widget.id}'),
                    icon: KitIcon('check'),
                    label: Text(tr(fa, 'کاردکس کالا', 'Stock card (Kardex)')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('product-edit.archive'),
                    onPressed: () async {
                      final ok = await confirmDialog(
                        context,
                        actionId: 'product.archive',
                        titleFa: 'بایگانی کالا؟',
                        titleEn: 'Archive product?',
                      );
                      if (!ok || !context.mounted) return;
                      await app.repo.setProductArchived(widget.id, true);
                      app.bump();
                      if (context.mounted) context.pop();
                    },
                    icon: KitIcon('folder'),
                    label: Text(tr(fa, 'بایگانی', 'Archive')),
                  ),
                ],
              ],
            ),
    );
  }
}

// ---------------- Warehouses & cash accounts ----------------

class WarehousesPage extends StatelessWidget {
  const WarehousesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'انبارها', 'Warehouses'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('warehouses.new'),
        onPressed: () => _edit(context, null, ''),
        icon: KitIcon('plus'),
        label: Text(tr(fa, 'انبار جدید', 'New warehouse')),
      ),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.warehouses(),
        builder: (context, rows) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final w = rows[i];
            return Card(
              child: ListTile(
                key: Key('warehouses.open.${ri(w, 'id')}'),
                leading: const CircleAvatar(child: KitIcon('building')),
                title: Text(rs(w, 'name')),
                trailing: IconButton(
                  key: Key('warehouses.archive.${ri(w, 'id')}'),
                  icon: KitIcon('folder'),
                  onPressed: () async {
                    await app.repo.setWarehouseArchived(ri(w, 'id'), true);
                    app.bump();
                  },
                ),
                onTap: () => _edit(context, ri(w, 'id'), rs(w, 'name')),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, int? id, String name) async {
    final fa = context.fa;
    final controller = TextEditingController(text: name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          id == null
              ? tr(fa, 'انبار جدید', 'New warehouse')
              : tr(fa, 'ویرایش انبار', 'Edit warehouse'),
        ),
        content: TextField(
          key: const Key('warehouse-edit.name'),
          controller: controller,
          decoration: InputDecoration(labelText: tr(fa, 'نام انبار', 'Name')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr(fa, 'لغو', 'Cancel')),
          ),
          FilledButton(
            key: const Key('warehouse-edit.save'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(fa, 'ذخیره', 'Save')),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final app = context.app;
      try {
        await app.repo.saveWarehouse(id, controller.text);
        app.bump();
      } catch (e) {
        if (context.mounted) showError(context, e);
      }
    }
  }
}

class CashAccountsPage extends StatelessWidget {
  const CashAccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'صندوق و بانک', 'Cash & bank'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('cash.new'),
        onPressed: () => _edit(context, null, '', 'cash'),
        icon: KitIcon('plus'),
        label: Text(tr(fa, 'حساب جدید', 'New account')),
      ),
      body: AsyncView<List<DbRow>>(
        future: () => app.repo.cashAccounts(),
        builder: (context, rows) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final c = rows[i];
            return Card(
              child: ListTile(
                key: Key('cash.open.${ri(c, 'id')}'),
                leading: CircleAvatar(
                  child: KitIcon(rs(c, 'kind') == 'bank' ? 'bank' : 'wallet'),
                ),
                title: Text(rs(c, 'name')),
                subtitle: Text(
                  rs(c, 'kind') == 'bank'
                      ? tr(fa, 'بانک', 'Bank')
                      : tr(fa, 'صندوق', 'Cash'),
                ),
                trailing: MoneyText(ri(c, 'balance')),
                onTap: () =>
                    _edit(context, ri(c, 'id'), rs(c, 'name'), rs(c, 'kind')),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    int? id,
    String name,
    String kind,
  ) async {
    final fa = context.fa;
    final controller = TextEditingController(text: name);
    var selectedKind = kind;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            id == null
                ? tr(fa, 'حساب جدید', 'New account')
                : tr(fa, 'ویرایش حساب', 'Edit account'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('cash-edit.name'),
                controller: controller,
                decoration: InputDecoration(labelText: tr(fa, 'نام', 'Name')),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'cash',
                    label: Text(tr(fa, 'صندوق', 'Cash')),
                  ),
                  ButtonSegment(
                    value: 'bank',
                    label: Text(tr(fa, 'بانک', 'Bank')),
                  ),
                ],
                selected: {selectedKind},
                onSelectionChanged: (s) =>
                    setState(() => selectedKind = s.first),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr(fa, 'لغو', 'Cancel')),
            ),
            FilledButton(
              key: const Key('cash-edit.save'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr(fa, 'ذخیره', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      final app = context.app;
      try {
        await app.repo.saveCashAccount(id, controller.text, selectedKind);
        app.bump();
      } catch (e) {
        if (context.mounted) showError(context, e);
      }
    }
  }
}
