import 'package:flutter/material.dart';
import '../widgets/kit_assets.dart';
import 'package:go_router/go_router.dart';

import '../features/auth.dart';
import '../features/catalog.dart';
import '../features/documents.dart';
import '../features/invoice_pdf.dart';
import '../features/stock_count.dart';
import '../features/onboarding.dart';
import '../features/reports.dart';
import '../features/settings.dart';
import '../features/shell.dart';
import '../features/treasury.dart';
import 'session.dart';

/// Typed routes with auth guards. Unauthenticated states can only
/// reach welcome/setup/login/account-select/remove-password; the
/// shell and all data screens require a session.
GoRouter buildRouter(AppController app) {
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: app,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final publicRoutes = {
        '/welcome',
        '/setup',
        '/login',
        '/account-select',
        '/remove-password',
        '/error',
      };
      switch (app.state) {
        case StartupState.loading:
          return loc == '/loading' ? null : '/loading';
        case StartupState.error:
          return loc == '/error' ? null : '/error';
        case StartupState.setup:
          return (loc == '/welcome' || loc == '/setup') ? null : '/welcome';
        case StartupState.login:
          return (loc == '/login' || loc == '/remove-password')
              ? null
              : '/login';
        case StartupState.accountSelect:
          return loc == '/account-select' ? null : '/account-select';
        case StartupState.ready:
          return publicRoutes.contains(loc) ? '/home' : null;
      }
    },
    routes: [
      GoRoute(
        path: '/loading',
        builder: (context, state) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(
        path: '/error',
        builder: (context, state) => _ErrorPage(app: app),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomePage(),
      ),
      GoRoute(path: '/setup', builder: (context, state) => const SetupPage()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/account-select',
        builder: (context, state) => const AccountSelectPage(),
      ),
      GoRoute(
        path: '/remove-password',
        builder: (context, state) => const RemovePasswordPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellPage(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/operations',
                builder: (context, state) => const OperationsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                builder: (context, state) => const ReportsTabPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/inventory',
                builder: (context, state) => const InventoryTabPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/account',
                builder: (context, state) => const AccountTabPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/contacts',
        builder: (context, state) => const ContactsPage(),
      ),
      GoRoute(
        path: '/contact/:id',
        builder: (context, state) =>
            ContactDetailPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/contact-edit/:id',
        builder: (context, state) =>
            ContactEditPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/products',
        builder: (context, state) => const ProductsPage(),
      ),
      GoRoute(
        path: '/product-edit/:id',
        builder: (context, state) =>
            ProductEditPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/warehouses',
        builder: (context, state) => const WarehousesPage(),
      ),
      GoRoute(
        path: '/cash',
        builder: (context, state) => const CashAccountsPage(),
      ),
      GoRoute(
        path: '/documents/:kind',
        builder: (context, state) =>
            DocumentsPage(kind: state.pathParameters['kind']!),
      ),
      GoRoute(
        path: '/document-edit/:kind/:id',
        builder: (context, state) => DocumentEditPage(
          kind: state.pathParameters['kind']!,
          id: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/document/:id',
        builder: (context, state) =>
            DocumentDetailPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/document-pdf/:id',
        builder: (context, state) =>
            InvoicePdfPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/stock-count',
        builder: (context, state) => const StockCountPage(),
      ),
      GoRoute(
        path: '/returns',
        builder: (context, state) => const ReturnsPage(),
      ),
      GoRoute(
        path: '/payments',
        builder: (context, state) => const PaymentsPage(),
      ),
      GoRoute(
        path: '/payment-edit/:kind',
        builder: (context, state) =>
            PaymentEditPage(kind: state.pathParameters['kind']!),
      ),
      GoRoute(
        path: '/cheques',
        builder: (context, state) => const ChequesPage(),
      ),
      GoRoute(
        path: '/cheque-edit',
        builder: (context, state) => const ChequeEditPage(),
      ),
      GoRoute(
        path: '/inventory-list',
        builder: (context, state) => const InventoryPage(),
      ),
      GoRoute(
        path: '/kardex/:id',
        builder: (context, state) =>
            KardexPage(productId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/stock-adjust',
        builder: (context, state) => const StockAdjustPage(),
      ),
      GoRoute(
        path: '/stock-transfer',
        builder: (context, state) => const StockTransferPage(),
      ),
      GoRoute(
        path: '/accounts',
        builder: (context, state) => const AccountsPage(),
      ),
      GoRoute(
        path: '/journal',
        builder: (context, state) => const JournalsPage(),
      ),
      GoRoute(
        path: '/journal-edit',
        builder: (context, state) => const JournalEditPage(),
      ),
      GoRoute(
        path: '/journal/:id',
        builder: (context, state) =>
            JournalDetailPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/report/:kind',
        builder: (context, state) =>
            ReportPage(kind: state.pathParameters['kind']!),
      ),
      GoRoute(
        path: '/ledger/:code',
        builder: (context, state) =>
            LedgerPage(code: state.pathParameters['code']!),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: '/appearance',
        builder: (context, state) => const AppearancePage(),
      ),
      GoRoute(
        path: '/security',
        builder: (context, state) => const SecurityPage(),
      ),
      GoRoute(path: '/backup', builder: (context, state) => const BackupPage()),
      GoRoute(path: '/users', builder: (context, state) => const UsersPage()),
      GoRoute(path: '/audit', builder: (context, state) => const AuditPage()),
    ],
  );
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final fa = app.fa;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KitIcon('info', size: 56),
              const SizedBox(height: 16),
              Text(
                fa
                    ? 'پایگاه داده قابل خواندن نیست. داده‌ای حذف یا جایگزین نشده است.'
                    : 'The database cannot be read. Nothing was deleted or replaced.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                app.errorDetail,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('error.retry'),
                onPressed: app.init,
                child: Text(fa ? 'تلاش مجدد' : 'Retry'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('error.restore'),
                onPressed: () => restoreBackupFlow(context),
                child: Text(fa ? 'بازیابی نسخه پشتیبان' : 'Restore a backup'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
