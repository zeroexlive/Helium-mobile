import 'package:drift/drift.dart';

import '../core/format.dart';
import '../core/security.dart';
import 'db.dart';

class HeliumException implements Exception {
  HeliumException(this.fa, this.en);
  final String fa;
  final String en;
  String message(bool faLocale) => faLocale ? fa : en;
  @override
  String toString() => en;
}

HeliumException err(String fa, String en) => HeliumException(fa, en);

Variable v(Object? o) {
  if (o is int) return Variable<int>(o);
  if (o is String) return Variable<String>(o);
  if (o is bool) return Variable<bool>(o);
  if (o == null) return const Variable<String>(null);
  throw ArgumentError('unsupported variable $o');
}

class LineInput {
  LineInput({
    required this.productId,
    required this.qtyMilli,
    required this.unitPrice,
    this.discount = 0,
    this.taxBps = 0,
    this.sourceLineId,
  });
  int productId;
  int qtyMilli;
  int unitPrice;
  int discount;
  int taxBps;
  int? sourceLineId;

  int get gross => qtyTimesPrice(qtyMilli, unitPrice);
  int get net => gross - discount;
  int get tax => mulDivRound(net, taxBps, 10000);
  int get total => net + tax;
}

class SetupInput {
  SetupInput({
    required this.businessName,
    this.owner = '',
    this.taxId = '',
    this.phone = '',
    this.address = '',
    required this.fiscalStart,
    required this.fiscalEnd,
    this.currency = 'IRR',
    this.displayUnit = 'toman',
    required this.warehouseName,
    required this.cashName,
    required this.adminName,
    required this.username,
    this.password,
    this.recoveryKey,
    this.themeMode = 'system',
    this.language = 'fa',
    this.backupAuto = false,
  });
  final String businessName;
  final String owner;
  final String taxId;
  final String phone;
  final String address;
  final String fiscalStart;
  final String fiscalEnd;
  final String currency;
  final String displayUnit;
  final String warehouseName;
  final String cashName;
  final String adminName;
  final String username;
  final String? password;
  final String? recoveryKey;
  final String themeMode;
  final String language;
  final bool backupAuto;
}

/// All domain services. Widgets never write ledger rows directly;
/// every posted command runs in one SQLite transaction that validates,
/// records operational data, stock movements, balanced journals and
/// audit together, or rolls back entirely.
class Repo {
  Repo(this.db);
  final HeliumDb db;
  String actor = '';

  Future<List<DbRow>> q(String sql, [List<Object?> args = const []]) async {
    final rows = await db
        .customSelect(sql, variables: args.map(v).toList())
        .get();
    return rows.map((r) => r.data).toList();
  }

  Future<DbRow?> one(String sql, [List<Object?> args = const []]) async {
    final rows = await q(sql, args);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> scalar(String sql, [List<Object?> args = const []]) async {
    final r = await one(sql, args);
    if (r == null || r.values.isEmpty) return 0;
    return (r.values.first as num?)?.toInt() ?? 0;
  }

  Future<int> insert(String sql, [List<Object?> args = const []]) =>
      db.customInsert(sql, variables: args.map(v).toList());

  Future<int> update(String sql, [List<Object?> args = const []]) =>
      db.customUpdate(sql, variables: args.map(v).toList());

  Future<void> audit(
    String action,
    String entity,
    int? entityId, [
    String detail = '',
  ]) async {
    await insert(
      'INSERT INTO audit_logs(actor, action, entity, entity_id, detail) '
      'VALUES(?,?,?,?,?)',
      [actor, action, entity, entityId, detail],
    );
  }

  // ---------- startup / setup / auth ----------

  Future<bool> isConfigured() async =>
      await scalar('SELECT COUNT(*) FROM businesses') > 0;

  Future<DbRow?> business() =>
      one('SELECT * FROM businesses ORDER BY id LIMIT 1');

  Future<List<DbRow>> users() =>
      q('SELECT * FROM users WHERE active=1 ORDER BY id');

  Future<void> createWorkspace(SetupInput s) async {
    if (await isConfigured()) {
      throw err('کسب‌وکار قبلاً ایجاد شده است.', 'A workspace already exists.');
    }
    if (s.businessName.trim().isEmpty ||
        s.warehouseName.trim().isEmpty ||
        s.cashName.trim().isEmpty ||
        s.adminName.trim().isEmpty ||
        s.username.trim().isEmpty) {
      throw err('فیلدهای الزامی را کامل کنید.', 'Required fields are missing.');
    }
    if (!isValidIsoDate(s.fiscalStart) ||
        !isValidIsoDate(s.fiscalEnd) ||
        s.fiscalEnd.compareTo(s.fiscalStart) < 0) {
      throw err('دوره مالی معتبر نیست.', 'Invalid fiscal period.');
    }
    final protectedMode = s.password != null && s.password!.isNotEmpty;
    if (protectedMode &&
        (s.password!.length < 12 || s.password!.length > 128)) {
      throw err(
        'رمز عبور باید ۱۲ تا ۱۲۸ نویسه باشد.',
        'Password must be 12–128 characters.',
      );
    }
    // Hash before opening the transaction (Argon2id is CPU work).
    final pwVerifier = protectedMode ? hashSecret(s.password!) : '';
    final recVerifier = protectedMode && s.recoveryKey != null
        ? hashSecret(normalizeRecoveryKey(s.recoveryKey!))
        : '';
    await db.transaction(() async {
      if (await isConfigured()) {
        throw err(
          'کسب‌وکار قبلاً ایجاد شده است.',
          'A workspace already exists.',
        );
      }
      await insert(
        'INSERT INTO businesses(name, owner, tax_id, phone, address, '
        'currency, display_unit, fiscal_start, fiscal_end) '
        'VALUES(?,?,?,?,?,?,?,?,?)',
        [
          s.businessName.trim(),
          s.owner.trim(),
          s.taxId.trim(),
          s.phone.trim(),
          s.address.trim(),
          s.currency,
          s.displayUnit,
          s.fiscalStart,
          s.fiscalEnd,
        ],
      );
      await insert(
        'INSERT INTO fiscal_periods(start_date, end_date) VALUES(?,?)',
        [s.fiscalStart, s.fiscalEnd],
      );
      await insert('INSERT INTO warehouses(name) VALUES(?)', [
        s.warehouseName.trim(),
      ]);
      await insert('INSERT INTO cash_accounts(name, kind) VALUES(?,?)', [
        s.cashName.trim(),
        'cash',
      ]);
      await insert(
        'INSERT INTO users(username, display_name, protection, '
        'password_verifier, recovery_verifier) VALUES(?,?,?,?,?)',
        [
          s.username.trim(),
          s.adminName.trim(),
          protectedMode ? 'password' : 'none',
          pwVerifier,
          recVerifier,
        ],
      );
      await setSetting('theme_mode', s.themeMode);
      await setSetting('language', s.language);
      await setSetting('backup_auto', s.backupAuto ? '1' : '0');
      await setSetting('auth.remember_user', s.username.trim());
      actor = s.username.trim();
      await audit('setup.create', 'business', 1, s.businessName.trim());
    });
  }

  /// Returns the user row on success; throws a generic error otherwise.
  Future<DbRow> login(String username, String password) async {
    final user = await one(
      'SELECT * FROM users WHERE username=? AND active=1',
      [username.trim()],
    );
    if (user == null || rs(user, 'protection') != 'password') {
      throw err(
        'نام کاربری یا رمز عبور صحیح نیست.',
        'Incorrect username or password.',
      );
    }
    final lockedUntil = rs(user, 'locked_until');
    if (lockedUntil.isNotEmpty &&
        lockedUntil.compareTo(DateTime.now().toIso8601String()) > 0) {
      throw err(
        'تلاش‌های ناموفق زیاد است؛ کمی صبر کنید.',
        'Too many failed attempts; please wait.',
      );
    }
    if (!verifySecret(password, rs(user, 'password_verifier'))) {
      final attempts = ri(user, 'failed_attempts') + 1;
      var lock = '';
      if (attempts >= 5) {
        final secs = attempts >= 10 ? 300 : (1 << (attempts - 5)) * 15;
        lock = DateTime.now().add(Duration(seconds: secs)).toIso8601String();
      }
      await update(
        'UPDATE users SET failed_attempts=?, locked_until=? WHERE id=?',
        [attempts, lock, ri(user, 'id')],
      );
      throw err(
        'نام کاربری یا رمز عبور صحیح نیست.',
        'Incorrect username or password.',
      );
    }
    await update(
      'UPDATE users SET failed_attempts=0, locked_until=\'\' WHERE id=?',
      [ri(user, 'id')],
    );
    actor = rs(user, 'username');
    await audit('auth.login', 'user', ri(user, 'id'));
    return user;
  }

  Future<void> removePassword(
    String username,
    String secret,
    bool useRecoveryKey,
  ) async {
    final user = await one(
      'SELECT * FROM users WHERE username=? AND active=1',
      [username.trim()],
    );
    if (user == null || rs(user, 'protection') != 'password') {
      throw err('حساب محافظت‌شده‌ای یافت نشد.', 'No protected account found.');
    }
    final ok = useRecoveryKey
        ? verifySecret(
            normalizeRecoveryKey(secret),
            rs(user, 'recovery_verifier'),
          )
        : verifySecret(secret, rs(user, 'password_verifier'));
    if (!ok) {
      throw err('اطلاعات تأیید صحیح نیست.', 'Verification failed.');
    }
    await db.transaction(() async {
      await update(
        'UPDATE users SET protection=\'none\', password_verifier=\'\', '
        'recovery_verifier=\'\', failed_attempts=0, locked_until=\'\' '
        'WHERE id=?',
        [ri(user, 'id')],
      );
      actor = rs(user, 'username');
      await audit(
        'auth.remove_password',
        'user',
        ri(user, 'id'),
        useRecoveryKey ? 'recovery-key' : 'password',
      );
    });
  }

  /// Sets a password and returns the one-time recovery key to show.
  Future<String> setPassword(int userId, String password) async {
    if (password.length < 12 || password.length > 128) {
      throw err(
        'رمز عبور باید ۱۲ تا ۱۲۸ نویسه باشد.',
        'Password must be 12–128 characters.',
      );
    }
    final key = generateRecoveryKey();
    final pw = hashSecret(password);
    final rec = hashSecret(normalizeRecoveryKey(key));
    await db.transaction(() async {
      await update(
        'UPDATE users SET protection=\'password\', password_verifier=?, '
        'recovery_verifier=?, failed_attempts=0, locked_until=\'\' '
        'WHERE id=?',
        [pw, rec, userId],
      );
      await audit('auth.set_password', 'user', userId);
    });
    return key;
  }

  Future<String> changePassword(int userId, String current, String next) async {
    final user = await one('SELECT * FROM users WHERE id=?', [userId]);
    if (user == null || !verifySecret(current, rs(user, 'password_verifier'))) {
      throw err('رمز فعلی صحیح نیست.', 'Current password is incorrect.');
    }
    return setPassword(userId, next);
  }

  // ---------- settings ----------

  Future<Map<String, String>> settings() async {
    final rows = await q('SELECT key, value FROM settings');
    return {for (final r in rows) rs(r, 'key'): rs(r, 'value')};
  }

  Future<void> setSetting(String key, String value) async {
    await insert(
      'INSERT INTO settings(key, value) VALUES(?,?) '
      'ON CONFLICT(key) DO UPDATE SET value=excluded.value',
      [key, value],
    );
  }

  // ---------- master data ----------

  Future<List<DbRow>> contacts({String search = '', bool archived = false}) {
    final s = '%${normalizeForSearch(search)}%';
    return q(
      'SELECT * FROM contacts WHERE archived=? AND '
      '(name_norm LIKE ? OR phone LIKE ? OR national_id LIKE ? OR '
      'company LIKE ? OR code LIKE ?) ORDER BY name',
      [archived ? 1 : 0, s, s, s, s, s],
    );
  }

  Future<DbRow?> contact(int id) =>
      one('SELECT * FROM contacts WHERE id=?', [id]);

  Future<int> saveContact(DbRow c) async {
    final name = rs(c, 'name').trim();
    if (name.isEmpty) throw err('نام شخص الزامی است.', 'Name is required.');
    final values = [
      rs(c, 'code').trim(),
      name,
      normalizeForSearch(name),
      rs(c, 'company').trim(),
      ri(c, 'is_customer'),
      ri(c, 'is_supplier'),
      rs(c, 'phone').trim(),
      rs(c, 'national_id').trim(),
      rs(c, 'address').trim(),
      rs(c, 'notes').trim(),
      ri(c, 'credit_limit') < 0 ? 0 : ri(c, 'credit_limit'),
    ];
    if (ri(c, 'id') > 0) {
      await update(
        'UPDATE contacts SET code=?, name=?, name_norm=?, company=?, '
        'is_customer=?, is_supplier=?, phone=?, national_id=?, '
        'address=?, notes=?, credit_limit=? WHERE id=?',
        [...values, ri(c, 'id')],
      );
      await audit('contact.update', 'contact', ri(c, 'id'), name);
      return ri(c, 'id');
    }
    final id = await insert(
      'INSERT INTO contacts(code, name, name_norm, company, is_customer, '
      'is_supplier, phone, national_id, address, notes, credit_limit) '
      'VALUES(?,?,?,?,?,?,?,?,?,?,?)',
      values,
    );
    await audit('contact.create', 'contact', id, name);
    return id;
  }

  Future<void> setContactArchived(int id, bool archived) async {
    await update('UPDATE contacts SET archived=? WHERE id=?', [
      archived ? 1 : 0,
      id,
    ]);
    await audit(
      archived ? 'contact.archive' : 'contact.restore',
      'contact',
      id,
    );
  }

  Future<List<DbRow>> products({String search = '', bool archived = false}) {
    final s = '%${normalizeForSearch(search)}%';
    return q(
      'SELECT p.*, COALESCE((SELECT SUM(qty_milli) FROM stock_balances b '
      'WHERE b.product_id=p.id),0) AS stock_milli, '
      'COALESCE((SELECT SUM(value) FROM stock_balances b '
      'WHERE b.product_id=p.id),0) AS stock_value '
      'FROM products p WHERE p.archived=? AND '
      '(p.name_norm LIKE ? OR p.sku LIKE ? OR p.barcode LIKE ? OR '
      'p.category LIKE ?) ORDER BY p.name',
      [archived ? 1 : 0, s, s, s, s],
    );
  }

  Future<DbRow?> product(int id) =>
      one('SELECT * FROM products WHERE id=?', [id]);

  Future<DbRow?> productByBarcode(String code) => one(
    'SELECT * FROM products WHERE barcode=? AND archived=0',
    [code.trim()],
  );

  Future<int> saveProduct(DbRow p) async {
    final name = rs(p, 'name').trim();
    if (name.isEmpty) throw err('نام کالا الزامی است.', 'Name is required.');
    final barcode = rs(p, 'barcode').trim();
    if (barcode.isNotEmpty) {
      final clash = await one(
        'SELECT id FROM products WHERE barcode=? AND id<>?',
        [barcode, ri(p, 'id')],
      );
      if (clash != null) {
        throw err(
          'این بارکد قبلاً ثبت شده است.',
          'This barcode is already registered.',
        );
      }
    }
    final values = [
      rs(p, 'sku').trim(),
      barcode,
      name,
      normalizeForSearch(name),
      rs(p, 'category').trim(),
      rs(p, 'unit').trim().isEmpty ? 'عدد' : rs(p, 'unit').trim(),
      ri(p, 'is_service'),
      ri(p, 'purchase_price'),
      ri(p, 'sale_price'),
      ri(p, 'tax_bps'),
      ri(p, 'low_stock_milli'),
      rs(p, 'note').trim(),
    ];
    if (ri(p, 'id') > 0) {
      await update(
        'UPDATE products SET sku=?, barcode=?, name=?, name_norm=?, '
        'category=?, unit=?, is_service=?, purchase_price=?, '
        'sale_price=?, tax_bps=?, low_stock_milli=?, note=? WHERE id=?',
        [...values, ri(p, 'id')],
      );
      await audit('product.update', 'product', ri(p, 'id'), name);
      return ri(p, 'id');
    }
    final id = await insert(
      'INSERT INTO products(sku, barcode, name, name_norm, category, '
      'unit, is_service, purchase_price, sale_price, tax_bps, '
      'low_stock_milli, note) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)',
      values,
    );
    await audit('product.create', 'product', id, name);
    return id;
  }

  Future<void> setProductArchived(int id, bool archived) async {
    await update('UPDATE products SET archived=? WHERE id=?', [
      archived ? 1 : 0,
      id,
    ]);
    await audit(
      archived ? 'product.archive' : 'product.restore',
      'product',
      id,
    );
  }

  Future<List<DbRow>> warehouses({bool archived = false}) => q(
    'SELECT * FROM warehouses WHERE archived=? ORDER BY name',
    [archived ? 1 : 0],
  );

  Future<int> saveWarehouse(
    int? id,
    String name, {
    String code = '',
    bool sellable = true,
  }) async {
    if (name.trim().isEmpty) {
      throw err('نام انبار الزامی است.', 'Warehouse name is required.');
    }
    final c = code.trim();
    if (c.isNotEmpty) {
      final clash = await one(
        'SELECT id FROM warehouses WHERE code=? AND id<>?',
        [c, id ?? 0],
      );
      if (clash != null) {
        throw err(
          'این کد انبار قبلاً ثبت شده است.',
          'This warehouse code is already in use.',
        );
      }
    }
    if (id != null && id > 0) {
      await update(
        'UPDATE warehouses SET name=?, code=?, sellable=? WHERE id=?',
        [name.trim(), c, sellable ? 1 : 0, id],
      );
      await audit('warehouse.update', 'warehouse', id, name.trim());
      return id;
    }
    final newId = await insert(
      'INSERT INTO warehouses(name, code, sellable) VALUES(?,?,?)',
      [name.trim(), c, sellable ? 1 : 0],
    );
    await audit('warehouse.create', 'warehouse', newId, name.trim());
    return newId;
  }

  Future<void> setWarehouseArchived(int id, bool archived) async {
    await update('UPDATE warehouses SET archived=? WHERE id=?', [
      archived ? 1 : 0,
      id,
    ]);
    await audit(
      archived ? 'warehouse.archive' : 'warehouse.restore',
      'warehouse',
      id,
    );
  }

  Future<List<DbRow>> cashAccounts({bool archived = false}) => q(
    'SELECT c.*, COALESCE((SELECT SUM(jl.debit-jl.credit) '
    'FROM journal_lines jl JOIN accounts a ON a.id=jl.account_id '
    'WHERE jl.cash_account_id=c.id AND a.code=\'1100\'),0) AS balance '
    'FROM cash_accounts c WHERE c.archived=? ORDER BY c.name',
    [archived ? 1 : 0],
  );

  Future<DbRow?> cashAccount(int id) =>
      one('SELECT * FROM cash_accounts WHERE id=?', [id]);

  /// Creates or edits a cash/bank account. On creation a non-zero
  /// [opening] balance posts a balanced opening entry (Dr 1100 for this
  /// account, Cr 3100 capital) in the same transaction.
  Future<int> saveCashAccount(
    int? id,
    String name,
    String kind, {
    String number = '',
    int opening = 0,
  }) async {
    final n = name.trim();
    if (n.isEmpty) {
      throw err('نام صندوق/بانک الزامی است.', 'Account name is required.');
    }
    if (kind != 'cash' && kind != 'bank') {
      throw err('نوع حساب نامعتبر است.', 'Invalid account type.');
    }
    if (opening < 0) {
      throw err(
        'مانده اولیه نمی‌تواند منفی باشد.',
        'Opening balance cannot be negative.',
      );
    }
    final acctNo = kind == 'bank' ? number.trim() : '';
    final clash = await one(
      'SELECT id FROM cash_accounts WHERE name=? AND id<>?',
      [n, id ?? 0],
    );
    if (clash != null) {
      throw err(
        'حسابی با این نام وجود دارد.',
        'An account with this name already exists.',
      );
    }
    if (id != null && id > 0) {
      await update(
        'UPDATE cash_accounts SET name=?, kind=?, number=? WHERE id=?',
        [n, kind, acctNo, id],
      );
      await audit('cash.update', 'cash_account', id, n);
      return id;
    }
    return db.transaction(() async {
      final newId = await insert(
        'INSERT INTO cash_accounts(name, kind, number) VALUES(?,?,?)',
        [n, kind, acctNo],
      );
      if (opening > 0) {
        await postJournal(todayIso(), 'مانده اولیه $n', [
          ('1100', opening, 0, null, newId),
          ('3100', 0, opening, null, null),
        ]);
      }
      await audit('cash.create', 'cash_account', newId, n);
      return newId;
    });
  }

  Future<void> setCashArchived(int id, bool archived) async {
    await update('UPDATE cash_accounts SET archived=? WHERE id=?', [
      archived ? 1 : 0,
      id,
    ]);
    await audit(archived ? 'cash.archive' : 'cash.restore', 'cash_account', id);
  }

  // ---------- journal / stock primitives (transaction-local) ----------

  Future<int> _accountId(String code) async {
    final id = await scalar('SELECT id FROM accounts WHERE code=?', [code]);
    if (id == 0) throw err('حساب $code یافت نشد.', 'Account $code missing.');
    return id;
  }

  /// Post a balanced journal. Each line: (code, debit, credit,
  /// contactId, cashAccountId). Zero lines are skipped.
  Future<int> postJournal(
    String date,
    String note,
    List<(String, int, int, int?, int?)> lines, {
    int? documentId,
    int? reversalOf,
  }) async {
    var debit = 0;
    var credit = 0;
    for (final l in lines) {
      debit += l.$2;
      credit += l.$3;
    }
    if (debit != credit) {
      throw err('سند حسابداری تراز نیست.', 'Journal is not balanced.');
    }
    if (debit == 0) return 0;
    final jid = await insert(
      'INSERT INTO journal_entries(document_id, date, note, reversal_of) '
      'VALUES(?,?,?,?)',
      [documentId, date, note, reversalOf],
    );
    for (final l in lines) {
      if (l.$2 == 0 && l.$3 == 0) continue;
      await insert(
        'INSERT INTO journal_lines(journal_id, account_id, debit, credit, '
        'contact_id, cash_account_id) VALUES(?,?,?,?,?,?)',
        [jid, await _accountId(l.$1), l.$2, l.$3, l.$4, l.$5],
      );
    }
    return jid;
  }

  Future<DbRow> _balance(int productId, int warehouseId) async {
    final r = await one(
      'SELECT * FROM stock_balances WHERE product_id=? AND warehouse_id=?',
      [productId, warehouseId],
    );
    return r ?? {'qty_milli': 0, 'value': 0};
  }

  Future<void> _moveStock({
    required int productId,
    required int warehouseId,
    required String date,
    required String kind,
    required int qtyDeltaMilli,
    required int valueDelta,
    int? documentId,
  }) async {
    final bal = await _balance(productId, warehouseId);
    final newQty = ri(bal, 'qty_milli') + qtyDeltaMilli;
    final newValue = ri(bal, 'value') + valueDelta;
    if (newQty < 0) {
      final p = await product(productId);
      throw err(
        'موجودی «${p == null ? '' : rs(p, 'name')}» کافی نیست.',
        'Insufficient stock.',
      );
    }
    await insert(
      'INSERT INTO stock_movements(document_id, product_id, warehouse_id, '
      'date, kind, qty_delta_milli, value_delta) VALUES(?,?,?,?,?,?,?)',
      [
        documentId,
        productId,
        warehouseId,
        date,
        kind,
        qtyDeltaMilli,
        valueDelta,
      ],
    );
    await insert(
      'INSERT INTO stock_balances(product_id, warehouse_id, qty_milli, value) '
      'VALUES(?,?,?,?) ON CONFLICT(product_id, warehouse_id) '
      'DO UPDATE SET qty_milli=excluded.qty_milli, value=excluded.value',
      [productId, warehouseId, newQty, newQty == 0 ? 0 : newValue],
    );
  }

  /// Weighted-average cost of removing [qtyMilli] from a balance.
  int _avgCost(DbRow bal, int qtyMilli) {
    final q = ri(bal, 'qty_milli');
    final val = ri(bal, 'value');
    if (q <= 0) return 0;
    if (qtyMilli >= q) return val;
    return mulDivRound(val, qtyMilli, q);
  }

  // ---------- documents ----------

  Future<List<DbRow>> documents(String kind, {String search = ''}) {
    final s = '%${normalizeForSearch(search)}%';
    return q(
      'SELECT d.*, c.name AS contact_name, w.name AS warehouse_name '
      'FROM documents d LEFT JOIN contacts c ON c.id=d.contact_id '
      'LEFT JOIN warehouses w ON w.id=d.warehouse_id '
      'WHERE d.kind=? AND (d.number LIKE ? OR COALESCE(c.name,\'\') LIKE ?) '
      'ORDER BY d.date DESC, d.id DESC',
      [kind, s, s],
    );
  }

  Future<DbRow?> document(int id) => one(
    'SELECT d.*, c.name AS contact_name, w.name AS warehouse_name '
    'FROM documents d LEFT JOIN contacts c ON c.id=d.contact_id '
    'LEFT JOIN warehouses w ON w.id=d.warehouse_id WHERE d.id=?',
    [id],
  );

  Future<List<DbRow>> documentLines(int documentId) => q(
    'SELECT l.*, p.name AS product_name, p.unit AS product_unit, '
    'p.is_service AS is_service FROM document_lines l '
    'JOIN products p ON p.id=l.product_id WHERE l.document_id=? '
    'ORDER BY l.id',
    [documentId],
  );

  Future<String> _nextNumber(String kind) async {
    await insert(
      'INSERT OR IGNORE INTO document_sequences(kind, next_number) '
      'VALUES(?,101)',
      [kind],
    );
    final n = await scalar(
      'SELECT next_number FROM document_sequences WHERE kind=?',
      [kind],
    );
    await update('UPDATE document_sequences SET next_number=? WHERE kind=?', [
      n + 1,
      kind,
    ]);
    return '$n';
  }

  /// Create or update a draft. Drafts have no stock/journal effects.
  Future<int> saveDraft({
    int? id,
    required String kind,
    int? contactId,
    int? warehouseId,
    required String date,
    String dueDate = '',
    required List<LineInput> lines,
    int? sourceDocumentId,
    String reason = '',
    String note = '',
  }) async {
    if (lines.isEmpty) {
      throw err('حداقل یک ردیف لازم است.', 'At least one line is required.');
    }
    if (!isValidIsoDate(date)) {
      throw err('تاریخ معتبر نیست.', 'Invalid date.');
    }
    for (final l in lines) {
      if (l.qtyMilli <= 0 ||
          l.unitPrice < 0 ||
          l.discount < 0 ||
          l.discount > l.gross) {
        throw err('ردیف سند معتبر نیست.', 'Invalid document line.');
      }
    }
    final subtotal = lines.fold(0, (a, l) => a + l.gross);
    final discount = lines.fold(0, (a, l) => a + l.discount);
    final tax = lines.fold(0, (a, l) => a + l.tax);
    final total = lines.fold(0, (a, l) => a + l.total);
    return db.transaction(() async {
      int docId;
      if (id != null && id > 0) {
        final existing = await document(id);
        if (existing == null || rs(existing, 'status') != 'draft') {
          throw err(
            'فقط پیش‌نویس قابل ویرایش است.',
            'Only drafts can be edited.',
          );
        }
        docId = id;
        await update(
          'UPDATE documents SET contact_id=?, warehouse_id=?, date=?, '
          'due_date=?, subtotal=?, discount=?, tax=?, total=?, '
          'source_document_id=?, reason=?, note=?, revision=revision+1 '
          'WHERE id=?',
          [
            contactId,
            warehouseId,
            date,
            dueDate,
            subtotal,
            discount,
            tax,
            total,
            sourceDocumentId,
            reason,
            note,
            docId,
          ],
        );
        await update('DELETE FROM document_lines WHERE document_id=?', [docId]);
      } else {
        final number = await _nextNumber(kind);
        docId = await insert(
          'INSERT INTO documents(kind, number, status, contact_id, '
          'warehouse_id, date, due_date, subtotal, discount, tax, total, '
          'source_document_id, reason, note) '
          'VALUES(?,?,\'draft\',?,?,?,?,?,?,?,?,?,?,?)',
          [
            kind,
            number,
            contactId,
            warehouseId,
            date,
            dueDate,
            subtotal,
            discount,
            tax,
            total,
            sourceDocumentId,
            reason,
            note,
          ],
        );
      }
      for (final l in lines) {
        await insert(
          'INSERT INTO document_lines(document_id, product_id, qty_milli, '
          'unit_price, discount, tax_bps, line_total, source_line_id) '
          'VALUES(?,?,?,?,?,?,?,?)',
          [
            docId,
            l.productId,
            l.qtyMilli,
            l.unitPrice,
            l.discount,
            l.taxBps,
            l.total,
            l.sourceLineId,
          ],
        );
      }
      await audit('document.draft', 'document', docId, kind);
      return docId;
    });
  }

  /// Post a draft: stock movements + balanced journals + audit,
  /// atomically. Idempotent: posting an already-posted document is a
  /// no-op error the caller can surface.
  Future<void> postDocument(int id) async {
    await db.transaction(() async {
      final doc = await document(id);
      if (doc == null) throw err('سند یافت نشد.', 'Document not found.');
      if (rs(doc, 'status') != 'draft') {
        throw err(
          'این سند قبلاً ثبت شده است.',
          'This document is already posted.',
        );
      }
      final kind = rs(doc, 'kind');
      if (kind == 'quote') {
        throw err(
          'پیش‌فاکتور قابل ثبت قطعی نیست؛ آن را به فاکتور تبدیل کنید.',
          'Quotes cannot be posted; convert to an invoice first.',
        );
      }
      final contactId = doc['contact_id'] as int?;
      final warehouseId = doc['warehouse_id'] as int?;
      if (contactId == null) {
        throw err('شخص سند را انتخاب کنید.', 'Select a contact.');
      }
      if (warehouseId == null) {
        throw err('انبار سند را انتخاب کنید.', 'Select a warehouse.');
      }
      final date = rs(doc, 'date');
      final lines = await documentLines(id);
      final net = ri(doc, 'subtotal') - ri(doc, 'discount');
      final tax = ri(doc, 'tax');
      final total = ri(doc, 'total');
      var cogsTotal = 0;

      if (kind == 'sale') {
        final wh = await one('SELECT sellable FROM warehouses WHERE id=?', [
          warehouseId,
        ]);
        if (wh != null &&
            ri(wh, 'sellable') == 0 &&
            lines.any((l) => ri(l, 'is_service') == 0)) {
          throw err(
            'از انبار غیرقابل فروش نمی‌توان فروش ثبت کرد.',
            'Sales cannot be posted from a non-sellable warehouse.',
          );
        }
        for (final l in lines) {
          if (ri(l, 'is_service') != 0) continue;
          final bal = await _balance(ri(l, 'product_id'), warehouseId);
          if (ri(bal, 'qty_milli') < ri(l, 'qty_milli')) {
            throw err(
              'موجودی «${rs(l, 'product_name')}» کافی نیست.',
              'Insufficient stock for ${rs(l, 'product_name')}.',
            );
          }
          final cost = _avgCost(bal, ri(l, 'qty_milli'));
          cogsTotal += cost;
          await update('UPDATE document_lines SET cost_total=? WHERE id=?', [
            cost,
            ri(l, 'id'),
          ]);
          await _moveStock(
            productId: ri(l, 'product_id'),
            warehouseId: warehouseId,
            date: date,
            kind: 'sale',
            qtyDeltaMilli: -ri(l, 'qty_milli'),
            valueDelta: -cost,
            documentId: id,
          );
        }
        await postJournal(date, 'فروش ${rs(doc, 'number')}', [
          ('1300', total, 0, contactId, null),
          ('4100', 0, net, null, null),
          ('2300', 0, tax, null, null),
          ('5100', cogsTotal, 0, null, null),
          ('1400', 0, cogsTotal, null, null),
        ], documentId: id);
      } else if (kind == 'purchase') {
        var inventoryValue = 0;
        var serviceValue = 0;
        for (final l in lines) {
          final lineNet =
              qtyTimesPrice(ri(l, 'qty_milli'), ri(l, 'unit_price')) -
              ri(l, 'discount');
          if (ri(l, 'is_service') != 0) {
            serviceValue += lineNet;
            continue;
          }
          inventoryValue += lineNet;
          await update('UPDATE document_lines SET cost_total=? WHERE id=?', [
            lineNet,
            ri(l, 'id'),
          ]);
          await _moveStock(
            productId: ri(l, 'product_id'),
            warehouseId: warehouseId,
            date: date,
            kind: 'purchase',
            qtyDeltaMilli: ri(l, 'qty_milli'),
            valueDelta: lineNet,
            documentId: id,
          );
        }
        await postJournal(date, 'خرید ${rs(doc, 'number')}', [
          ('1400', inventoryValue, 0, null, null),
          ('5200', serviceValue, 0, null, null),
          ('1500', tax, 0, null, null),
          ('2100', 0, total, contactId, null),
        ], documentId: id);
      } else if (kind == 'sale_return' || kind == 'purchase_return') {
        final sourceId = doc['source_document_id'] as int?;
        if (sourceId == null) {
          throw err(
            'فاکتور مرجع مرجوعی را انتخاب کنید.',
            'Select the original invoice.',
          );
        }
        final source = await document(sourceId);
        final wantKind = kind == 'sale_return' ? 'sale' : 'purchase';
        if (source == null ||
            rs(source, 'kind') != wantKind ||
            rs(source, 'status') != 'posted') {
          throw err('فاکتور مرجع معتبر نیست.', 'Invalid original invoice.');
        }
        var stockValue = 0;
        var serviceValue = 0;
        for (final l in lines) {
          final sourceLineId = l['source_line_id'] as int?;
          if (sourceLineId == null) {
            throw err(
              'ردیف مرجع مرجوعی مشخص نیست.',
              'Return line has no original line.',
            );
          }
          final orig = await one('SELECT * FROM document_lines WHERE id=?', [
            sourceLineId,
          ]);
          if (orig == null || ri(orig, 'document_id') != sourceId) {
            throw err('ردیف مرجع معتبر نیست.', 'Invalid original line.');
          }
          final already = await scalar(
            'SELECT COALESCE(SUM(l.qty_milli),0) FROM document_lines l '
            'JOIN documents d ON d.id=l.document_id '
            'WHERE l.source_line_id=? AND d.status=\'posted\' AND d.id<>?',
            [sourceLineId, id],
          );
          if (already + ri(l, 'qty_milli') > ri(orig, 'qty_milli')) {
            throw err(
              'مقدار مرجوعی بیش از مقدار فاکتور است.',
              'Return quantity exceeds the original invoice.',
            );
          }
          final lineNet =
              qtyTimesPrice(ri(l, 'qty_milli'), ri(l, 'unit_price')) -
              ri(l, 'discount');
          if (ri(l, 'is_service') != 0) {
            serviceValue += lineNet;
            continue;
          }
          // Original cost, proportional to returned quantity.
          final cost = mulDivRound(
            ri(orig, 'cost_total'),
            ri(l, 'qty_milli'),
            ri(orig, 'qty_milli'),
          );
          stockValue += cost;
          cogsTotal += cost;
          await update('UPDATE document_lines SET cost_total=? WHERE id=?', [
            cost,
            ri(l, 'id'),
          ]);
          if (kind == 'sale_return') {
            await _moveStock(
              productId: ri(l, 'product_id'),
              warehouseId: warehouseId,
              date: date,
              kind: 'sale_return',
              qtyDeltaMilli: ri(l, 'qty_milli'),
              valueDelta: cost,
              documentId: id,
            );
          } else {
            final bal = await _balance(ri(l, 'product_id'), warehouseId);
            if (ri(bal, 'qty_milli') < ri(l, 'qty_milli')) {
              throw err(
                'موجودی برای برگشت خرید کافی نیست.',
                'Insufficient stock for purchase return.',
              );
            }
            final outValue = ri(l, 'qty_milli') >= ri(bal, 'qty_milli')
                ? ri(bal, 'value')
                : cost;
            await _moveStock(
              productId: ri(l, 'product_id'),
              warehouseId: warehouseId,
              date: date,
              kind: 'purchase_return',
              qtyDeltaMilli: -ri(l, 'qty_milli'),
              valueDelta: -outValue,
              documentId: id,
            );
            // Journal uses the value actually removed from inventory;
            // any difference vs original cost is a valuation adjustment.
            stockValue = stockValue - cost + outValue;
          }
        }
        if (kind == 'sale_return') {
          await postJournal(date, 'برگشت از فروش ${rs(doc, 'number')}', [
            ('4110', net, 0, null, null),
            ('2300', tax, 0, null, null),
            ('1300', 0, total, contactId, null),
            ('1400', stockValue, 0, null, null),
            ('5100', 0, stockValue, null, null),
          ], documentId: id);
        } else {
          // Difference between payable reduction and inventory/tax
          // removed is booked to valuation adjustment (5300) so the
          // journal always balances exactly.
          final removed = stockValue + serviceValue + tax;
          final diff = total - removed;
          await postJournal(date, 'برگشت خرید ${rs(doc, 'number')}', [
            ('2100', total, 0, contactId, null),
            ('1400', 0, stockValue, null, null),
            ('5200', 0, serviceValue, null, null),
            ('1500', 0, tax, null, null),
            if (diff > 0) ('5300', 0, diff, null, null),
            if (diff < 0) ('5300', -diff, 0, null, null),
          ], documentId: id);
        }
      } else {
        throw err('نوع سند ناشناخته است.', 'Unknown document kind.');
      }

      await update(
        'UPDATE documents SET status=\'posted\', cogs_total=?, '
        'posted_at=datetime(\'now\') WHERE id=?',
        [cogsTotal, id],
      );
      await audit('document.post', 'document', id, kind);
    });
  }

  Future<void> deleteDraft(int id) async {
    await db.transaction(() async {
      final doc = await document(id);
      if (doc == null || rs(doc, 'status') != 'draft') {
        throw err('فقط پیش‌نویس قابل حذف است.', 'Only drafts can be deleted.');
      }
      await update('DELETE FROM document_lines WHERE document_id=?', [id]);
      await update('DELETE FROM documents WHERE id=?', [id]);
      await audit('document.delete_draft', 'document', id);
    });
  }

  /// Void a posted document by reversing its journals and stock
  /// movements. Posted data is never deleted.
  Future<void> voidDocument(int id, String reason) async {
    await db.transaction(() async {
      final doc = await document(id);
      if (doc == null || rs(doc, 'status') != 'posted') {
        throw err(
          'فقط سند ثبت‌شده قابل ابطال است.',
          'Only posted documents can be voided.',
        );
      }
      final returns = await scalar(
        'SELECT COUNT(*) FROM documents WHERE source_document_id=? '
        'AND status=\'posted\'',
        [id],
      );
      if (returns > 0) {
        throw err(
          'برای این سند مرجوعی ثبت شده است.',
          'Returns exist for this document.',
        );
      }
      final linkedPayments = await scalar(
        'SELECT COUNT(*) FROM payments WHERE document_id=?',
        [id],
      );
      if (linkedPayments > 0) {
        throw err(
          'برای این سند دریافت/پرداخت ثبت شده است.',
          'Payments are linked to this document.',
        );
      }
      final moves = await q(
        'SELECT * FROM stock_movements WHERE document_id=? ORDER BY id',
        [id],
      );
      for (final m in moves.reversed) {
        await _moveStock(
          productId: ri(m, 'product_id'),
          warehouseId: ri(m, 'warehouse_id'),
          date: todayIso(),
          kind: 'void',
          qtyDeltaMilli: -ri(m, 'qty_delta_milli'),
          valueDelta: -ri(m, 'value_delta'),
          documentId: id,
        );
      }
      final journals = await q(
        'SELECT * FROM journal_entries WHERE document_id=? '
        'AND reversal_of IS NULL ORDER BY id',
        [id],
      );
      for (final j in journals) {
        final lines = await q(
          'SELECT a.code AS code, jl.debit, jl.credit, jl.contact_id, '
          'jl.cash_account_id FROM journal_lines jl '
          'JOIN accounts a ON a.id=jl.account_id WHERE jl.journal_id=?',
          [ri(j, 'id')],
        );
        await postJournal(
          todayIso(),
          'ابطال سند ${rs(doc, 'number')}',
          lines
              .map(
                (l) => (
                  rs(l, 'code'),
                  ri(l, 'credit'),
                  ri(l, 'debit'),
                  l['contact_id'] as int?,
                  l['cash_account_id'] as int?,
                ),
              )
              .toList(),
          documentId: id,
          reversalOf: ri(j, 'id'),
        );
      }
      await update(
        'UPDATE documents SET status=\'void\', reason=? WHERE id=?',
        [reason, id],
      );
      await audit('document.void', 'document', id, reason);
    });
  }

  /// Duplicate into a fresh draft (quotes convert to sale drafts).
  Future<int> duplicateDocument(int id, {String? asKind}) async {
    final doc = await document(id);
    if (doc == null) throw err('سند یافت نشد.', 'Document not found.');
    final lines = await documentLines(id);
    return saveDraft(
      kind: asKind ?? rs(doc, 'kind'),
      contactId: doc['contact_id'] as int?,
      warehouseId: doc['warehouse_id'] as int?,
      date: todayIso(),
      lines: lines
          .map(
            (l) => LineInput(
              productId: ri(l, 'product_id'),
              qtyMilli: ri(l, 'qty_milli'),
              unitPrice: ri(l, 'unit_price'),
              discount: ri(l, 'discount'),
              taxBps: ri(l, 'tax_bps'),
            ),
          )
          .toList(),
      note: rs(doc, 'note'),
    );
  }

  /// Eligible original lines for a return, with remaining quantity.
  Future<List<DbRow>> returnableLines(int sourceDocumentId) => q(
    'SELECT l.*, p.name AS product_name, p.unit AS product_unit, '
    'l.qty_milli - COALESCE((SELECT SUM(rl.qty_milli) '
    'FROM document_lines rl JOIN documents rd ON rd.id=rl.document_id '
    'WHERE rl.source_line_id=l.id AND rd.status=\'posted\'),0) '
    'AS remaining_milli '
    'FROM document_lines l JOIN products p ON p.id=l.product_id '
    'WHERE l.document_id=? ORDER BY l.id',
    [sourceDocumentId],
  );

  // ---------- treasury ----------

  Future<List<DbRow>> payments({String kind = ''}) => q(
    'SELECT p.*, c.name AS contact_name, ca.name AS cash_name, '
    'cb.name AS to_cash_name FROM payments p '
    'LEFT JOIN contacts c ON c.id=p.contact_id '
    'LEFT JOIN cash_accounts ca ON ca.id=p.cash_account_id '
    'LEFT JOIN cash_accounts cb ON cb.id=p.to_cash_account_id '
    'WHERE (?=\'\' OR p.kind=?) ORDER BY p.date DESC, p.id DESC',
    [kind, kind],
  );

  /// kind: receipt | payment | transfer | expense | income
  Future<int> recordPayment({
    required String kind,
    required int amount,
    required String date,
    int? contactId,
    int? cashAccountId,
    int? toCashAccountId,
    int? documentId,
    String reference = '',
    String category = '',
  }) async {
    if (amount <= 0) {
      throw err('مبلغ باید مثبت باشد.', 'Amount must be positive.');
    }
    if (!isValidIsoDate(date)) throw err('تاریخ معتبر نیست.', 'Invalid date.');
    return db.transaction(() async {
      final List<(String, int, int, int?, int?)> lines;
      switch (kind) {
        case 'receipt':
          if (contactId == null || cashAccountId == null) {
            throw err(
              'شخص و صندوق را انتخاب کنید.',
              'Select contact and cash account.',
            );
          }
          lines = [
            ('1100', amount, 0, null, cashAccountId),
            ('1300', 0, amount, contactId, null),
          ];
        case 'payment':
          if (contactId == null || cashAccountId == null) {
            throw err(
              'شخص و صندوق را انتخاب کنید.',
              'Select contact and cash account.',
            );
          }
          lines = [
            ('2100', amount, 0, contactId, null),
            ('1100', 0, amount, null, cashAccountId),
          ];
        case 'transfer':
          if (cashAccountId == null ||
              toCashAccountId == null ||
              cashAccountId == toCashAccountId) {
            throw err(
              'صندوق مبدأ و مقصد باید متفاوت باشند.',
              'Source and destination must differ.',
            );
          }
          lines = [
            ('1100', amount, 0, null, toCashAccountId),
            ('1100', 0, amount, null, cashAccountId),
          ];
        case 'expense':
          if (cashAccountId == null) {
            throw err('صندوق را انتخاب کنید.', 'Select a cash account.');
          }
          lines = [
            ('5200', amount, 0, null, null),
            ('1100', 0, amount, null, cashAccountId),
          ];
        case 'income':
          if (cashAccountId == null) {
            throw err('صندوق را انتخاب کنید.', 'Select a cash account.');
          }
          lines = [
            ('1100', amount, 0, null, cashAccountId),
            ('4200', 0, amount, null, null),
          ];
        default:
          throw err('نوع عملیات ناشناخته است.', 'Unknown payment kind.');
      }
      final jid = await postJournal(
        date,
        category.isEmpty ? kind : category,
        lines,
        documentId: documentId,
      );
      final id = await insert(
        'INSERT INTO payments(kind, document_id, contact_id, '
        'cash_account_id, to_cash_account_id, amount, date, reference, '
        'category, journal_id) VALUES(?,?,?,?,?,?,?,?,?,?)',
        [
          kind,
          documentId,
          contactId,
          cashAccountId,
          toCashAccountId,
          amount,
          date,
          reference,
          category,
          jid == 0 ? null : jid,
        ],
      );
      await audit('payment.$kind', 'payment', id, '$amount');
      return id;
    });
  }

  Future<void> deletePayment(int id) async {
    await db.transaction(() async {
      final p = await one('SELECT * FROM payments WHERE id=?', [id]);
      if (p == null) throw err('عملیات یافت نشد.', 'Payment not found.');
      final jid = p['journal_id'] as int?;
      if (jid != null) {
        final lines = await q(
          'SELECT a.code AS code, jl.debit, jl.credit, jl.contact_id, '
          'jl.cash_account_id FROM journal_lines jl '
          'JOIN accounts a ON a.id=jl.account_id WHERE jl.journal_id=?',
          [jid],
        );
        await postJournal(
          todayIso(),
          'حذف عملیات خزانه',
          lines
              .map(
                (l) => (
                  rs(l, 'code'),
                  ri(l, 'credit'),
                  ri(l, 'debit'),
                  l['contact_id'] as int?,
                  l['cash_account_id'] as int?,
                ),
              )
              .toList(),
          reversalOf: jid,
        );
      }
      await update('DELETE FROM payments WHERE id=?', [id]);
      await audit('payment.delete', 'payment', id);
    });
  }

  // ---------- cheques ----------

  Future<List<DbRow>> cheques() => q(
    'SELECT ch.*, c.name AS contact_name, ca.name AS cash_name '
    'FROM cheques ch LEFT JOIN contacts c ON c.id=ch.contact_id '
    'LEFT JOIN cash_accounts ca ON ca.id=ch.cash_account_id '
    'ORDER BY ch.due_date, ch.id DESC',
  );

  /// kind: received | issued. Creates the receivable/payable journal.
  Future<int> recordCheque({
    required String kind,
    required int contactId,
    required String number,
    String bank = '',
    required int amount,
    required String dueDate,
    required String date,
  }) async {
    if (amount <= 0 || number.trim().isEmpty || !isValidIsoDate(dueDate)) {
      throw err('اطلاعات چک کامل نیست.', 'Cheque details are incomplete.');
    }
    return db.transaction(() async {
      final lines = kind == 'received'
          ? <(String, int, int, int?, int?)>[
              ('1200', amount, 0, contactId, null),
              ('1300', 0, amount, contactId, null),
            ]
          : <(String, int, int, int?, int?)>[
              ('2100', amount, 0, contactId, null),
              ('2200', 0, amount, contactId, null),
            ];
      final jid = await postJournal(date, 'چک $number', lines);
      final id = await insert(
        'INSERT INTO cheques(kind, contact_id, number, bank, amount, '
        'due_date, status, journal_id) VALUES(?,?,?,?,?,?,\'pending\',?)',
        [kind, contactId, number.trim(), bank.trim(), amount, dueDate, jid],
      );
      await audit('cheque.create', 'cheque', id, number.trim());
      return id;
    });
  }

  /// transition: clear | bounce | cancel. Explicit state machine;
  /// status is never free-form edited.
  Future<void> chequeTransition(
    int id,
    String transition, {
    int? cashAccountId,
  }) async {
    await db.transaction(() async {
      final ch = await one('SELECT * FROM cheques WHERE id=?', [id]);
      if (ch == null) throw err('چک یافت نشد.', 'Cheque not found.');
      if (rs(ch, 'status') != 'pending') {
        throw err(
          'این چک قبلاً تعیین تکلیف شده است.',
          'This cheque is already settled.',
        );
      }
      final amount = ri(ch, 'amount');
      final contactId = ch['contact_id'] as int?;
      final received = rs(ch, 'kind') == 'received';
      final date = todayIso();
      String newStatus;
      List<(String, int, int, int?, int?)> lines;
      if (transition == 'clear') {
        if (cashAccountId == null) {
          throw err(
            'صندوق/بانک مقصد را انتخاب کنید.',
            'Select the cash/bank account.',
          );
        }
        newStatus = 'cleared';
        lines = received
            ? [
                ('1100', amount, 0, null, cashAccountId),
                ('1200', 0, amount, contactId, null),
              ]
            : [
                ('2200', amount, 0, contactId, null),
                ('1100', 0, amount, null, cashAccountId),
              ];
      } else if (transition == 'bounce' || transition == 'cancel') {
        newStatus = transition == 'bounce' ? 'bounced' : 'cancelled';
        lines = received
            ? [
                ('1300', amount, 0, contactId, null),
                ('1200', 0, amount, contactId, null),
              ]
            : [
                ('2200', amount, 0, contactId, null),
                ('2100', 0, amount, contactId, null),
              ];
      } else {
        throw err('گذار نامعتبر است.', 'Invalid transition.');
      }
      await postJournal(date, 'چک ${rs(ch, 'number')} $transition', lines);
      await update(
        'UPDATE cheques SET status=?, cash_account_id=? WHERE id=?',
        [newStatus, cashAccountId, id],
      );
      await audit('cheque.$transition', 'cheque', id);
    });
  }

  // ---------- inventory operations ----------

  Future<List<DbRow>> inventory() => q(
    'SELECT b.*, p.name AS product_name, p.unit AS product_unit, '
    'p.low_stock_milli, w.name AS warehouse_name '
    'FROM stock_balances b JOIN products p ON p.id=b.product_id '
    'JOIN warehouses w ON w.id=b.warehouse_id '
    'WHERE p.is_service=0 ORDER BY p.name, w.name',
  );

  Future<List<DbRow>> kardex(int productId) => q(
    'SELECT m.*, w.name AS warehouse_name FROM stock_movements m '
    'JOIN warehouses w ON w.id=m.warehouse_id WHERE m.product_id=? '
    'ORDER BY m.date, m.id',
    [productId],
  );

  /// kind: receipt (in at unit cost, vs 5300), issue (out at average
  /// cost, vs 5300), opening (in at unit cost, vs 3100 capital).
  Future<void> stockAdjust({
    required String kind,
    required int productId,
    required int warehouseId,
    required int qtyMilli,
    int unitCost = 0,
    required String date,
    String note = '',
  }) async {
    if (qtyMilli <= 0) {
      throw err('مقدار باید مثبت باشد.', 'Quantity must be positive.');
    }
    await db.transaction(() async {
      if (kind == 'issue') {
        final bal = await _balance(productId, warehouseId);
        if (ri(bal, 'qty_milli') < qtyMilli) {
          throw err('موجودی کافی نیست.', 'Insufficient stock.');
        }
        final cost = _avgCost(bal, qtyMilli);
        await _moveStock(
          productId: productId,
          warehouseId: warehouseId,
          date: date,
          kind: 'adjust_issue',
          qtyDeltaMilli: -qtyMilli,
          valueDelta: -cost,
        );
        await postJournal(date, note.isEmpty ? 'حواله انبار' : note, [
          ('5300', cost, 0, null, null),
          ('1400', 0, cost, null, null),
        ]);
      } else {
        final value = qtyTimesPrice(qtyMilli, unitCost);
        await _moveStock(
          productId: productId,
          warehouseId: warehouseId,
          date: date,
          kind: kind == 'opening' ? 'opening' : 'adjust_receipt',
          qtyDeltaMilli: qtyMilli,
          valueDelta: value,
        );
        await postJournal(date, note.isEmpty ? 'رسید انبار' : note, [
          ('1400', value, 0, null, null),
          (kind == 'opening' ? '3100' : '5300', 0, value, null, null),
        ]);
      }
      await audit('stock.$kind', 'product', productId, '$qtyMilli');
    });
  }

  /// Products (not services) with their system quantity in a warehouse,
  /// for a physical count session.
  Future<List<DbRow>> countSheet(int warehouseId) => q(
    'SELECT p.id, p.name, p.unit, p.sku, p.barcode, p.purchase_price, '
    'COALESCE(b.qty_milli,0) AS qty_milli, COALESCE(b.value,0) AS value '
    'FROM products p LEFT JOIN stock_balances b '
    'ON b.product_id=p.id AND b.warehouse_id=? '
    'WHERE p.is_service=0 AND p.archived=0 ORDER BY p.name',
    [warehouseId],
  );

  /// Posts a physical count: for every counted product whose counted
  /// quantity differs from the system quantity, an adjustment receipt
  /// (surplus, valued at current average cost or purchase price) or
  /// issue (shortage, at average cost) is posted. All adjustments run
  /// in one transaction; returns the number of adjusted products.
  Future<int> postStockCount({
    required int warehouseId,
    required String date,
    required Map<int, int> countedMilli,
  }) async {
    var adjusted = 0;
    await db.transaction(() async {
      for (final e in countedMilli.entries) {
        if (e.value < 0) {
          throw err('مقدار شمارش منفی است.', 'Counted quantity is negative.');
        }
        final bal = await _balance(e.key, warehouseId);
        final system = ri(bal, 'qty_milli');
        final diff = e.value - system;
        if (diff == 0) continue;
        if (diff > 0) {
          var unitCost = 0;
          if (system > 0) {
            unitCost = mulDivRound(ri(bal, 'value'), 1000, system);
          } else {
            final p = await product(e.key);
            unitCost = p == null ? 0 : ri(p, 'purchase_price');
          }
          await stockAdjust(
            kind: 'receipt',
            productId: e.key,
            warehouseId: warehouseId,
            qtyMilli: diff,
            unitCost: unitCost,
            date: date,
            note: 'اضافی انبارگردانی',
          );
        } else {
          await stockAdjust(
            kind: 'issue',
            productId: e.key,
            warehouseId: warehouseId,
            qtyMilli: -diff,
            date: date,
            note: 'کسری انبارگردانی',
          );
        }
        adjusted++;
      }
      await audit('stock.count', 'warehouse', warehouseId, '$adjusted');
    });
    return adjusted;
  }

  Future<void> stockTransfer({
    required int productId,
    required int fromWarehouseId,
    required int toWarehouseId,
    required int qtyMilli,
    required String date,
  }) async {
    if (fromWarehouseId == toWarehouseId) {
      throw err(
        'انبار مبدأ و مقصد باید متفاوت باشند.',
        'Source and destination warehouses must differ.',
      );
    }
    if (qtyMilli <= 0) {
      throw err('مقدار باید مثبت باشد.', 'Quantity must be positive.');
    }
    await db.transaction(() async {
      final bal = await _balance(productId, fromWarehouseId);
      if (ri(bal, 'qty_milli') < qtyMilli) {
        throw err('موجودی کافی نیست.', 'Insufficient stock.');
      }
      final value = _avgCost(bal, qtyMilli);
      await _moveStock(
        productId: productId,
        warehouseId: fromWarehouseId,
        date: date,
        kind: 'transfer_out',
        qtyDeltaMilli: -qtyMilli,
        valueDelta: -value,
      );
      await _moveStock(
        productId: productId,
        warehouseId: toWarehouseId,
        date: date,
        kind: 'transfer_in',
        qtyDeltaMilli: qtyMilli,
        valueDelta: value,
      );
      await audit('stock.transfer', 'product', productId, '$qtyMilli');
    });
  }

  // ---------- accounting ----------

  Future<List<DbRow>> accounts() => q('SELECT * FROM accounts ORDER BY code');

  Future<List<DbRow>> journals() => q(
    'SELECT j.*, COALESCE((SELECT SUM(debit) FROM journal_lines '
    'WHERE journal_id=j.id),0) AS total FROM journal_entries j '
    'ORDER BY j.date DESC, j.id DESC LIMIT 500',
  );

  Future<List<DbRow>> journalLines(int journalId) => q(
    'SELECT jl.*, a.code AS account_code, a.name AS account_name, '
    'c.name AS contact_name, ca.name AS cash_name '
    'FROM journal_lines jl JOIN accounts a ON a.id=jl.account_id '
    'LEFT JOIN contacts c ON c.id=jl.contact_id '
    'LEFT JOIN cash_accounts ca ON ca.id=jl.cash_account_id '
    'WHERE jl.journal_id=? ORDER BY jl.id',
    [journalId],
  );

  Future<int> manualJournal({
    required String date,
    required String note,
    required List<(String, int, int)> lines,
  }) async {
    if (lines.length < 2) {
      throw err(
        'سند دستی حداقل دو ردیف می‌خواهد.',
        'A manual journal needs at least two lines.',
      );
    }
    return db.transaction(() async {
      final id = await postJournal(
        date,
        note,
        lines.map((l) => (l.$1, l.$2, l.$3, null, null)).toList(),
      );
      if (id == 0) throw err('مبلغ سند صفر است.', 'Journal total is zero.');
      await audit('journal.manual', 'journal', id, note);
      return id;
    });
  }

  // ---------- reports (all computed from the database) ----------

  Future<int> _accountNet(String code) => scalar(
    'SELECT COALESCE(SUM(jl.debit-jl.credit),0) FROM journal_lines jl '
    'JOIN accounts a ON a.id=jl.account_id WHERE a.code=?',
    [code],
  );

  Future<Map<String, int>> dashboard() async {
    final revenue = -(await _accountNet('4100')) - (await _accountNet('4110'));
    final cogs = await _accountNet('5100');
    final purchases = await scalar(
      "SELECT COALESCE(SUM(total),0) FROM documents "
      "WHERE kind='purchase' AND status='posted'",
    );
    final ar = await _accountNet('1300');
    final ap = -(await _accountNet('2100'));
    final cash = await _accountNet('1100');
    final stockValue = await scalar(
      'SELECT COALESCE(SUM(value),0) FROM stock_balances',
    );
    final lowStock = await scalar(
      'SELECT COUNT(*) FROM products p WHERE p.archived=0 '
      'AND p.is_service=0 AND p.low_stock_milli>0 AND '
      'COALESCE((SELECT SUM(qty_milli) FROM stock_balances b '
      'WHERE b.product_id=p.id),0) <= p.low_stock_milli',
    );
    final pendingCheques = await scalar(
      "SELECT COUNT(*) FROM cheques WHERE status='pending'",
    );
    return {
      'net_sales': revenue,
      'purchases': purchases,
      'gross_profit': revenue - cogs,
      'cogs': cogs,
      'receivables': ar,
      'payables': ap,
      'cash_bank': cash,
      'stock_value': stockValue,
      'low_stock': lowStock,
      'pending_cheques': pendingCheques,
    };
  }

  Future<List<DbRow>> trialBalance() => q(
    'SELECT a.code, a.name, a.grp, '
    'COALESCE(SUM(jl.debit),0) AS debit, '
    'COALESCE(SUM(jl.credit),0) AS credit '
    'FROM accounts a LEFT JOIN journal_lines jl ON jl.account_id=a.id '
    'GROUP BY a.id ORDER BY a.code',
  );

  Future<List<DbRow>> contactBalances() => q(
    'SELECT c.id, c.name, '
    'COALESCE(SUM(CASE WHEN a.code=\'1300\' '
    'THEN jl.debit-jl.credit ELSE 0 END),0) AS receivable, '
    'COALESCE(SUM(CASE WHEN a.code=\'2100\' '
    'THEN jl.credit-jl.debit ELSE 0 END),0) AS payable '
    'FROM contacts c '
    'LEFT JOIN journal_lines jl ON jl.contact_id=c.id '
    'LEFT JOIN accounts a ON a.id=jl.account_id '
    'GROUP BY c.id ORDER BY c.name',
  );

  Future<List<DbRow>> documentSummary() => q(
    'SELECT kind, COUNT(*) AS cnt, COALESCE(SUM(total),0) AS total, '
    'COALESCE(SUM(cogs_total),0) AS cogs FROM documents '
    'WHERE status=\'posted\' GROUP BY kind ORDER BY kind',
  );

  Future<List<DbRow>> cashFlow() => q(
    'SELECT kind, COUNT(*) AS cnt, COALESCE(SUM(amount),0) AS total '
    'FROM payments GROUP BY kind ORDER BY kind',
  );

  Future<List<DbRow>> ledgerForAccount(String code) => q(
    'SELECT j.date, j.note, jl.debit, jl.credit, '
    'c.name AS contact_name FROM journal_lines jl '
    'JOIN journal_entries j ON j.id=jl.journal_id '
    'JOIN accounts a ON a.id=jl.account_id '
    'LEFT JOIN contacts c ON c.id=jl.contact_id '
    'WHERE a.code=? ORDER BY j.date, jl.id LIMIT 1000',
    [code],
  );

  Future<List<DbRow>> auditLog() =>
      q('SELECT * FROM audit_logs ORDER BY id DESC LIMIT 500');

  /// Reconciliation invariant: cached stock balances must equal the
  /// sum of stock movements, and every journal must balance.
  Future<bool> verifyLedger() async {
    final stockMismatch = await scalar(
      'SELECT COUNT(*) FROM stock_balances b WHERE '
      'b.qty_milli <> COALESCE((SELECT SUM(qty_delta_milli) '
      'FROM stock_movements m WHERE m.product_id=b.product_id '
      'AND m.warehouse_id=b.warehouse_id),0) OR '
      '(b.qty_milli>0 AND b.value <> COALESCE((SELECT SUM(value_delta) '
      'FROM stock_movements m WHERE m.product_id=b.product_id '
      'AND m.warehouse_id=b.warehouse_id),0))',
    );
    final unbalanced = await scalar(
      'SELECT COUNT(*) FROM (SELECT journal_id FROM journal_lines '
      'GROUP BY journal_id HAVING SUM(debit) <> SUM(credit))',
    );
    return stockMismatch == 0 && unbalanced == 0;
  }

  Future<void> checkpoint() async {
    await db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
  }

  Future<String> integrityCheck() async {
    final r = await one('PRAGMA integrity_check');
    return r == null ? 'unknown' : '${r.values.first}';
  }
}
