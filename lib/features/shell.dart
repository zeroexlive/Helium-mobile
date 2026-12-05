import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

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
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(
            key: const Key('shell.home'),
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: tr(fa, 'خانه', 'Home'),
          ),
          NavigationDestination(
            key: const Key('shell.operations'),
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view),
            label: tr(fa, 'عملیات', 'Operations'),
          ),
          NavigationDestination(
            key: const Key('shell.reports'),
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon: const Icon(Icons.bar_chart),
            label: tr(fa, 'گزارش‌ها', 'Reports'),
          ),
          NavigationDestination(
            key: const Key('shell.inventory'),
            icon: const Icon(Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2),
            label: tr(fa, 'انبار', 'Inventory'),
          ),
          NavigationDestination(
            key: const Key('shell.account'),
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: tr(fa, 'حساب من', 'My Account'),
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.actionId, this.icon, this.fa, this.en, this.route);
  final String actionId;
  final IconData icon;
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
        mainAxisExtent: 104,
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
                  Icon(it.icon, color: Theme.of(context).colorScheme.primary),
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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          app.business == null ? 'Helium' : rs(app.business!, 'name'),
        ),
        actions: [
          IconButton(
            key: const Key('home.refresh'),
            icon: const Icon(Icons.refresh),
            onPressed: app.bump,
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
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisExtent: 128,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  MetricCard(
                    actionId: 'dashboard.net-sales',
                    titleFa: 'فروش خالص',
                    titleEn: 'Net sales',
                    icon: Icons.trending_up,
                    route: '/report/sales',
                    value: MoneyText(m['net_sales'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.gross-profit',
                    titleFa: 'سود ناخالص',
                    titleEn: 'Gross profit',
                    icon: Icons.savings_outlined,
                    route: '/report/profit',
                    value: MoneyText(m['gross_profit'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.receivables',
                    titleFa: 'دریافتنی‌ها',
                    titleEn: 'Receivables',
                    icon: Icons.arrow_downward,
                    route: '/report/contacts',
                    value: MoneyText(m['receivables'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.payables',
                    titleFa: 'پرداختنی‌ها',
                    titleEn: 'Payables',
                    icon: Icons.arrow_upward,
                    route: '/report/contacts',
                    value: MoneyText(m['payables'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.cash',
                    titleFa: 'موجودی صندوق و بانک',
                    titleEn: 'Cash & bank',
                    icon: Icons.account_balance_wallet_outlined,
                    route: '/cash',
                    value: MoneyText(m['cash_bank'] ?? 0),
                  ),
                  MetricCard(
                    actionId: 'dashboard.stock-value',
                    titleFa: 'ارزش موجودی انبار',
                    titleEn: 'Stock value',
                    icon: Icons.inventory_2_outlined,
                    route: '/report/stock',
                    value: MoneyText(m['stock_value'] ?? 0),
                  ),
                ],
              ),
              if ((m['low_stock'] ?? 0) > 0 || (m['pending_cheques'] ?? 0) > 0)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.notifications_outlined),
                    title: Text(
                      [
                        if ((m['low_stock'] ?? 0) > 0)
                          '${formatInt(m['low_stock']!, fa: fa)} ${tr(fa, 'کالای کم‌موجود', 'low-stock items')}',
                        if ((m['pending_cheques'] ?? 0) > 0)
                          '${formatInt(m['pending_cheques']!, fa: fa)} ${tr(fa, 'چک در جریان', 'pending cheques')}',
                      ].join(' • '),
                    ),
                    onTap: () => context.push('/inventory-list'),
                  ),
                ),
              SectionTitle(tr(fa, 'دسترسی سریع', 'Quick actions')),
              _MenuGrid([
                _MenuItem(
                  'dashboard.quick-sale',
                  Icons.receipt_long,
                  'فروش جدید',
                  'New sale',
                  '/document-edit/sale/0',
                ),
                _MenuItem(
                  'dashboard.quick-purchase',
                  Icons.shopping_cart,
                  'خرید جدید',
                  'New purchase',
                  '/document-edit/purchase/0',
                ),
                _MenuItem(
                  'dashboard.quick-receipt',
                  Icons.payments,
                  'دریافت',
                  'Receive',
                  '/payment-edit/receipt',
                ),
                _MenuItem(
                  'dashboard.quick-contact',
                  Icons.person_add,
                  'شخص جدید',
                  'New contact',
                  '/contact-edit/0',
                ),
              ]),
              SectionTitle(tr(fa, 'اسناد اخیر', 'Recent documents')),
              if (data.recent.isEmpty)
                EmptyState(
                  faText: 'هنوز سندی ثبت نشده است.',
                  enText: 'No documents yet.',
                ),
              ...data.recent.map(
                (d) => Card(
                  child: ListTile(
                    key: Key('dashboard.document.${ri(d, 'id')}'),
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
            ],
          );
        },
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
      appBar: AppBar(title: Text(tr(fa, 'عملیات', 'Operations'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionTitle(tr(fa, 'خرید و فروش', 'Sales & purchases')),
          _MenuGrid(const [
            _MenuItem(
              'operations.sales',
              Icons.receipt_long,
              'فروش',
              'Sales',
              '/documents/sale',
            ),
            _MenuItem(
              'operations.purchases',
              Icons.shopping_cart,
              'خرید',
              'Purchases',
              '/documents/purchase',
            ),
            _MenuItem(
              'operations.returns',
              Icons.assignment_return_outlined,
              'مرجوعی‌ها',
              'Returns',
              '/returns',
            ),
            _MenuItem(
              'operations.quotes',
              Icons.request_quote_outlined,
              'پیش‌فاکتور',
              'Quotes',
              '/documents/quote',
            ),
            _MenuItem(
              'operations.contacts',
              Icons.people_outline,
              'اشخاص',
              'Contacts',
              '/contacts',
            ),
            _MenuItem(
              'operations.products',
              Icons.inventory_2_outlined,
              'کالا و خدمات',
              'Products',
              '/products',
            ),
          ]),
          SectionTitle(tr(fa, 'خزانه', 'Treasury')),
          _MenuGrid(const [
            _MenuItem(
              'operations.payments',
              Icons.payments_outlined,
              'دریافت و پرداخت',
              'Receipts & payments',
              '/payments',
            ),
            _MenuItem(
              'operations.cash',
              Icons.account_balance_wallet_outlined,
              'صندوق و بانک',
              'Cash & bank',
              '/cash',
            ),
            _MenuItem(
              'operations.cheques',
              Icons.fact_check_outlined,
              'چک‌ها',
              'Cheques',
              '/cheques',
            ),
            _MenuItem(
              'operations.expense',
              Icons.outbound_outlined,
              'هزینه',
              'Expense',
              '/payment-edit/expense',
            ),
            _MenuItem(
              'operations.income',
              Icons.move_to_inbox_outlined,
              'درآمد',
              'Income',
              '/payment-edit/income',
            ),
            _MenuItem(
              'operations.transfer',
              Icons.swap_horiz,
              'انتقال وجه',
              'Transfer',
              '/payment-edit/transfer',
            ),
          ]),
          SectionTitle(tr(fa, 'حسابداری', 'Accounting')),
          _MenuGrid(const [
            _MenuItem(
              'operations.accounts',
              Icons.account_tree_outlined,
              'کدینگ حساب‌ها',
              'Chart of accounts',
              '/accounts',
            ),
            _MenuItem(
              'operations.journal',
              Icons.menu_book_outlined,
              'اسناد حسابداری',
              'Journal',
              '/journal',
            ),
            _MenuItem(
              'operations.settings',
              Icons.settings_outlined,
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
              Icons.assignment_return_outlined,
              'برگشت از فروش',
              'Sale returns',
              '/documents/sale_return',
            ),
            _MenuItem(
              'returns.purchase',
              Icons.assignment_return_outlined,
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
      appBar: AppBar(title: Text(tr(fa, 'گزارش‌ها', 'Reports'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuGrid(const [
            _MenuItem(
              'reports.contacts',
              Icons.people_outline,
              'بدهکاران و بستانکاران',
              'Debtors & creditors',
              '/report/contacts',
            ),
            _MenuItem(
              'reports.sales',
              Icons.bar_chart_outlined,
              'خرید و فروش',
              'Sales & purchases',
              '/report/sales',
            ),
            _MenuItem(
              'reports.stock',
              Icons.inventory_2_outlined,
              'ارزش موجودی',
              'Stock valuation',
              '/report/stock',
            ),
            _MenuItem(
              'reports.profit',
              Icons.trending_up_outlined,
              'سود و زیان',
              'Profit & loss',
              '/report/profit',
            ),
            _MenuItem(
              'reports.balance',
              Icons.balance_outlined,
              'ترازنامه',
              'Balance sheet',
              '/report/balance',
            ),
            _MenuItem(
              'reports.trial',
              Icons.fact_check_outlined,
              'تراز آزمایشی',
              'Trial balance',
              '/report/trial',
            ),
            _MenuItem(
              'reports.ledger',
              Icons.menu_book_outlined,
              'دفتر کل',
              'General ledger',
              '/report/ledger',
            ),
            _MenuItem(
              'reports.cashflow',
              Icons.waterfall_chart_outlined,
              'گردش نقدینگی',
              'Cash flow',
              '/report/cashflow',
            ),
            _MenuItem(
              'reports.returns',
              Icons.assignment_return_outlined,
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
      appBar: AppBar(title: Text(tr(fa, 'انبار', 'Inventory'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuGrid(const [
            _MenuItem(
              'inventory.list',
              Icons.inventory_2_outlined,
              'موجودی انبار',
              'Stock levels',
              '/inventory-list',
            ),
            _MenuItem(
              'inventory.products',
              Icons.category_outlined,
              'کالا و خدمات',
              'Products',
              '/products',
            ),
            _MenuItem(
              'inventory.warehouses',
              Icons.warehouse_outlined,
              'انبارها',
              'Warehouses',
              '/warehouses',
            ),
            _MenuItem(
              'inventory.adjust',
              Icons.tune_outlined,
              'تعدیل / رسید و حواله',
              'Adjustment',
              '/stock-adjust',
            ),
            _MenuItem(
              'inventory.transfer',
              Icons.swap_horiz_outlined,
              'انتقال انبار',
              'Transfer',
              '/stock-transfer',
            ),
            _MenuItem(
              'inventory.valuation',
              Icons.bar_chart_outlined,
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
      appBar: AppBar(title: Text(tr(fa, 'حساب من', 'My Account'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                radius: 28,
                child: Icon(Icons.person, size: 28),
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
              Icons.settings_outlined,
              'تنظیمات',
              'Settings',
              '/settings',
            ),
            _MenuItem(
              'account.appearance',
              Icons.palette_outlined,
              'ظاهر و زبان',
              'Appearance',
              '/appearance',
            ),
            _MenuItem(
              'account.security',
              Icons.lock_outline,
              'امنیت',
              'Security',
              '/security',
            ),
            _MenuItem(
              'account.backup',
              Icons.backup_outlined,
              'پشتیبان‌گیری',
              'Backup',
              '/backup',
            ),
            _MenuItem(
              'account.users',
              Icons.people_outline,
              'کاربران',
              'Users',
              '/users',
            ),
            _MenuItem(
              'account.audit',
              Icons.history,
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
            icon: const Icon(Icons.logout),
            label: Text(tr(fa, 'خروج از حساب', 'Sign out')),
          ),
        ],
      ),
    );
  }
}
