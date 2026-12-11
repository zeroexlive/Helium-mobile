import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_assets.dart';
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
    for (final c in _counted.values) {
      c.dispose();
    }
    _counted.clear();
    if (mounted) setState(() => _sheet = rows);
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

  Future<void> _scan() async {
    final fa = context.fa;
    final code = await scanCode(context);
    if (code == null || !mounted) return;
    final match = _sheet.where((r) => rs(r, 'barcode') == code).toList();
    if (match.isEmpty) {
      showError(
        context,
        tr(fa, 'کالایی با این کد در این انبار تعریف نشده است.',
            'No product with this code.'),
      );
      return;
    }
    final id = ri(match.first, 'id');
    final c = _counted.putIfAbsent(id, TextEditingController.new);
    final current = parseQty(c.text) ?? 0;
    final ok = c.text.trim().isEmpty ||
        await confirmDialog(
          context,
          actionId: 'stock-count.scan-increment',
          titleFa: 'افزایش شمارش؟',
          titleEn: 'Add one more?',
          bodyFa: '${rs(match.first, 'name')} قبلاً شمارش شده است.',
          bodyEn: '${rs(match.first, 'name')} was already counted.',
        );
    if (!ok || !mounted) return;
    setState(() {
      c.text = formatQty(current + 1000, fa: false).replaceAll(',', '');
      _search = rs(match.first, 'name');
    });
  }

  Future<void> _post() async {
    final fa = context.fa;
    final app = context.app;
    final entered = _entered();
    if (entered.isEmpty) {
      showError(context, tr(fa, 'هیچ مقداری شمارش نشده است.', 'Nothing counted yet.'));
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
      bodyEn: 'Surplus/shortage adjustments will be posted for $diffs products.',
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
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'انبارگردانی', 'Stock count')),
        actions: [
          IconButton(
            key: const Key('stock-count.scan'),
            tooltip: tr(fa, 'اسکن بارکد', 'Scan barcode'),
            icon: const KitIcon('scan'),
            onPressed: _sheet.isEmpty ? null : _scan,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _warehouses.isEmpty
          ? EmptyState(
              faText: 'ابتدا یک انبار تعریف کنید.',
              enText: 'Create a warehouse first.',
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: RowPicker(
                          key: const Key('stock-count.warehouse'),
                          labelFa: 'انبار',
                          labelEn: 'Warehouse',
                          rows: _warehouses,
                          value: _warehouseId,
                          onChanged: (v) {
                            setState(() => _warehouseId = v);
                            _loadSheet();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFieldX(
                          key: const Key('stock-count.date'),
                          controller: _date,
                          labelFa: 'تاریخ (YYYY-MM-DD)',
                          labelEn: 'Date (YYYY-MM-DD)',
                          textDirection: TextDirection.ltr,
                        ),
                      ),
                    ],
                  ),
                ),
                SearchField(
                  actionId: 'stock-count.search',
                  onChanged: (v) => setState(() => _search = v),
                ),
                Expanded(
                  child: rows.isEmpty
                      ? EmptyState(
                          faText: 'کالایی برای شمارش نیست.',
                          enText: 'No products to count.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: rows.length,
                          itemBuilder: (context, i) {
                            final r = rows[i];
                            final id = ri(r, 'id');
                            final c = _counted.putIfAbsent(
                              id,
                              TextEditingController.new,
                            );
                            final system = ri(r, 'qty_milli');
                            final v = entered[id];
                            final diff = v == null ? null : v - system;
                            return Card(
                              key: Key('stock-count.row.$id'),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            rs(r, 'name'),
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleMedium,
                                          ),
                                          Text(
                                            '${tr(fa, 'موجودی سیستم', 'System')}: ${formatQty(system, fa: fa)} ${rs(r, 'unit')}',
                                          ),
                                          if (diff != null && diff != 0)
                                            Text(
                                              '${diff > 0 ? tr(fa, 'اضافی', 'Surplus') : tr(fa, 'کسری', 'Shortage')}: ${formatQty(diff.abs(), fa: fa)}',
                                              style: TextStyle(
                                                color: diff > 0
                                                    ? Theme.of(
                                                        context,
                                                      ).colorScheme.primary
                                                    : Theme.of(
                                                        context,
                                                      ).colorScheme.error,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(
                                      width: 110,
                                      child: TextField(
                                        key: Key('stock-count.qty.$id'),
                                        controller: c,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        textDirection: TextDirection.ltr,
                                        decoration: InputDecoration(
                                          labelText: tr(fa, 'شمارش', 'Counted'),
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('stock-count.post'),
                        onPressed: _busy ? null : _post,
                        child: Text(
                          '${tr(fa, 'ثبت انبارگردانی', 'Post count')} (${fa ? toFaDigits('${entered.length}') : entered.length})',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
