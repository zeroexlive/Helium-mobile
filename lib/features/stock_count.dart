import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import 'documents.dart' show DocumentsNavBar;
import 'reports.dart' show StockProductPair, showProductPicker;
import 'scanner.dart';

/// Physical stock count (انبارگردانی): choose a warehouse, enter the
/// counted quantity per product (by search or barcode scan), review the
/// differences, then post surplus/shortage adjustments in one
/// transaction. Nothing is posted until the user confirms.
class StockCountPage extends StatefulWidget {
  const StockCountPage({super.key});

  @override
  State<StockCountPage> createState() => _StockCountPageState();
}

class _StockCountPageState extends State<StockCountPage> {
  List<DbRow> _warehouses = const [];
  List<DbRow> _sheet = const [];
  int? _warehouseId;
  int? _productId;
  final _qty = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  String _search = '';
  final Map<int, TextEditingController> _counted = {};
  final _date = TextEditingController(text: todayIso());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    for (final c in _counted.values) {
      c.dispose();
    }
    _date.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final app = context.app;
    _warehouses = await app.repo.warehouses();
    if (_warehouses.isNotEmpty) {
      _warehouseId = ri(_warehouses.first, 'id');
      await _loadSheet();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadSheet() async {
    final id = _warehouseId;
    if (id == null) return;
    final rows = await context.app.repo.countSheet(id);
    // Old controllers may still be attached to fields in this frame:
    // dispose them only after the rebuild that drops those fields.
    final old = _counted.values.toList();
    _counted.clear();
    if (mounted) setState(() => _sheet = rows);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in old) {
        c.dispose();
      }
    });
  }

  Map<int, int> _entered() {
    final out = <int, int>{};
    _counted.forEach((id, c) {
      final t = c.text.trim();
      if (t.isEmpty) return;
      final v = parseQty(t);
      if (v != null) out[id] = v;
    });
    return out;
  }

  /// Selects [id] as the product being counted and mirrors its counted
  /// quantity into the «تعداد واقعی» field.
  void _select(int? id) {
    if (id == null) return;
    final c = _counted.putIfAbsent(id, TextEditingController.new);
    setState(() {
      _productId = id;
      _qty.text = c.text;
    });
  }

  Future<void> _scan() async {
    final fa = context.fa;
    final code = await scanCode(context);
    if (code == null || !mounted) return;
    final c0 = code.trim();
    var match = _sheet.where((r) => rs(r, 'barcode') == c0).toList();
    if (match.isEmpty) {
      match = _sheet
          .where((r) => rs(r, 'sku').isNotEmpty && rs(r, 'sku') == c0)
          .toList();
    }
    if (match.isEmpty) {
      showError(
        context,
        tr(
          fa,
          'کالایی با این کد در این انبار تعریف نشده است.',
          'No product with this code.',
        ),
      );
      return;
    }
    final id = ri(match.first, 'id');
    final c = _counted.putIfAbsent(id, TextEditingController.new);
    final current = parseQty(c.text) ?? 0;
    final ok =
        c.text.trim().isEmpty ||
        await confirmDialog(
          context,
          actionId: 'stock-count.scan-increment',
          titleFa: 'افزایش شمارش؟',
          titleEn: 'Add one more?',
          bodyFa: '${rs(match.first, 'name')} قبلاً شمارش شده است.',
          bodyEn: '${rs(match.first, 'name')} was already counted.',
        );
    if (!ok || !mounted) return;
    c.text = formatQty(current + 1000, fa: false).replaceAll(',', '');
    _select(id);
  }

  Future<void> _post() async {
    final fa = context.fa;
    final app = context.app;
    final entered = _entered();
    if (entered.isEmpty) {
      showError(
        context,
        tr(fa, 'هیچ مقداری شمارش نشده است.', 'Nothing counted yet.'),
      );
      return;
    }
    if (!isValidIsoDate(_date.text.trim())) {
      showError(context, tr(fa, 'تاریخ نامعتبر است.', 'Invalid date.'));
      return;
    }
    var diffs = 0;
    for (final r in _sheet) {
      final v = entered[ri(r, 'id')];
      if (v != null && v != ri(r, 'qty_milli')) diffs++;
    }
    final ok = await confirmDialog(
      context,
      actionId: 'stock-count.post',
      titleFa: 'ثبت انبارگردانی؟',
      titleEn: 'Post stock count?',
      bodyFa:
          'برای ${toFaDigits('$diffs')} کالا سند اضافی/کسری انبار ثبت می‌شود.',
      bodyEn:
          'Surplus/shortage adjustments will be posted for $diffs products.',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final n = await app.repo.postStockCount(
        warehouseId: _warehouseId!,
        date: _date.text.trim(),
        countedMilli: entered,
      );
      app.bump();
      if (!mounted) return;
      showOk(
        context,
        'انبارگردانی ثبت شد (${toFaDigits('$n')} تعدیل).',
        'Stock count posted ($n adjustments).',
      );
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final s = normalizeForSearch(_search);
    final rows = _sheet.where((r) {
      if (s.isEmpty) return true;
      return normalizeForSearch(rs(r, 'name')).contains(s) ||
          rs(r, 'sku').contains(_search.trim()) ||
          rs(r, 'barcode').contains(_search.trim());
    }).toList();
    final entered = _entered();
    String n(int v) => fa ? toFaDigits('$v') : '$v';
    return KitPage(
      title: tr(fa, 'انبارگردانی', 'Stock count'),
      bottomNav: const DocumentsNavBar(),
      children: _loading
          ? const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : _warehouses.isEmpty
          ? [
              EmptyState(
                faText: 'ابتدا یک انبار تعریف کنید.',
                enText: 'Create a warehouse first.',
              ),
            ]
          : [
              KitSection(
                title: tr(fa, 'اطلاعات گردش', 'Movement details'),
                children: [
                  KitSelect<int>(
                    fieldKey: const Key('stock-count.warehouse'),
                    label: tr(fa, 'انبار', 'Warehouse'),
                    value: _warehouseId,
                    items: [
                      for (final w in _warehouses) (ri(w, 'id'), rs(w, 'name')),
                    ],
                    onChanged: (v) {
                      if (v == null || v == _warehouseId) return;
                      setState(() {
                        _warehouseId = v;
                        _productId = null;
                        _qty.clear();
                      });
                      _loadSheet();
                    },
                  ),
                  KitField(
                    label: tr(fa, 'تاریخ', 'Date'),
                    hint: 'YYYY-MM-DD',
                    controller: _date,
                    ltr: true,
                    fieldKey: const Key('stock-count.date'),
                  ),
                  KitSelect<int>(
                    key: ValueKey(
                      'stock-count.product.$_warehouseId.$_productId',
                    ),
                    fieldKey: const Key('stock-count.product'),
                    label: tr(fa, 'کالا', 'Product'),
                    value: _productId,
                    items: [
                      for (final r in _sheet) (ri(r, 'id'), rs(r, 'name')),
                    ],
                    onChanged: _select,
                  ),
                  KitField(
                    label: tr(fa, 'تعداد واقعی', 'Counted quantity'),
                    hint: tr(fa, 'تعداد واقعی', 'Counted quantity'),
                    controller: _qty,
                    readOnly: _productId == null,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    ltr: true,
                    fieldKey: const Key('stock-count.counted'),
                    onChanged: (v) {
                      final id = _productId;
                      if (id == null) return;
                      _counted.putIfAbsent(id, TextEditingController.new).text =
                          v;
                      setState(() {});
                    },
                  ),
                ],
              ),
              StockProductPair(
                keyPrefix: 'stock-count',
                onScan: _sheet.isEmpty ? null : _scan,
                onSearch: _sheet.isEmpty
                    ? null
                    : () async =>
                          _select(await showProductPicker(context, _sheet)),
              ),
              KitSearch(
                fieldKey: const Key('stock-count.search'),
                hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
                onChanged: (v) => setState(() => _search = v),
              ),
              if (rows.isEmpty)
                EmptyState(
                  faText: 'کالایی برای شمارش نیست.',
                  enText: 'No products to count.',
                ),
              for (final r in rows)
                () {
                  final id = ri(r, 'id');
                  final c = _counted.putIfAbsent(id, TextEditingController.new);
                  final system = ri(r, 'qty_milli');
                  final v = entered[id];
                  final diff = v == null ? null : v - system;
                  final diffText = diff == null
                      ? '—'
                      : diff == 0
                      ? tr(fa, 'بدون اختلاف', 'No difference')
                      : '${diff > 0 ? tr(fa, 'اضافی', 'Surplus') : tr(fa, 'کسری', 'Shortage')} ${formatQty(diff.abs(), fa: fa)}';
                  return KitSection(
                    key: Key('stock-count.row.$id'),
                    children: [
                      KitRecord(
                        title: rs(r, 'name'),
                        subtitle:
                            '${tr(fa, 'موجودی سیستم', 'System')} · ${formatQty(system, fa: fa)} ${rs(r, 'unit')}',
                        status: diff == null || diff == 0 ? null : diffText,
                        statusColor: diff != null && diff < 0
                            ? Theme.of(context).colorScheme.error
                            : null,
                        showChevron: false,
                        onTap: () => _select(id),
                        trailing: SizedBox(
                          width: 96,
                          child: TextField(
                            key: Key('stock-count.qty.$id'),
                            controller: c,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.center,
                            decoration: kitInputDecoration(
                              context,
                              hint: tr(fa, 'شمارش', 'Count'),
                            ),
                            onChanged: (t) => setState(() {
                              if (_productId == id) _qty.text = t;
                            }),
                          ),
                        ),
                      ),
                      KitKV(
                        tr(fa, 'موجودی سیستم', 'System quantity'),
                        '${formatQty(system, fa: fa)} ${rs(r, 'unit')}',
                      ),
                      KitKV(
                        tr(fa, 'تعداد واقعی', 'Counted'),
                        v == null ? '—' : formatQty(v, fa: fa),
                      ),
                      KitKV(tr(fa, 'اختلاف', 'Difference'), diffText),
                    ],
                  );
                }(),
              KitButton(
                '${tr(fa, 'ثبت قطعی', 'Post')} (${n(entered.length)})',
                key: const Key('stock-count.post'),
                primary: true,
                busy: _busy,
                onPressed: _busy ? null : _post,
              ),
            ],
    );
  }
}
