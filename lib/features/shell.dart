import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import 'catalog.dart' show docKindLabel;
import 'documents.dart' show amountDigits, currencyUnit;
import 'scanner.dart' show scanCode;
import 'treasury.dart' show ExpensesPage;

/// Five bottom destinations: Home, Operations, Reports, Inventory,
/// My Account (kit `.nav`). Each branch keeps its own navigation stack.
class ShellPage extends StatelessWidget {
  const ShellPage({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      body: shell,
      bottomNavigationBar: KitBottomNav(
        index: shell.currentIndex,
        onTap: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        items: [
          KitNavItem(
            tr(fa, 'خانه', 'Home'),
            'dashboard',
            key: const Key('shell.home'),
          ),
          KitNavItem(
            tr(fa, 'عملیات', 'Operations'),
            'more',
            key: const Key('shell.operations'),
          ),
          KitNavItem(
            tr(fa, 'گزارش‌ها', 'Reports'),
            'chart',
            key: const Key('shell.reports'),
          ),
          KitNavItem(
            tr(fa, 'انبار', 'Inventory'),
            'box',
            key: const Key('shell.inventory'),
          ),
          KitNavItem(
            tr(fa, 'حساب من', 'My Account'),
            'user',
            key: const Key('shell.account'),
          ),
        ],
      ),
    );
  }
}

/// Future cached per data revision (+ [token]) so typing in a search
/// field or toggling a chip does not hit the database on every frame.
class _Cached<T> extends StatefulWidget {
  const _Cached({
    super.key,
    required this.load,
    required this.builder,
    this.token,
  });
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) builder;
  final Object? token;

  @override
  State<_Cached<T>> createState() => _CachedState<T>();
}

class _CachedState<T> extends State<_Cached<T>> {
  Future<T>? _future;
  int _rev = -1;
  Object? _token;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (_future == null ||
            _rev != app.dataRevision ||
            _token != widget.token) {
          _rev = app.dataRevision;
          _token = widget.token;
          _future = widget.load();
        }
        return FutureBuilder<T>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return EmptyState(
                faText: 'خطا: ${snap.error}',
                enText: 'Error: ${snap.error}',
              );
            }
            return widget.builder(context, snap.data as T);
          },
        );
      },
    );
  }
}

String _activityKind(bool fa, String kind) => switch (kind) {
  'sale' => tr(fa, 'فاکتور فروش', 'Sales invoice'),
  'purchase' => tr(fa, 'فاکتور خرید', 'Purchase invoice'),
  _ => docKindLabel(fa, kind),
};

String _greeting(bool fa) {
  final h = DateTime.now().hour;
  if (h < 12) return tr(fa, 'صبح بخیر', 'Good morning');
  if (h < 17) return tr(fa, 'ظهر بخیر', 'Good afternoon');
  return tr(fa, 'عصر بخیر', 'Good evening');
}

String _weekdayName(bool fa, DateTime d) {
  const faNames = [
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
    'شنبه',
    'یکشنبه',
  ];
  const enNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return (fa ? faNames : enNames)[d.weekday - 1];
}

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Dashboard — Finance v3 pages/dashboard.html + screens/dashboard.png:
/// lead, finance card (cash & bank), search bar, round tiles, quick
/// actions, today's summary metrics, latest activity, notifications,
/// help and the weekly sales bars. Real data only.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final user = app.currentUser;
    final name = user == null ? '' : rs(user, 'display_name');
    return KitPage(
      title: 'Helium',
      showBack: false,
      titleFirst: true,
      headerAction: KitHeaderButton(
        key: const Key('dashboard.alerts'),
        icon: 'bell',
        label: tr(fa, 'اعلان‌ها', 'Notifications'),
        onTap: () => _pushRoot(context, const NotificationsPage()),
      ),
      children: [
        KitDashboardLead(
          greeting: name.isEmpty
              ? _greeting(fa)
              : tr(fa, '${_greeting(fa)}، $name', '${_greeting(fa)}, $name'),
          title: tr(fa, 'نمای کلی مالی', 'Financial overview'),
          tag: tr(fa, 'امروز', 'Today'),
        ),
        AsyncView<_CashData>(
          future: () => _CashData.load(context),
          builder: (context, c) {
            String money(int v) => amountDigits(v, fa: fa, toman: app.toman);
            return KitFinanceCard(
              label: tr(fa, 'موجودی صندوق و بانک', 'Cash & bank balance'),
              amount: money(c.balance),
              unit: currencyUnit(fa, app.toman),
              rightLabel: tr(fa, 'دریافتی امروز', 'Received today'),
              rightValue: money(c.inToday),
              leftLabel: tr(fa, 'پرداختی امروز', 'Paid today'),
              leftValue: money(c.outToday),
              linkLabel: tr(fa, 'مشاهده حساب‌ها ←', 'View accounts →'),
              linkKey: const Key('dashboard.cash'),
              onLink: () => context.push('/cash'),
            );
          },
        ),
        KitSearch(
          large: true,
          readOnly: true,
          fieldKey: const Key('dashboard.search'),
          hint: tr(
            fa,
            'جست‌وجو در فاکتورها، کالاها و اشخاص',
            'Search invoices, products and contacts',
          ),
          onTap: () => _pushRoot(context, const SearchPage()),
        ),
        KitRoundTiles([
          KitTileItem(
            tr(fa, 'فروش', 'Sales'),
            'cart',
            () => context.push('/documents/sale'),
            key: const Key('dashboard.tile-sales'),
          ),
          KitTileItem(
            tr(fa, 'خرید', 'Purchases'),
            'receipt',
            () => context.push('/documents/purchase'),
            key: const Key('dashboard.tile-purchases'),
          ),
          KitTileItem(
            tr(fa, 'انبار', 'Inventory'),
            'box',
            () => context.go('/inventory'),
            key: const Key('dashboard.tile-inventory'),
          ),
          KitTileItem(
            tr(fa, 'اشخاص', 'Contacts'),
            'users',
            () => context.push('/contacts'),
            key: const Key('dashboard.tile-contacts'),
          ),
          KitTileItem(
            tr(fa, 'گزارش‌ها', 'Reports'),
            'chart',
            () => context.go('/reports'),
            key: const Key('dashboard.tile-reports'),
          ),
        ]),
        KitSectionHead(
          tr(fa, 'عملیات سریع', 'Quick actions'),
          action: tr(fa, 'مشاهده همه', 'See all'),
          actionKey: const Key('dashboard.quick-all'),
          onAction: () => context.go('/operations'),
        ),
        KitTiles([
          KitTileItem(
            tr(fa, 'فاکتور فروش', 'Sales invoice'),
            'receipt',
            () => context.push('/document-edit/sale/0'),
            key: const Key('dashboard.quick-sale'),
          ),
          KitTileItem(
            tr(fa, 'دریافت وجه', 'Receive payment'),
            'wallet',
            () => context.push('/payment-edit/receipt'),
            key: const Key('dashboard.quick-receipt'),
          ),
          KitTileItem(
            tr(fa, 'ثبت خرید', 'New purchase'),
            'cart',
            () => context.push('/document-edit/purchase/0'),
            key: const Key('dashboard.quick-purchase'),
          ),
          KitTileItem(
            tr(fa, 'افزودن کالا', 'Add product'),
            'box',
            () => context.push('/product-edit/0'),
            key: const Key('dashboard.quick-product'),
          ),
        ]),
        KitSectionHead(
          tr(fa, 'خلاصه امروز', "Today's summary"),
          action: tr(fa, 'جزئیات بیشتر', 'More details'),
          actionKey: const Key('dashboard.summary-more'),
          onAction: () => context.go('/reports'),
        ),
        AsyncView<_HomeData>(
          future: () => _HomeData.load(context),
          builder: (context, d) {
            final unit = currencyUnit(fa, app.toman);
            String money(int v) => amountDigits(v, fa: fa, toman: app.toman);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KitMetrics([
                  KitMetric(
                    tr(fa, 'فروش امروز', "Today's sales"),
                    money(d.todaySales),
                    unit,
                    key: const Key('dashboard.net-sales'),
                    onTap: () => context.push('/report/sales'),
                  ),
                  KitMetric(
                    tr(fa, 'فاکتورهای پرداخت‌نشده', 'Unpaid invoices'),
                    formatInt(d.unpaid, fa: fa),
                    tr(fa, 'فاکتور', 'invoices'),
                    key: const Key('dashboard.unpaid'),
                    onTap: () => context.push('/documents/sale'),
                  ),
                  KitMetric(
                    tr(fa, 'کالاهای کم‌موجودی', 'Low-stock items'),
                    formatInt(d.metrics['low_stock'] ?? 0, fa: fa),
                    tr(fa, 'کالا', 'items'),
                    key: const Key('dashboard.low-stock'),
                    onTap: () => context.go('/inventory'),
                  ),
                  KitMetric(
                    tr(fa, 'مطالبات مشتریان', 'Receivables'),
                    money(d.metrics['receivables'] ?? 0),
                    unit,
                    key: const Key('dashboard.receivables'),
                    onTap: () => context.push('/report/contacts'),
                  ),
                ]),
                KitSection(
                  title: tr(fa, 'آخرین فعالیت', 'Latest activity'),
                  children: [
                    if (d.recent.isEmpty)
                      KitParagraph(
                        tr(fa, 'هنوز سندی ثبت نشده است.', 'No documents yet.'),
                      ),
                    for (final doc in d.recent)
                      KitButton(
                        key: Key('dashboard.document.${ri(doc, 'id')}'),
                        tr(
                          fa,
                          '${_activityKind(fa, rs(doc, 'kind'))} ${rs(doc, 'number')} ثبت شد',
                          '${_activityKind(fa, rs(doc, 'kind'))} ${rs(doc, 'number')} recorded',
                        ),
                        icon: 'receipt',
                        onPressed: () =>
                            context.push('/document/${ri(doc, 'id')}'),
                      ),
                  ],
                ),
                KitButton(
                  key: const Key('dashboard.notifications'),
                  d.attention > 0
                      ? '${tr(fa, 'اعلان‌ها', 'Notifications')} (${formatInt(d.attention, fa: fa)})'
                      : tr(fa, 'اعلان‌ها', 'Notifications'),
                  icon: 'bell',
                  onPressed: () =>
                      _pushRoot(context, const NotificationsPage()),
                ),
              ],
            );
          },
        ),
        KitButton(
          key: const Key('dashboard.help'),
          tr(fa, 'راهنما', 'Help'),
          icon: 'help',
          onPressed: () => _pushRoot(context, const HelpPage()),
        ),
        KitSectionHead(
          tr(fa, 'روند فروش هفته', 'Weekly sales trend'),
          action: tr(fa, 'گزارش کامل', 'Full report'),
          actionKey: const Key('dashboard.sales-chart'),
          onAction: () => context.push('/report/sales'),
        ),
        AsyncView<List<(DateTime, int)>>(
          future: () => _weekSales(context),
          builder: (context, days) {
            final max = days.fold<int>(0, (m, d) => d.$2 > m ? d.$2 : m);
            return KitSection(
              children: [
                Semantics(
                  label: tr(fa, 'فروش هفت روز اخیر', 'Sales, last 7 days'),
                  child: KitBars(
                    values: [for (final d in days) max <= 0 ? 0.0 : d.$2 / max],
                    startLabel: _weekdayName(fa, days.first.$1),
                    endLabel: _weekdayName(fa, days.last.$1),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Posted sales totals for the last 7 days (oldest first).
Future<List<(DateTime, int)>> _weekSales(BuildContext context) async {
  final repo = context.app.repo;
  final today = DateTime.now();
  final days = [
    for (var i = 6; i >= 0; i--)
      DateTime(today.year, today.month, today.day).subtract(Duration(days: i)),
  ];
  final rows = await repo.q(
    "SELECT date, COALESCE(SUM(total),0) AS t FROM documents "
    "WHERE kind='sale' AND status='posted' AND date>=? AND date<=? "
    'GROUP BY date',
    [_iso(days.first), _iso(days.last)],
  );
  final byDate = {for (final r in rows) rs(r, 'date'): ri(r, 't')};
  return [for (final d in days) (d, byDate[_iso(d)] ?? 0)];
}

/// Cash & bank (account 1100) balance and today's movements.
class _CashData {
  const _CashData(this.balance, this.inToday, this.outToday);
  final int balance;
  final int inToday;
  final int outToday;

  static Future<_CashData> load(BuildContext context) async {
    final repo = context.app.repo;
    final rows = await repo.q(
      'SELECT COALESCE(SUM(jl.debit-jl.credit),0) AS bal, '
      'COALESCE(SUM(CASE WHEN je.date=? THEN jl.debit ELSE 0 END),0) AS i, '
      'COALESCE(SUM(CASE WHEN je.date=? THEN jl.credit ELSE 0 END),0) AS o '
      'FROM journal_lines jl JOIN accounts a ON a.id=jl.account_id '
      'JOIN journal_entries je ON je.id=jl.journal_id '
      "WHERE a.code='1100'",
      [todayIso(), todayIso()],
    );
    final r = rows.first;
    return _CashData(ri(r, 'bal'), ri(r, 'i'), ri(r, 'o'));
  }
}

class _HomeData {
  const _HomeData({
    required this.metrics,
    required this.todaySales,
    required this.unpaid,
    required this.recent,
    required this.attention,
  });
  final Map<String, int> metrics;
  final int todaySales;
  final int unpaid;
  final List<DbRow> recent;
  final int attention;

  static Future<_HomeData> load(BuildContext context) async {
    final repo = context.app.repo;
    final metrics = await repo.dashboard();
    final todaySales = await repo.scalar(
      "SELECT COALESCE(SUM(total),0) FROM documents "
      "WHERE kind='sale' AND status='posted' AND date=?",
      [todayIso()],
    );
    final unpaid = await repo.scalar(_unpaidSalesCountSql);
    final recent = await repo.q(
      'SELECT d.*, c.name AS contact_name FROM documents d '
      'LEFT JOIN contacts c ON c.id=d.contact_id '
      'ORDER BY d.id DESC LIMIT 3',
    );
    final items = await repo.q(_dueChequesSql, [todayIso()]);
    final overdue = await repo.scalar(_overdueSalesCountSql, [todayIso()]);
    return _HomeData(
      metrics: metrics,
      todaySales: todaySales,
      unpaid: unpaid,
      recent: recent,
      attention: (metrics['low_stock'] ?? 0) + items.length + overdue,
    );
  }
}

const _paidSub =
    'COALESCE((SELECT SUM(p.amount) FROM payments p '
    'WHERE p.document_id=d.id),0)';

const _unpaidSalesCountSql =
    "SELECT COUNT(*) FROM documents d WHERE d.kind='sale' "
    "AND d.status='posted' AND d.total > $_paidSub";

const _overdueSalesCountSql =
    "SELECT COUNT(*) FROM documents d WHERE d.kind='sale' "
    "AND d.status='posted' AND d.due_date<>'' AND d.due_date < ? "
    "AND d.total > $_paidSub";

const _dueChequesSql =
    'SELECT ch.*, c.name AS contact_name FROM cheques ch '
    'LEFT JOIN contacts c ON c.id=ch.contact_id '
    "WHERE ch.status='pending' AND ch.due_date <= date(?, '+7 day') "
    'ORDER BY ch.due_date';

/// Pushes a kit sub-screen above the shell (stack screens have no
/// bottom nav in v3, like the top-level routes).
Future<T?> _pushRoot<T>(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push<T>(MaterialPageRoute(builder: (_) => page));

/// Bottom sheet with one choice per row (filter / sort / kind).
Future<T?> _choose<T>(
  BuildContext context,
  String title,
  List<(T, String)> options,
  T? current,
) {
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          KitH2(title),
          const SizedBox(height: 8),
          for (final (v, label) in options)
            KitRecord(
              title: label,
              status: v == current ? '✓' : null,
              showChevron: false,
              onTap: () => Navigator.pop(ctx, v),
            ),
        ],
      ),
    ),
  );
}

/// «مرجوعی» — asks which return kind, then opens the return editor.
Future<void> _newReturn(BuildContext context) async {
  final fa = context.fa;
  final kind =
      await _choose<String>(context, tr(fa, 'نوع مرجوعی', 'Return type'), [
        ('sale_return', tr(fa, 'برگشت از فروش', 'Sale return')),
        ('purchase_return', tr(fa, 'برگشت از خرید', 'Purchase return')),
      ], null);
  if (kind != null && context.mounted) {
    context.push('/document-edit/$kind/0');
  }
}

/// «اسکن کالا» — scans a barcode and opens the matching product.
Future<void> _scanProduct(BuildContext context) async {
  final code = await scanCode(context);
  if (code == null || code.trim().isEmpty || !context.mounted) return;
  final product = await context.app.repo.productByBarcode(code.trim());
  if (!context.mounted) return;
  if (product == null) {
    showOk(
      context,
      'کالایی با بارکد $code یافت نشد.',
      'No product found for barcode $code.',
    );
    return;
  }
  context.push('/product-edit/${ri(product, 'id')}');
}

/// Operations tab — kit pages/operations.html.
class OperationsPage extends StatelessWidget {
  const OperationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPage(
      title: tr(fa, 'عملیات', 'Operations'),
      children: [
        KitSection(
          title: tr(fa, 'معاملات', 'Transactions'),
          children: [
            KitButton(
              key: const Key('operations.sales'),
              tr(fa, 'فروش جدید', 'New sale'),
              icon: 'receipt',
              onPressed: () => context.push('/document-edit/sale/0'),
            ),
            KitButton(
              key: const Key('operations.purchases'),
              tr(fa, 'خرید جدید', 'New purchase'),
              icon: 'cart',
              onPressed: () => context.push('/document-edit/purchase/0'),
            ),
            KitButton(
              key: const Key('operations.returns'),
              tr(fa, 'مرجوعی', 'Return'),
              icon: 'return',
              onPressed: () => _newReturn(context),
            ),
            KitButton(
              key: const Key('operations.quotes'),
              tr(fa, 'پیش‌فاکتور', 'Quote'),
              icon: 'receipt',
              onPressed: () => context.push('/document-edit/quote/0'),
            ),
            KitButton(
              key: const Key('operations.scan'),
              tr(fa, 'اسکن کالا', 'Scan product'),
              icon: 'scan',
              onPressed: () => _scanProduct(context),
            ),
          ],
        ),
        KitSection(
          title: tr(fa, 'مالی', 'Finance'),
          children: [
            KitButton(
              key: const Key('operations.payments'),
              tr(fa, 'دریافت و پرداخت', 'Receipts & payments'),
              icon: 'wallet',
              onPressed: () => context.push('/payments'),
            ),
            KitButton(
              key: const Key('operations.cash'),
              tr(fa, 'صندوق و بانک', 'Cash & bank'),
              icon: 'bank',
              onPressed: () => context.push('/cash'),
            ),
            KitButton(
              key: const Key('operations.expense'),
              tr(fa, 'هزینه و درآمد', 'Expenses & income'),
              icon: 'wallet',
              onPressed: () => _pushRoot(context, const ExpensesPage()),
            ),
            KitButton(
              key: const Key('operations.cheques'),
              tr(fa, 'چک‌ها', 'Cheques'),
              icon: 'receipt',
              onPressed: () => context.push('/cheques'),
            ),
            KitButton(
              key: const Key('operations.journal'),
              tr(fa, 'اسناد حسابداری', 'Journal'),
              icon: 'book',
              onPressed: () => context.push('/journal'),
            ),
            KitButton(
              key: const Key('operations.accounts'),
              tr(fa, 'کدینگ حساب‌ها', 'Chart of accounts'),
              icon: 'book',
              onPressed: () => context.push('/accounts'),
            ),
          ],
        ),
        KitSection(
          title: tr(fa, 'اطلاعات پایه', 'Master data'),
          children: [
            KitButton(
              key: const Key('operations.contacts'),
              tr(fa, 'اشخاص', 'Contacts'),
              icon: 'users',
              onPressed: () => context.push('/contacts'),
            ),
            KitButton(
              key: const Key('operations.products'),
              tr(fa, 'کالاها', 'Products'),
              icon: 'box',
              onPressed: () => context.push('/products'),
            ),
            KitButton(
              key: const Key('operations.warehouses'),
              tr(fa, 'انبارها', 'Warehouses'),
              icon: 'box',
              onPressed: () => context.push('/warehouses'),
            ),
          ],
        ),
        KitButton(
          key: const Key('operations.more'),
          tr(fa, 'بیشتر', 'More'),
          icon: 'more',
          onPressed: () => _pushRoot(context, const MorePage()),
        ),
      ],
    );
  }
}

/// «بیشتر» — kit pages/more.html.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    Widget rec(
      String id,
      String tFa,
      String tEn,
      String sFa,
      String sEn,
      VoidCallback onTap,
    ) => KitRecord(
      key: Key('more.$id'),
      title: tr(fa, tFa, tEn),
      subtitle: tr(fa, sFa, sEn),
      onTap: onTap,
    );
    void go(String route) => context.go(route);
    void push(String route) => context.push(route);
    return KitPage(
      title: tr(fa, 'بیشتر', 'More'),
      children: [
        KitSection(
          title: tr(fa, 'عملیات و مدیریت', 'Operations & management'),
          children: [
            rec(
              'purchases',
              'خرید',
              'Purchases',
              'فاکتورهای خرید از تأمین‌کنندگان',
              'Purchase invoices from suppliers',
              () => push('/documents/purchase'),
            ),
            rec(
              'returns',
              'مرجوعی',
              'Returns',
              'برگشت از فروش و برگشت از خرید',
              'Sale and purchase returns',
              () => push('/returns'),
            ),
            rec(
              'products',
              'کالا و خدمات',
              'Products & services',
              'فهرست کالاها، قیمت و موجودی',
              'Products, prices and stock',
              () => push('/products'),
            ),
            rec(
              'warehouses',
              'انبارها',
              'Warehouses',
              'تعریف و مدیریت محل‌های نگهداری',
              'Define and manage storage locations',
              () => push('/warehouses'),
            ),
            rec(
              'stock-count',
              'انبارگردانی',
              'Stock count',
              'مقایسه موجودی واقعی با دفتری',
              'Compare physical and book stock',
              () => push('/stock-count'),
            ),
            rec(
              'stock-transfer',
              'انتقال انبار',
              'Stock transfer',
              'انتقال کالا بین انبارها بدون تغییر موجودی کل',
              'Move goods between warehouses without changing total stock',
              () => push('/stock-transfer'),
            ),
            rec(
              'payments',
              'دریافت و پرداخت',
              'Receipts & payments',
              'گردش وجوه و تسویه حساب اشخاص',
              'Cash movements and settlements',
              () => push('/payments'),
            ),
            rec(
              'cash',
              'صندوق و بانک',
              'Cash & bank',
              'موجودی و گردش حساب‌های نقدی',
              'Cash account balances and flows',
              () => push('/cash'),
            ),
            rec(
              'expenses',
              'هزینه و درآمد',
              'Expenses & income',
              'ثبت هزینه‌ها و درآمدهای غیر فروش',
              'Record non-sales expenses and income',
              () => _pushRoot(context, const ExpensesPage()),
            ),
            rec(
              'cheques',
              'چک‌ها',
              'Cheques',
              'مدیریت چک‌های دریافتی و پرداختی',
              'Received and issued cheques',
              () => push('/cheques'),
            ),
            rec(
              'accounts',
              'کدینگ حساب‌ها',
              'Chart of accounts',
              'ساختار حسابداری دوبل',
              'Double-entry account structure',
              () => push('/accounts'),
            ),
            rec(
              'journal',
              'اسناد حسابداری',
              'Journal',
              'دفتر روزنامه و اسناد خودکار',
              'Journal and automatic entries',
              () => push('/journal'),
            ),
            rec(
              'reports',
              'گزارش‌ها',
              'Reports',
              'مرکز گزارش‌های مالی و عملیاتی',
              'Financial and operational reports',
              () => go('/reports'),
            ),
            rec(
              'settings',
              'تنظیمات',
              'Settings',
              'شخصی‌سازی برنامه و اطلاعات کسب‌وکار',
              'App preferences and business details',
              () => push('/settings'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Reports tab — kit pages/reports.html.
class ReportsTabPage extends StatelessWidget {
  const ReportsTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final b = app.business;
    String range = tr(fa, 'بازه مالی انتخاب‌شده', 'Selected fiscal period');
    if (b != null && rs(b, 'fiscal_start').isNotEmpty) {
      final s = formatDate(rs(b, 'fiscal_start'), fa: fa, jalali: app.jalali);
      final e = formatDate(rs(b, 'fiscal_end'), fa: fa, jalali: app.jalali);
      range = tr(fa, 'بازه مالی $s تا $e', 'Fiscal period $s – $e');
    }
    const reports = [
      ('contacts', 'بدهکاران و بستانکاران', 'Debtors & creditors'),
      ('sales', 'گزارش خرید و فروش', 'Sales & purchases'),
      ('stock', 'ارزش موجودی', 'Stock valuation'),
      ('profit', 'سود و زیان', 'Profit & loss'),
      ('balance', 'ترازنامه', 'Balance sheet'),
      ('trial', 'تراز آزمایشی', 'Trial balance'),
      ('ledger', 'دفتر کل و معین', 'General & subsidiary ledger'),
      ('cashflow', 'گردش نقدینگی', 'Cash flow'),
      ('returns', 'گزارش مرجوعی', 'Returns report'),
    ];
    return KitPage(
      title: tr(fa, 'گزارش‌ها', 'Reports'),
      children: [
        KitSection(
          title: tr(fa, 'همه بخش‌ها', 'All sections'),
          children: [
            for (final (kind, tFa, tEn) in reports)
              KitRecord(
                key: Key('reports.$kind'),
                title: tr(fa, tFa, tEn),
                subtitle: range,
                onTap: () => context.push('/report/$kind'),
              ),
          ],
        ),
      ],
    );
  }
}

enum _StockFilter { all, low }

enum _StockSort { name, value, qty }

/// Inventory tab — kit pages/inventory.html (stock list).
class InventoryTabPage extends StatefulWidget {
  const InventoryTabPage({super.key});

  @override
  State<InventoryTabPage> createState() => _InventoryTabPageState();
}

class _InventoryTabPageState extends State<InventoryTabPage> {
  final _search = TextEditingController();
  _StockFilter _filter = _StockFilter.all;
  int? _warehouseId;
  _StockSort _sort = _StockSort.name;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _isLow(DbRow r) {
    final min = ri(r, 'low_stock_milli');
    return min > 0 && ri(r, 'qty_milli') <= min;
  }

  String _sortLabel(bool fa, _StockSort s) => switch (s) {
    _StockSort.name => tr(fa, 'نام کالا', 'Product name'),
    _StockSort.value => tr(fa, 'ارزش موجودی', 'Stock value'),
    _StockSort.qty => tr(fa, 'موجودی', 'Quantity'),
  };

  Future<void> _pickFilter(List<DbRow> warehouses) async {
    final fa = context.fa;
    final v = await _choose<String>(
      context,
      tr(fa, 'فیلتر', 'Filter'),
      [
        ('all', tr(fa, 'همه', 'All')),
        ('low', tr(fa, 'کم‌موجودی', 'Low stock')),
        for (final w in warehouses)
          (
            'w${ri(w, 'id')}',
            tr(fa, 'انبار ${rs(w, 'name')}', 'Warehouse ${rs(w, 'name')}'),
          ),
      ],
      _warehouseId != null
          ? 'w$_warehouseId'
          : (_filter == _StockFilter.low ? 'low' : 'all'),
    );
    if (v == null || !mounted) return;
    setState(() {
      _warehouseId = v.startsWith('w') ? int.tryParse(v.substring(1)) : null;
      _filter = v == 'low' ? _StockFilter.low : _StockFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    String money(int v) => amountDigits(v, fa: fa, toman: app.toman);
    return KitPage(
      title: tr(fa, 'موجودی انبار', 'Stock levels'),
      children: [
        KitSearch(
          fieldKey: const Key('inventory.search'),
          hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        KitButton(
          key: const Key('inventory.adjust'),
          tr(fa, 'تعدیل موجودی', 'Stock adjustment'),
          icon: 'plus',
          primary: true,
          onPressed: () => context.push('/stock-adjust'),
        ),
        _Cached<({List<DbRow> rows, List<DbRow> warehouses})>(
          load: () async => (
            rows: await app.repo.inventory(),
            warehouses: await app.repo.warehouses(),
          ),
          builder: (context, data) {
            final q = normalizeForSearch(_search.text.trim());
            var rows = data.rows.where((r) {
              if (_filter == _StockFilter.low && !_isLow(r)) return false;
              if (_warehouseId != null &&
                  ri(r, 'warehouse_id') != _warehouseId) {
                return false;
              }
              if (q.isEmpty) return true;
              return normalizeForSearch(
                '${rs(r, 'product_name')} ${rs(r, 'warehouse_name')}',
              ).contains(q);
            }).toList();
            switch (_sort) {
              case _StockSort.name:
                break;
              case _StockSort.value:
                rows.sort((a, b) => ri(b, 'value').compareTo(ri(a, 'value')));
              case _StockSort.qty:
                rows.sort(
                  (a, b) => ri(b, 'qty_milli').compareTo(ri(a, 'qty_milli')),
                );
            }
            final filtered =
                _filter != _StockFilter.all || _warehouseId != null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KitChips([
                  KitChip(
                    tr(fa, 'همه', 'All'),
                    key: const Key('inventory.all'),
                    selected: !filtered,
                    onTap: () => setState(() {
                      _filter = _StockFilter.all;
                      _warehouseId = null;
                    }),
                  ),
                  KitChip(
                    tr(fa, 'فیلتر', 'Filter'),
                    key: const Key('inventory.filter'),
                    selected: filtered,
                    onTap: () => _pickFilter(data.warehouses),
                  ),
                  KitChip(
                    _sort == _StockSort.name
                        ? tr(fa, 'مرتب‌سازی', 'Sort')
                        : '${tr(fa, 'مرتب‌سازی', 'Sort')}: ${_sortLabel(fa, _sort)}',
                    key: const Key('inventory.sort'),
                    selected: _sort != _StockSort.name,
                    onTap: () async {
                      final v = await _choose<_StockSort>(
                        context,
                        tr(fa, 'مرتب‌سازی', 'Sort'),
                        [
                          for (final s in _StockSort.values)
                            (s, _sortLabel(fa, s)),
                        ],
                        _sort,
                      );
                      if (v != null && mounted) setState(() => _sort = v);
                    },
                  ),
                ], firstSelected: false),
                if (rows.isEmpty)
                  EmptyState(
                    faText: data.rows.isEmpty
                        ? 'هنوز موجودی‌ای ثبت نشده است.'
                        : 'موردی یافت نشد.',
                    enText: data.rows.isEmpty
                        ? 'No stock recorded yet.'
                        : 'Nothing found.',
                  ),
                for (final r in rows) _stockCard(context, r, money),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _stockCard(BuildContext context, DbRow r, String Function(int) money) {
    final fa = context.fa;
    final qty = ri(r, 'qty_milli');
    final value = ri(r, 'value');
    final unitCost = qty > 0 ? mulDivRound(value, 1000, qty) : 0;
    final qtyText = formatQty(qty, fa: fa);
    final pid = ri(r, 'product_id');
    return KitSection(
      key: Key('inventory.row.$pid.${ri(r, 'warehouse_id')}'),
      children: [
        KitRecord(
          key: Key('inventory.open.$pid.${ri(r, 'warehouse_id')}'),
          title: rs(r, 'product_name'),
          subtitle: '${rs(r, 'warehouse_name')} · $qtyText',
          status: money(value),
          statusColor: _isLow(r) ? const Color(0xFFC0392B) : null,
          onTap: () => context.push('/kardex/$pid'),
        ),
        KitKV(tr(fa, 'کالا', 'Product'), rs(r, 'product_name')),
        KitKV(tr(fa, 'انبار', 'Warehouse'), rs(r, 'warehouse_name')),
        KitKV(
          tr(fa, 'موجودی', 'On hand'),
          '$qtyText ${rs(r, 'product_unit')}'.trim(),
        ),
        KitKV(
          tr(fa, 'حداقل', 'Minimum'),
          formatQty(ri(r, 'low_stock_milli'), fa: fa),
        ),
        KitKV(tr(fa, 'بهای واحد', 'Unit cost'), money(unitCost)),
        KitKV(tr(fa, 'ارزش موجودی', 'Stock value'), money(value)),
      ],
    );
  }
}

/// My account tab — kit pages/profile.html.
class AccountTabPage extends StatelessWidget {
  const AccountTabPage({super.key});

  Future<void> _lock(BuildContext context) async {
    final app = context.app;
    final user = app.currentUser;
    if (user == null || rs(user, 'protection') != 'password') {
      showOk(
        context,
        'برای قفل برنامه ابتدا در «امنیت محلی» رمز عبور تعریف کنید.',
        'Set a password in Local security before locking the app.',
      );
      context.push('/security');
      return;
    }
    final router = GoRouter.of(context);
    app.signOut();
    router.go('/login');
  }

  Future<void> _signOut(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      actionId: 'account.sign-out.confirm',
      titleFa: 'خروج از حساب',
      titleEn: 'Sign out',
      bodyFa: 'از حساب کاربری فعلی خارج می‌شوید.',
      bodyEn: 'You will be signed out of the current account.',
    );
    if (!ok || !context.mounted) return;
    final app = context.app;
    final router = GoRouter.of(context);
    app.signOut();
    router.go(app.state.name == 'login' ? '/login' : '/account-select');
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final user = app.currentUser;
    final business = app.business == null ? '' : rs(app.business!, 'name');
    final name = user == null ? '' : rs(user, 'display_name');
    return KitPage(
      title: tr(fa, 'حساب من', 'My Account'),
      children: [
        KitSection(
          title: name.isEmpty && user != null ? rs(user, 'username') : name,
          children: [
            KitSmall(
              business.isEmpty
                  ? tr(fa, 'مدیر محلی', 'Local admin')
                  : tr(fa, 'مدیر محلی · $business', 'Local admin · $business'),
            ),
            const SizedBox(height: 6),
            KitButton(
              key: const Key('account.settings'),
              tr(fa, 'تنظیمات', 'Settings'),
              icon: 'settings',
              onPressed: () => context.push('/settings'),
            ),
            KitButton(
              key: const Key('account.appearance'),
              tr(fa, 'ظاهر برنامه', 'Appearance'),
              icon: 'moon',
              onPressed: () => context.push('/appearance'),
            ),
            KitButton(
              key: const Key('account.security'),
              tr(fa, 'امنیت محلی', 'Local security'),
              icon: 'lock',
              onPressed: () => context.push('/security'),
            ),
            KitButton(
              key: const Key('account.backup'),
              tr(fa, 'پشتیبان‌گیری', 'Backup'),
              icon: 'folder',
              onPressed: () => context.push('/backup'),
            ),
            KitButton(
              key: const Key('account.users'),
              tr(fa, 'کاربران', 'Users'),
              icon: 'users',
              onPressed: () => context.push('/users'),
            ),
            KitButton(
              key: const Key('account.audit'),
              tr(fa, 'تاریخچه', 'History'),
              icon: 'book',
              onPressed: () => context.push('/audit'),
            ),
            KitButton(
              key: const Key('account.lock'),
              tr(fa, 'قفل برنامه', 'Lock app'),
              onPressed: () => _lock(context),
            ),
            KitButton(
              key: const Key('account.sign-out'),
              tr(fa, 'خروج از حساب', 'Sign out'),
              onPressed: () => _signOut(context),
            ),
          ],
        ),
      ],
    );
  }
}

enum _RetFilter { all, saleReturn, purchaseReturn, draft, posted, settled }

enum _RetSort { newest, oldest, amount }

/// Returns list — kit pages/returns.html.
class ReturnsPage extends StatefulWidget {
  const ReturnsPage({super.key});

  @override
  State<ReturnsPage> createState() => _ReturnsPageState();
}

class _ReturnsPageState extends State<ReturnsPage> {
  final _search = TextEditingController();
  _RetFilter _filter = _RetFilter.all;
  _RetSort _sort = _RetSort.newest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _filterLabel(bool fa, _RetFilter f) => switch (f) {
    _RetFilter.all => tr(fa, 'همه', 'All'),
    _RetFilter.saleReturn => tr(fa, 'برگشت از فروش', 'Sale returns'),
    _RetFilter.purchaseReturn => tr(fa, 'برگشت از خرید', 'Purchase returns'),
    _RetFilter.draft => tr(fa, 'پیش‌نویس', 'Draft'),
    _RetFilter.posted => tr(fa, 'قطعی', 'Posted'),
    _RetFilter.settled => tr(fa, 'تسویه', 'Settled'),
  };

  String _sortLabel(bool fa, _RetSort s) => switch (s) {
    _RetSort.newest => tr(fa, 'جدیدترین', 'Newest'),
    _RetSort.oldest => tr(fa, 'قدیمی‌ترین', 'Oldest'),
    _RetSort.amount => tr(fa, 'بیشترین مبلغ', 'Largest amount'),
  };

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final unit = currencyUnit(fa, app.toman);
    String money(int v) => amountDigits(v, fa: fa, toman: app.toman);
    return KitPage(
      title: tr(fa, 'مرجوعی', 'Returns'),
      children: [
        KitSearch(
          fieldKey: const Key('returns.search'),
          hint: tr(fa, 'جست‌وجو در فهرست', 'Search the list'),
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        KitButton(
          key: const Key('returns.new'),
          tr(fa, 'سند جدید', 'New document'),
          icon: 'plus',
          primary: true,
          onPressed: () => _newReturn(context),
        ),
        KitChips([
          KitChip(
            tr(fa, 'همه', 'All'),
            key: const Key('returns.all'),
            selected: _filter == _RetFilter.all,
            onTap: () => setState(() => _filter = _RetFilter.all),
          ),
          KitChip(
            _filter == _RetFilter.all
                ? tr(fa, 'فیلتر', 'Filter')
                : _filterLabel(fa, _filter),
            key: const Key('returns.filter'),
            selected: _filter != _RetFilter.all,
            onTap: () async {
              final v = await _choose<_RetFilter>(
                context,
                tr(fa, 'فیلتر', 'Filter'),
                [for (final f in _RetFilter.values) (f, _filterLabel(fa, f))],
                _filter,
              );
              if (v != null && mounted) setState(() => _filter = v);
            },
          ),
          KitChip(
            _sort == _RetSort.newest
                ? tr(fa, 'مرتب‌سازی', 'Sort')
                : '${tr(fa, 'مرتب‌سازی', 'Sort')}: ${_sortLabel(fa, _sort)}',
            key: const Key('returns.sort'),
            selected: _sort != _RetSort.newest,
            onTap: () async {
              final v = await _choose<_RetSort>(
                context,
                tr(fa, 'مرتب‌سازی', 'Sort'),
                [for (final s in _RetSort.values) (s, _sortLabel(fa, s))],
                _sort,
              );
              if (v != null && mounted) setState(() => _sort = v);
            },
          ),
        ], firstSelected: false),
        _Cached<({List<DbRow> docs, Map<int, int> paid})>(
          token: _search.text.trim(),
          load: () async {
            final s = _search.text.trim();
            final docs = [
              ...await app.repo.documents('sale_return', search: s),
              ...await app.repo.documents('purchase_return', search: s),
            ];
            final paidRows = await app.repo.q(
              'SELECT document_id, SUM(amount) AS paid FROM payments '
              'WHERE document_id IS NOT NULL GROUP BY document_id',
            );
            return (
              docs: docs,
              paid: {
                for (final r in paidRows) ri(r, 'document_id'): ri(r, 'paid'),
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

            String statusOf(DbRow d) {
              final st = rs(d, 'status');
              if (st == 'draft') return tr(fa, 'پیش‌نویس', 'Draft');
              if (st == 'void' || st == 'voided') {
                return tr(fa, 'باطل‌شده', 'Void');
              }
              if (remainingOf(d) <= 0) return tr(fa, 'تسویه', 'Settled');
              return tr(fa, 'قطعی', 'Posted');
            }

            final rows = data.docs.where((d) {
              final st = rs(d, 'status');
              return switch (_filter) {
                _RetFilter.all => true,
                _RetFilter.saleReturn => rs(d, 'kind') == 'sale_return',
                _RetFilter.purchaseReturn => rs(d, 'kind') == 'purchase_return',
                _RetFilter.draft => st == 'draft',
                _RetFilter.posted => st == 'posted' && remainingOf(d) > 0,
                _RetFilter.settled => st == 'posted' && remainingOf(d) <= 0,
              };
            }).toList();
            int byDate(DbRow a, DbRow b) {
              final c = rs(a, 'date').compareTo(rs(b, 'date'));
              return c != 0 ? c : ri(a, 'id').compareTo(ri(b, 'id'));
            }

            switch (_sort) {
              case _RetSort.newest:
                rows.sort((a, b) => byDate(b, a));
              case _RetSort.oldest:
                rows.sort(byDate);
              case _RetSort.amount:
                rows.sort((a, b) => ri(b, 'total').compareTo(ri(a, 'total')));
            }
            if (rows.isEmpty) {
              return EmptyState(
                faText: data.docs.isEmpty
                    ? 'هنوز سند مرجوعی ثبت نشده است.'
                    : 'موردی یافت نشد.',
                enText: data.docs.isEmpty
                    ? 'No return documents yet.'
                    : 'Nothing found.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final d in rows)
                  Builder(
                    builder: (context) {
                      final number = fa
                          ? toFaDigits(rs(d, 'number'))
                          : rs(d, 'number');
                      final date = formatDate(
                        rs(d, 'date'),
                        fa: fa,
                        jalali: app.jalali,
                      );
                      final party = rs(d, 'contact_name');
                      final status = statusOf(d);
                      return KitSection(
                        key: Key('returns.row.${ri(d, 'id')}'),
                        children: [
                          KitRecord(
                            key: Key('returns.open.${ri(d, 'id')}'),
                            title: number,
                            subtitle: [
                              date,
                              party,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            status: status,
                            onTap: () =>
                                context.push('/document/${ri(d, 'id')}'),
                          ),
                          KitKV(tr(fa, 'شماره سند', 'Document no.'), number),
                          KitKV(
                            tr(fa, 'نوع', 'Type'),
                            docKindLabel(fa, rs(d, 'kind')),
                          ),
                          KitKV(tr(fa, 'تاریخ', 'Date'), date),
                          KitKV(
                            tr(fa, 'طرف حساب', 'Counterparty'),
                            party.isEmpty ? '—' : party,
                          ),
                          KitKV(
                            tr(fa, 'مبلغ ($unit)', 'Amount ($unit)'),
                            money(ri(d, 'total')),
                          ),
                          KitKV(
                            tr(fa, 'مانده', 'Remaining'),
                            money(remainingOf(d)),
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

/// Notifications — kit pages/notifications.html («نیازمند توجه»).
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return KitPage(
      title: tr(fa, 'اعلان‌ها', 'Notifications'),
      children: [
        AsyncView<({int low, int overdue, int cheques, String seen})>(
          future: () async {
            final today = todayIso();
            final m = await app.repo.dashboard();
            final overdue = await app.repo.scalar(_overdueSalesCountSql, [
              today,
            ]);
            final cheques = await app.repo.q(_dueChequesSql, [today]);
            final settings = await app.repo.settings();
            return (
              low: m['low_stock'] ?? 0,
              overdue: overdue,
              cheques: cheques.length,
              seen: settings['notifications_seen'] ?? '',
            );
          },
          builder: (context, d) {
            final total = d.low + d.overdue + d.cheques;
            return KitSection(
              title: tr(fa, 'نیازمند توجه', 'Needs attention'),
              children: [
                if (total == 0)
                  KitParagraph(
                    tr(
                      fa,
                      'در حال حاضر موردی نیازمند توجه نیست.',
                      'Nothing needs your attention right now.',
                    ),
                  ),
                if (d.low > 0)
                  KitButton(
                    key: const Key('notifications.low-stock'),
                    tr(
                      fa,
                      '${formatInt(d.low, fa: fa)} کالای کم‌موجودی',
                      '${formatInt(d.low)} low-stock items',
                    ),
                    icon: 'box',
                    onPressed: () => context.go('/inventory'),
                  ),
                if (d.overdue > 0)
                  KitButton(
                    key: const Key('notifications.overdue'),
                    tr(
                      fa,
                      'مطالبات سررسید گذشته (${formatInt(d.overdue, fa: fa)})',
                      'Overdue receivables (${formatInt(d.overdue)})',
                    ),
                    icon: 'wallet',
                    onPressed: () => context.push('/report/contacts'),
                  ),
                if (d.cheques > 0)
                  KitButton(
                    key: const Key('notifications.cheques'),
                    tr(
                      fa,
                      'چک‌های سررسید (${formatInt(d.cheques, fa: fa)})',
                      'Cheques due (${formatInt(d.cheques)})',
                    ),
                    icon: 'calendar',
                    onPressed: () => context.push('/cheques'),
                  ),
              ],
            );
          },
        ),
        KitButton(
          key: const Key('notifications.mark-read'),
          tr(fa, 'علامت‌گذاری همه به عنوان خوانده شده', 'Mark all as read'),
          onPressed: () async {
            await app.repo.setSetting(
              'notifications_seen',
              DateTime.now().toIso8601String(),
            );
            if (!context.mounted) return;
            showOk(
              context,
              'همه اعلان‌ها خوانده شد.',
              'All notifications marked as read.',
            );
          },
        ),
      ],
    );
  }
}

/// Global search — kit pages/search.html.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final q = _query.text.trim();
    return KitPage(
      title: tr(fa, 'جست‌وجوی سراسری', 'Global search'),
      children: [
        KitField(
          label: tr(fa, 'جست‌وجو', 'Search'),
          controller: _query,
          fieldKey: const Key('search.query'),
          hint: tr(fa, 'فاکتور، کالا یا شخص', 'Invoice, product or contact'),
          onChanged: (_) => setState(() {}),
        ),
        if (q.isEmpty)
          KitParagraph(
            tr(
              fa,
              'نام کالا، شماره سند یا نام شخص را وارد کنید.',
              'Type a product name, document number or contact name.',
            ),
          )
        else
          _Cached<
            ({List<DbRow> products, List<DbRow> docs, List<DbRow> contacts})
          >(
            token: q,
            load: () async {
              final docs = <DbRow>[];
              for (final k in const [
                'sale',
                'purchase',
                'sale_return',
                'purchase_return',
                'quote',
              ]) {
                docs.addAll(await app.repo.documents(k, search: q));
              }
              docs.sort((a, b) => ri(b, 'id').compareTo(ri(a, 'id')));
              return (
                products: (await app.repo.products(
                  search: q,
                )).take(20).toList(),
                docs: docs.take(20).toList(),
                contacts: (await app.repo.contacts(
                  search: q,
                )).take(20).toList(),
              );
            },
            builder: (context, r) {
              final none = tr(fa, 'موردی یافت نشد.', 'Nothing found.');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KitSection(
                    title: tr(fa, 'کالاها', 'Products'),
                    children: [
                      if (r.products.isEmpty) KitSmall(none),
                      for (final p in r.products)
                        KitButton(
                          key: Key('search.product.${ri(p, 'id')}'),
                          rs(p, 'sku').isEmpty
                              ? rs(p, 'name')
                              : '${rs(p, 'name')} · ${rs(p, 'sku')}',
                          icon: 'box',
                          onPressed: () =>
                              context.push('/product-edit/${ri(p, 'id')}'),
                        ),
                    ],
                  ),
                  KitSection(
                    title: tr(fa, 'اسناد', 'Documents'),
                    children: [
                      if (r.docs.isEmpty) KitSmall(none),
                      for (final d in r.docs)
                        KitButton(
                          key: Key('search.document.${ri(d, 'id')}'),
                          '${_activityKind(fa, rs(d, 'kind'))} ${rs(d, 'number')}',
                          icon: 'receipt',
                          onPressed: () =>
                              context.push('/document/${ri(d, 'id')}'),
                        ),
                    ],
                  ),
                  KitSection(
                    title: tr(fa, 'اشخاص', 'Contacts'),
                    children: [
                      if (r.contacts.isEmpty) KitSmall(none),
                      for (final c in r.contacts)
                        KitButton(
                          key: Key('search.contact.${ri(c, 'id')}'),
                          rs(c, 'name'),
                          icon: 'user',
                          onPressed: () =>
                              context.push('/contact/${ri(c, 'id')}'),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        KitButton(
          key: const Key('search.clear'),
          tr(fa, 'پاک کردن جست‌وجو', 'Clear search'),
          onPressed: q.isEmpty ? null : () => setState(_query.clear),
        ),
      ],
    );
  }
}

/// Offline help — kit pages/help.html.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  void _guide(BuildContext context, String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KitH2(title),
              const SizedBox(height: 8),
              KitParagraph(body),
              KitButton(
                context.fa ? 'متوجه شدم' : 'Got it',
                primary: true,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPage(
      title: tr(fa, 'راهنمای آفلاین', 'Offline help'),
      children: [
        KitSection(
          title: tr(fa, 'راهنمای سریع', 'Quick guide'),
          children: [
            KitParagraph(
              tr(
                fa,
                'برای فروش، ابتدا مشتری و کالا را انتخاب کنید. اسکن فقط به پیش‌نویس اضافه می‌کند. ثبت قطعی موجودی و حساب را تغییر می‌دهد.',
                'To sell, first choose the customer and products. Scanning only adds to the draft. Posting changes stock and accounts.',
              ),
            ),
            KitButton(
              key: const Key('help.new-invoice'),
              tr(fa, 'ایجاد فاکتور', 'Create invoice'),
              icon: 'receipt',
              onPressed: () => context.push('/document-edit/sale/0'),
            ),
            KitButton(
              key: const Key('help.scan'),
              tr(fa, 'راهنمای اسکن', 'Scanning guide'),
              icon: 'scan',
              onPressed: () => _guide(
                context,
                tr(fa, 'راهنمای اسکن', 'Scanning guide'),
                tr(
                  fa,
                  'در فاکتور، «اسکن بارکد / QR» را بزنید و بارکد کالا را داخل کادر سبز نگه دارید. کالای پیدا‌شده فقط به پیش‌نویس اضافه می‌شود. اگر دوربین در دسترس نیست، کد را دستی وارد کنید. بارکد ناشناخته را می‌توانید به یک کالا متصل کنید.',
                  'In an invoice, tap "Scan barcode / QR" and keep the barcode inside the green frame. A found product is only added to the draft. If the camera is unavailable, enter the code manually. An unknown barcode can be linked to a product.',
                ),
              ),
            ),
            KitButton(
              key: const Key('help.export'),
              tr(fa, 'راهنمای خروجی', 'Export guide'),
              icon: 'pdf',
              onPressed: () => _guide(
                context,
                tr(fa, 'راهنمای خروجی', 'Export guide'),
                tr(
                  fa,
                  'از صفحه هر فاکتور «خروجی PDF» را بزنید، اندازه کاغذ و زبان را انتخاب کنید، پیش‌نمایش را ببینید و سپس فایل را ذخیره، چاپ یا اشتراک‌گذاری کنید. گزارش‌ها خروجی CSV دارند و پشتیبان کامل از «پشتیبان‌گیری» گرفته می‌شود.',
                  'From any invoice tap "PDF export", choose paper size and language, check the preview, then save, print or share the file. Reports export to CSV, and a full backup is made from Backup.',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
