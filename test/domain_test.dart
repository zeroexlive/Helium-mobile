import 'package:flutter_test/flutter_test.dart';
import 'package:helium_mobile/core/format.dart';
import 'package:helium_mobile/data/db.dart';
import 'package:helium_mobile/data/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('format', () {
    test('money parsing is exact, Persian digits supported', () {
      expect(parseMoney('۱۲۳۴', toman: true), 12340);
      expect(parseMoney('1,234', toman: false), 1234);
      expect(parseMoney('abc'), isNull);
      expect(formatMoney(12340, fa: false, toman: true), '1,234 Toman');
      // Non-divisible IRR is never silently rounded to toman.
      expect(formatMoney(12345, fa: false, toman: true), '12,345 IRR');
    });

    test('quantity milli-units', () {
      expect(parseQty('2.5'), 2500);
      expect(parseQty('۰٫۵'), 500);
      expect(formatQty(2500, fa: false), '2.5');
    });

    test('jalali conversion', () {
      final j = gregorianToJalali(2024, 3, 20);
      expect((j.y, j.m, j.d), (1403, 1, 1));
      final j2 = gregorianToJalali(2025, 12, 5);
      expect((j2.y, j2.m, j2.d), (1404, 9, 14));
    });
  });

  group('domain', () {
    late Repo repo;

    setUp(() async {
      repo = Repo(HeliumDb.memory());
    });

    tearDown(() async {
      await repo.db.close();
    });

    Future<void> setupUnprotected() => repo.createWorkspace(
      SetupInput(
        businessName: 'Test Co',
        fiscalStart: '2025-01-01',
        fiscalEnd: '2025-12-31',
        warehouseName: 'Main',
        cashName: 'Cash',
        adminName: 'Admin',
        username: 'admin',
      ),
    );

    test('fresh install is unconfigured and has no sample data', () async {
      expect(await repo.isConfigured(), isFalse);
      expect(await repo.contacts(), isEmpty);
      expect(await repo.products(), isEmpty);
      expect(await repo.documents('sale'), isEmpty);
      // Chart of accounts baseline exists (reference data only).
      expect((await repo.accounts()).length, greaterThan(10));
    });

    test('purchase -> sale -> return -> payment acceptance', () async {
      await setupUnprotected();
      final warehouse = (await repo.warehouses()).first;
      final cash = (await repo.cashAccounts()).first;
      final contactId = await repo.saveContact({
        'name': 'Partner',
        'is_customer': 1,
        'is_supplier': 1,
      });
      final productId = await repo.saveProduct({
        'name': 'Widget',
        'unit': 'عدد',
        'purchase_price': 10000,
        'sale_price': 20000,
      });

      // Purchase 100 @ 10,000 minor.
      final purchaseId = await repo.saveDraft(
        kind: 'purchase',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-01',
        lines: [
          LineInput(productId: productId, qtyMilli: 100000, unitPrice: 10000),
        ],
      );
      await repo.postDocument(purchaseId);

      // Sale 5 @ 20,000 minor.
      final saleId = await repo.saveDraft(
        kind: 'sale',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-02',
        lines: [
          LineInput(productId: productId, qtyMilli: 5000, unitPrice: 20000),
        ],
      );
      await repo.postDocument(saleId);

      // Return 2 of the 5 at original price/cost.
      final saleLines = await repo.documentLines(saleId);
      final returnId = await repo.saveDraft(
        kind: 'sale_return',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-03',
        sourceDocumentId: saleId,
        lines: [
          LineInput(
            productId: productId,
            qtyMilli: 2000,
            unitPrice: 20000,
            sourceLineId: ri(saleLines.first, 'id'),
          ),
        ],
      );
      await repo.postDocument(returnId);

      // Excess return is rejected and rolls back.
      final excessId = await repo.saveDraft(
        kind: 'sale_return',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-04',
        sourceDocumentId: saleId,
        lines: [
          LineInput(
            productId: productId,
            qtyMilli: 4000,
            unitPrice: 20000,
            sourceLineId: ri(saleLines.first, 'id'),
          ),
        ],
      );
      await expectLater(
        repo.postDocument(excessId),
        throwsA(isA<HeliumException>()),
      );
      await repo.deleteDraft(excessId);

      // Receive the remaining receivable: 100k - 40k = 60k.
      await repo.recordPayment(
        kind: 'receipt',
        amount: 60000,
        date: '2025-02-05',
        contactId: contactId,
        cashAccountId: ri(cash, 'id'),
      );

      final dash = await repo.dashboard();
      expect(dash['net_sales'], 60000);
      expect(dash['cogs'], 30000);
      expect(dash['gross_profit'], 30000);
      expect(dash['receivables'], 0);
      expect(dash['payables'], 1000000);
      expect(dash['cash_bank'], 60000);
      expect(dash['stock_value'], 970000);

      final inv = await repo.inventory();
      expect(inv.length, 1);
      expect(ri(inv.first, 'qty_milli'), 97000);
      expect(await repo.verifyLedger(), isTrue);
    });

    test('negative stock sale is rejected atomically', () async {
      await setupUnprotected();
      final warehouse = (await repo.warehouses()).first;
      final contactId = await repo.saveContact({'name': 'C', 'is_customer': 1});
      final productId = await repo.saveProduct({'name': 'P'});
      final saleId = await repo.saveDraft(
        kind: 'sale',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-01',
        lines: [
          LineInput(productId: productId, qtyMilli: 1000, unitPrice: 100),
        ],
      );
      await expectLater(
        repo.postDocument(saleId),
        throwsA(isA<HeliumException>()),
      );
      final doc = await repo.document(saleId);
      expect(rs(doc!, 'status'), 'draft');
      expect(await repo.journals(), isEmpty);
    });

    test('weighted average cost across purchases', () async {
      await setupUnprotected();
      final warehouse = (await repo.warehouses()).first;
      final contactId = await repo.saveContact({'name': 'S', 'is_supplier': 1});
      final productId = await repo.saveProduct({'name': 'P'});
      for (final (qty, price) in [(10000, 10000), (10000, 20000)]) {
        final id = await repo.saveDraft(
          kind: 'purchase',
          contactId: contactId,
          warehouseId: ri(warehouse, 'id'),
          date: '2025-02-01',
          lines: [
            LineInput(productId: productId, qtyMilli: qty, unitPrice: price),
          ],
        );
        await repo.postDocument(id);
      }
      // Average cost is 15,000; selling 10 costs 150,000.
      final saleId = await repo.saveDraft(
        kind: 'sale',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-02',
        lines: [
          LineInput(productId: productId, qtyMilli: 10000, unitPrice: 30000),
        ],
      );
      await repo.postDocument(saleId);
      final dash = await repo.dashboard();
      expect(dash['cogs'], 150000);
      expect(dash['stock_value'], 150000);
      expect(await repo.verifyLedger(), isTrue);
    });

    test('void reverses journals and stock, keeps original', () async {
      await setupUnprotected();
      final warehouse = (await repo.warehouses()).first;
      final contactId = await repo.saveContact({'name': 'S', 'is_supplier': 1});
      final productId = await repo.saveProduct({'name': 'P'});
      final purchaseId = await repo.saveDraft(
        kind: 'purchase',
        contactId: contactId,
        warehouseId: ri(warehouse, 'id'),
        date: '2025-02-01',
        lines: [
          LineInput(productId: productId, qtyMilli: 5000, unitPrice: 10000),
        ],
      );
      await repo.postDocument(purchaseId);
      await repo.voidDocument(purchaseId, 'test');
      final doc = await repo.document(purchaseId);
      expect(rs(doc!, 'status'), 'void');
      final dash = await repo.dashboard();
      expect(dash['stock_value'], 0);
      expect(dash['payables'], 0);
      expect(await repo.verifyLedger(), isTrue);
    });

    test('protected setup, login, recovery-key password removal', () async {
      const recovery = 'ABCD-EFGH-JKMN-PQRS-TUVW-XYZ2-3456';
      await repo.createWorkspace(
        SetupInput(
          businessName: 'Secure Co',
          fiscalStart: '2025-01-01',
          fiscalEnd: '2025-12-31',
          warehouseName: 'Main',
          cashName: 'Cash',
          adminName: 'Admin',
          username: 'admin',
          password: 'correct horse battery',
          recoveryKey: recovery,
        ),
      );
      await expectLater(
        repo.login('admin', 'wrong password'),
        throwsA(isA<HeliumException>()),
      );
      final user = await repo.login('admin', 'correct horse battery');
      expect(rs(user, 'username'), 'admin');
      // Plaintext secrets are never stored.
      final stored = (await repo.users()).first;
      expect(rs(stored, 'password_verifier'), isNot(contains('correct horse')));
      expect(rs(stored, 'password_verifier'), startsWith('\$argon2id'));
      await repo.removePassword('admin', recovery, true);
      final after = (await repo.users()).first;
      expect(rs(after, 'protection'), 'none');
      expect(rs(after, 'recovery_verifier'), isEmpty);
    });

    test('cash account opening balance posts atomically', () async {
      await setupUnprotected();
      final id = await repo.saveCashAccount(
        null,
        'Bank A',
        'bank',
        number: '0123456789',
        opening: 120000,
      );
      final acct = (await repo.cashAccounts()).firstWhere(
        (c) => ri(c, 'id') == id,
      );
      expect(ri(acct, 'balance'), 120000);
      expect(rs(acct, 'number'), '0123456789');
      expect(await repo.verifyLedger(), isTrue);
      // Duplicate names and negative openings are rejected, no effects.
      await expectLater(
        repo.saveCashAccount(null, 'Bank A', 'cash'),
        throwsA(isA<HeliumException>()),
      );
      await expectLater(
        repo.saveCashAccount(null, 'Bank B', 'bank', opening: -1),
        throwsA(isA<HeliumException>()),
      );
      // Cash accounts never keep a bank number.
      final cashId = await repo.saveCashAccount(
        null,
        'Till',
        'cash',
        number: '999',
      );
      final till = (await repo.cashAccounts()).firstWhere(
        (c) => ri(c, 'id') == cashId,
      );
      expect(rs(till, 'number'), '');
    });

    test('cheque lifecycle journals', () async {
      await setupUnprotected();
      final cash = (await repo.cashAccounts()).first;
      final contactId = await repo.saveContact({'name': 'C', 'is_customer': 1});
      final chequeId = await repo.recordCheque(
        kind: 'received',
        contactId: contactId,
        number: '123',
        amount: 50000,
        dueDate: '2025-03-01',
        date: '2025-02-01',
      );
      var dash = await repo.dashboard();
      expect(dash['receivables'], -50000);
      await repo.chequeTransition(
        chequeId,
        'clear',
        cashAccountId: ri(cash, 'id'),
      );
      dash = await repo.dashboard();
      expect(dash['cash_bank'], 50000);
      expect(await repo.verifyLedger(), isTrue);
      // Settled cheques cannot transition again.
      await expectLater(
        repo.chequeTransition(chequeId, 'bounce'),
        throwsA(isA<HeliumException>()),
      );
    });
  });
}
