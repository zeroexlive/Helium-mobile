import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import 'catalog.dart' show docKindLabel, docStatusLabel;

/// Five bottom destinations: Home, Operations, Reports, Inventory,
/// My Account. Each branch keeps its own navigation stack.
class ShellPage extends StatelessWidget {
  const ShellPage({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      body: shell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).navigationBarTheme.backgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14234B33),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
          child: NavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              NavigationDestination(
                key: const Key('shell.home'),
                icon: KitIcon('dashboard', size: 24),
                selectedIcon: KitIcon('dashboard', size: 24),
                label: tr(fa, 'خانه', 'Home'),
              ),
              NavigationDestination(
                key: const Key('shell.operations'),
                icon: KitIcon('more'),
                selectedIcon: KitIcon('more'),
                label: tr(fa, 'عملیات', 'Operations'),
              ),
              NavigationDestination(
                key: const Key('shell.reports'),
                icon: KitIcon('chart'),
                selectedIcon: KitIcon('chart'),
                label: tr(fa, 'گزارش‌ها', 'Reports'),
              ),
              NavigationDestination(
                key: const Key('shell.inventory'),
                icon: KitIcon('box'),
                selectedIcon: KitIcon('box'),
                label: tr(fa, 'انبار', 'Inventory'),
              ),
              NavigationDestination(
                key: const Key('shell.account'),
                icon: KitIcon('user'),
                selectedIcon: KitIcon('user'),
                label: tr(fa, 'حساب من', 'My Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.actionId, this.icon, this.fa, this.en, this.route);
  final String actionId;
  final String icon;
  final String fa;
  final String en;
  final String route;
}

class _MenuGrid extends StatelessWidget {
  const _MenuGrid(this.items);
  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisExtent: 92,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final it = items[i];
        return Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            key: Key(it.actionId),
            borderRadius: BorderRadius.circular(20),
            onTap: () => context.push(it.route),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  KitIcon(
                    it.icon,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(fa, it.fa, it.en),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dashboard matching kit reference pages/dashboard.html +
/// screens/dashboard.png: mint hero with welcome illustration,
/// search pill, five round tiles, quick-action tiles, tinted
/// summary metrics, latest activity, notifications/help rows.
/// All values are real DB data; no sample numbers.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final user = app.currentUser;
    final name = user == null ? '' : rs(user, 'display_name');
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'هلیوم', 'Helium')),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 16),
            child: BrandMark(size: 32),
          ),
        ],
      ),
      body: AsyncView<({Map<String, int> metrics, List<DbRow> recent})>(
        future: () async {
          final metrics = await app.repo.dashboard();
          final recent = await app.repo.q(
            'SELECT d.*, c.name AS contact_name FROM documents d '
            'LEFT JOIN contacts c ON c.id=d.contact_id '
            'ORDER BY d.id DESC LIMIT 8',
          );
          return (metrics: metrics, recent: recent);
        },
        builder: (context, data) {
          final m = data.metrics;
          final dark = Theme.of(context).brightness == Brightness.dark;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
            children: [
              // Hero (reference .hero: mint, radius 28, illustration)
              Container(
                constraints: const BoxConstraints(minHeight: 150),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF284A35) : HeliumColors.mint,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            name.isEmpty
                                ? tr(fa, 'سلام 👋', 'Hello 👋')
                                : tr(fa, 'سلام $name 👋', 'Hello $name 👋'),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: dark
                                  ? const Color(0xFFD2EAD8)
                                  : const Color(0xFF0B6739),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tr(fa, 'به هلیوم خوش آمدید', 'Welcome to Helium'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            tr(
                              fa,
                              'امروز به کسب‌وکارتان سر و سامان بدهید.',
                              'Get your business organized today.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: dark
                                  ? const Color(0xFFD2EAD8)
                                  : HeliumColors.muted,
                            ),
                          ),
                          if (app.business != null)
                            Text(
                              rs(app.business!, 'name'),
                              style: const TextStyle(fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: const KitImage(
                        'welcome-illustration',
                        width: 150,
                        height: 92,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Search pill (reference .btn.search)
              OutlinedButton.icon(
                key: const Key('dashboard.search'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(32),
                  ),
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide.none,
                ),
                onPressed: () => context.push('/contacts'),
                icon: const KitIcon('search', size: 21),
                label: Text(
                  tr(
                    fa,
                    'جست‌وجو در فاکتورها، کالاها و اشخاص',
                    'Search invoices, products and contacts',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Round tiles (reference .roundtiles)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _RoundTile(
                    'dashboard.tile-sales',
                    'cart',
                    'فروش',
                    'Sales',
                    '/documents/sale',
                  ),
                  _RoundTile(
                    'dashboard.tile-purchases',
                    'receipt',
                    'خرید',
                    'Purchases',
                    '/documents/purchase',
                  ),
                  _RoundTile(
                    'dashboard.tile-inventory',
                    'box',
                    'انبار',
                    'Inventory',
                    '/inventory-list',
                  ),
                  _RoundTile(
                    'dashboard.tile-contacts',
                    'users',
                    'اشخاص',
                    'Contacts',
                    '/contacts',
                  ),
                  _RoundTile(
                    'dashboard.tile-reports',
                    'chart',
                    'گزارش‌ها',
                    'Reports',
                    '/report/sales',
                  ),
                ],
              ),
              SectionTitle(
                tr(fa, 'عملیات سریع', 'Quick actions'),
                linkText: tr(fa, 'مشاهده همه', 'See all'),
                linkKey: const Key('dashboard.quick-all'),
                onLink: () => context.push('/documents/sale'),
              ),
              _MenuGrid(const [
                _MenuItem(
                  'dashboard.quick-sale',
                  'receipt',
                  'فاکتور فروش',
                  'Sales invoice',
                  '/document-edit/sale/0',
                ),
                _MenuItem(
                  'dashboard.quick-receipt',
                  'wallet',
                  'دریافت وجه',
                  'Receive payment',
                  '/payment-edit/receipt',
                ),
                _MenuItem(
                  'dashboard.quick-purchase',
                  'cart',
                  'ثبت خرید',
                  'New purchase',
                  '/document-edit/purchase/0',
                ),
                _MenuItem(
                  'dashboard.quick-product',
                  'box',
                  'افزودن کالا',
                  'Add product',
                  '/product-edit/0',
                ),
              ]),
              SectionTitle(
                tr(fa, 'خلاصه امروز', "Today's summary"),
                linkText: tr(fa, 'جزئیات بیشتر', 'More details'),
                linkKey: const Key('dashboard.summary-more'),
                onLink: () => context.push('/report/sales'),
              ),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisExtent: 112,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                children: [
                  MetricCard(
                    actionId: 'dashboard.net-sales',
                    titleFa: 'فروش خالص',
                    titleEn: 'Net sales',
                    icon: 'chart',
                    tint: const Color(0xFFEEF8F0),
                    route: '/report/sales',
                    value: MoneyText(m['net_sales'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.receivables',
                    titleFa: 'مطالبات مشتریان',
                    titleEn: 'Receivables',
                    icon: 'wallet',
                    tint: const Color(0xFFFFF8ED),
                    route: '/report/contacts',
                    value: MoneyText(m['receivables'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.low-stock',
                    titleFa: 'کالاهای کم‌موجودی',
                    titleEn: 'Low-stock items',
                    icon: 'box',
                    tint: const Color(0xFFFFF1F0),
                    route: '/inventory-list',
                    value: Text(formatInt(m['low_stock'] ?? 0, fa: fa)),
                  ),
                  MetricCard(
                    actionId: 'dashboard.cash',
                    titleFa: 'موجودی صندوق و بانک',
                    titleEn: 'Cash & bank',
                    icon: 'bank',
                    tint: const Color(0xFFEFF8FC),
                    route: '/cash',
                    value: MoneyText(m['cash_bank'] ?? 0),
                  ),
                ],
              ),
              SectionTitle(tr(fa, 'آخرین فعالیت', 'Latest activity')),
              if (data.recent.isEmpty)
                EmptyState(
                  faText: 'هنوز سندی ثبت نشده است.',
                  enText: 'No documents yet.',
                ),
              ...data.recent.map(
                (d) => Card(
                  child: ListTile(
                    key: Key('dashboard.document.${ri(d, 'id')}'),
                    leading: const KitIcon('receipt'),
                    title: Text(
                      '${docKindLabel(fa, rs(d, 'kind'))} ${rs(d, 'number')}',
                    ),
                    subtitle: Text(
                      [
                        rs(d, 'contact_name'),
                        formatDate(rs(d, 'date'), fa: fa, jalali: app.jalali),
                        docStatusLabel(fa, rs(d, 'status')),
                      ].where((s) => s.isNotEmpty).join(' • '),
                    ),
                    trailing: MoneyText(ri(d, 'total')),
                    onTap: () => context.push('/document/${ri(d, 'id')}'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('dashboard.notifications'),
                onPressed: () => context.push('/inventory-list'),
                icon: const KitIcon('bell'),
                label: Text(
                  (m['pending_cheques'] ?? 0) > 0
                      ? '${tr(fa, 'اعلان‌ها', 'Notifications')} • ${formatInt(m['pending_cheques']!, fa: fa)} ${tr(fa, 'چک در جریان', 'pending cheques')}'
                      : tr(fa, 'اعلان‌ها', 'Notifications'),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('dashboard.help'),
                onPressed: () => context.push('/settings'),
                icon: const KitIcon('help'),
                label: Text(tr(fa, 'راهنما', 'Help')),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RoundTile extends StatelessWidget {
  const _RoundTile(this.actionId, this.icon, this.fa, this.en, this.route);
  final String actionId;
  final String icon;
  final String fa;
  final String en;
  final String route;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key(actionId),
      borderRadius: BorderRadius.circular(20),
      onTap: () => context.push(route),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x16234B33),
                  blurRadius: 16,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Center(child: KitIcon(icon, size: 27)),
          ),
          const SizedBox(height: 7),
          Text(
            tr(context.fa, fa, en),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class OperationsPage extends StatelessWidget {
  const OperationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'عملیات', 'Operations')),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 16),
            child: BrandMark(size: 32),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionTitle(tr(fa, 'خرید و فروش', 'Sales & purchases')),
          _MenuGrid(const [
            _MenuItem(
              'operations.sales',
              'receipt',
              'فروش',
              'Sales',
              '/documents/sale',
            ),
            _MenuItem(
              'operations.purchases',
              'cart',
              'خرید',
              'Purchases',
              '/documents/purchase',
            ),
            _MenuItem(
              'operations.returns',
              'return',
              'مرجوعی‌ها',
              'Returns',
              '/returns',
            ),
            _MenuItem(
              'operations.quotes',
              'receipt',
              'پیش‌فاکتور',
              'Quotes',
              '/documents/quote',
            ),
            _MenuItem(
              'operations.contacts',
              'users',
              'اشخاص',
              'Contacts',
              '/contacts',
            ),
            _MenuItem(
              'operations.products',
              'box',
              'کالا و خدمات',
              'Products',
              '/products',
            ),
          ]),
          SectionTitle(tr(fa, 'خزانه', 'Treasury')),
          _MenuGrid(const [
            _MenuItem(
              'operations.payments',
              'wallet',
              'دریافت و پرداخت',
              'Receipts & payments',
              '/payments',
            ),
            _MenuItem(
              'operations.cash',
              'wallet',
              'صندوق و بانک',
              'Cash & bank',
              '/cash',
            ),
            _MenuItem(
              'operations.cheques',
              'check',
              'چک‌ها',
              'Cheques',
              '/cheques',
            ),
            _MenuItem(
              'operations.expense',
              'arrow',
              'هزینه',
              'Expense',
              '/payment-edit/expense',
            ),
            _MenuItem(
              'operations.income',
              'download',
              'درآمد',
              'Income',
              '/payment-edit/income',
            ),
            _MenuItem(
              'operations.transfer',
              'arrow',
              'انتقال وجه',
              'Transfer',
              '/payment-edit/transfer',
            ),
          ]),
          SectionTitle(tr(fa, 'حسابداری', 'Accounting')),
          _MenuGrid(const [
            _MenuItem(
              'operations.accounts',
              'book',
              'کدینگ حساب‌ها',
              'Chart of accounts',
              '/accounts',
            ),
            _MenuItem(
              'operations.journal',
              'book',
              'اسناد حسابداری',
              'Journal',
              '/journal',
            ),
            _MenuItem(
              'operations.settings',
              'settings',
              'تنظیمات',
              'Settings',
              '/settings',
            ),
          ]),
        ],
      ),
    );
  }
}

class ReturnsPage extends StatelessWidget {
  const ReturnsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'مرجوعی‌ها', 'Returns'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuGrid(const [
            _MenuItem(
              'returns.sale',
              'return',
              'برگشت از فروش',
              'Sale returns',
              '/documents/sale_return',
            ),
            _MenuItem(
              'returns.purchase',
              'return',
              'برگشت خرید',
              'Purchase returns',
              '/documents/purchase_return',
            ),
          ]),
        ],
      ),
    );
  }
}

class ReportsTabPage extends StatelessWidget {
  const ReportsTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'گزارش‌ها', 'Reports')),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 16),
            child: BrandMark(size: 32),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuGrid(const [
            _MenuItem(
              'reports.contacts',
              'users',
              'بدهکاران و بستانکاران',
              'Debtors & creditors',
              '/report/contacts',
            ),
            _MenuItem(
              'reports.sales',
              'chart',
              'خرید و فروش',
              'Sales & purchases',
              '/report/sales',
            ),
            _MenuItem(
              'reports.stock',
              'box',
              'ارزش موجودی',
              'Stock valuation',
              '/report/stock',
            ),
            _MenuItem(
              'reports.profit',
              'chart',
              'سود و زیان',
              'Profit & loss',
              '/report/profit',
            ),
            _MenuItem(
              'reports.balance',
              'book',
              'ترازنامه',
              'Balance sheet',
              '/report/balance',
            ),
            _MenuItem(
              'reports.trial',
              'check',
              'تراز آزمایشی',
              'Trial balance',
              '/report/trial',
            ),
            _MenuItem(
              'reports.ledger',
              'book',
              'دفتر کل',
              'General ledger',
              '/report/ledger',
            ),
            _MenuItem(
              'reports.cashflow',
              'chart',
              'گردش نقدینگی',
              'Cash flow',
              '/report/cashflow',
            ),
            _MenuItem(
              'reports.returns',
              'return',
              'مرجوعی',
              'Returns',
              '/report/returns',
            ),
          ]),
        ],
      ),
    );
  }
}

class InventoryTabPage extends StatelessWidget {
  const InventoryTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'انبار', 'Inventory')),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 16),
            child: BrandMark(size: 32),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuGrid(const [
            _MenuItem(
              'inventory.list',
              'box',
              'موجودی انبار',
              'Stock levels',
              '/inventory-list',
            ),
            _MenuItem(
              'inventory.products',
              'box',
              'کالا و خدمات',
              'Products',
              '/products',
            ),
            _MenuItem(
              'inventory.warehouses',
              'building',
              'انبارها',
              'Warehouses',
              '/warehouses',
            ),
            _MenuItem(
              'inventory.adjust',
              'settings',
              'تعدیل / رسید و حواله',
              'Adjustment',
              '/stock-adjust',
            ),
            _MenuItem(
              'inventory.transfer',
              'arrow',
              'انتقال انبار',
              'Transfer',
              '/stock-transfer',
            ),
            _MenuItem(
              'inventory.count',
              'scan',
              'انبارگردانی',
              'Stock count',
              '/stock-count',
            ),
            _MenuItem(
              'inventory.valuation',
              'chart',
              'ارزش موجودی',
              'Valuation',
              '/report/stock',
            ),
          ]),
        ],
      ),
    );
  }
}

class AccountTabPage extends StatelessWidget {
  const AccountTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    final user = app.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(fa, 'حساب من', 'My Account')),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 16),
            child: BrandMark(size: 32),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                radius: 28,
                child: KitIcon('user', size: 28),
              ),
              title: Text(
                user == null ? '' : rs(user, 'display_name'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              subtitle: Text(
                [
                  if (app.business != null) rs(app.business!, 'name'),
                  if (user != null) rs(user, 'username'),
                ].join(' • '),
              ),
            ),
          ),
          _MenuGrid(const [
            _MenuItem(
              'account.settings',
              'settings',
              'تنظیمات',
              'Settings',
              '/settings',
            ),
            _MenuItem(
              'account.appearance',
              'moon',
              'ظاهر و زبان',
              'Appearance',
              '/appearance',
            ),
            _MenuItem(
              'account.security',
              'lock',
              'امنیت',
              'Security',
              '/security',
            ),
            _MenuItem(
              'account.backup',
              'download',
              'پشتیبان‌گیری',
              'Backup',
              '/backup',
            ),
            _MenuItem('account.users', 'users', 'کاربران', 'Users', '/users'),
            _MenuItem(
              'account.audit',
              'calendar',
              'تاریخچه',
              'Audit',
              '/audit',
            ),
          ]),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            key: const Key('account.sign-out'),
            onPressed: () {
              app.signOut();
              context.go(
                app.state.name == 'login' ? '/login' : '/account-select',
              );
            },
            icon: KitIcon('back'),
            label: Text(tr(fa, 'خروج از حساب', 'Sign out')),
          ),
        ],
      ),
    );
  }
}
