-- Helium mobile schema v1. Money: int64 minor units (IRR).
-- Quantities: int64 milli-units. Dates: canonical Gregorian ISO text.
-- No sample/business data is seeded here; only the chart-of-accounts
-- baseline (reference data) at the bottom. A fresh install therefore
-- opens the empty setup wizard.
CREATE TABLE IF NOT EXISTS schema_migrations(version INTEGER PRIMARY KEY, applied_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS businesses(id INTEGER PRIMARY KEY, name TEXT NOT NULL, owner TEXT NOT NULL DEFAULT '', tax_id TEXT NOT NULL DEFAULT '', phone TEXT NOT NULL DEFAULT '', address TEXT NOT NULL DEFAULT '', currency TEXT NOT NULL DEFAULT 'IRR', display_unit TEXT NOT NULL DEFAULT 'toman', fiscal_start TEXT NOT NULL, fiscal_end TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS fiscal_periods(id INTEGER PRIMARY KEY, name TEXT NOT NULL DEFAULT '', start_date TEXT NOT NULL, end_date TEXT NOT NULL, closed INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, username TEXT NOT NULL UNIQUE, display_name TEXT NOT NULL DEFAULT '', role TEXT NOT NULL DEFAULT 'owner', active INTEGER NOT NULL DEFAULT 1, protection TEXT NOT NULL DEFAULT 'none', password_verifier TEXT NOT NULL DEFAULT '', recovery_verifier TEXT NOT NULL DEFAULT '', failed_attempts INTEGER NOT NULL DEFAULT 0, locked_until TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS contacts(id INTEGER PRIMARY KEY, code TEXT NOT NULL DEFAULT '', name TEXT NOT NULL, name_norm TEXT NOT NULL DEFAULT '', company TEXT NOT NULL DEFAULT '', is_customer INTEGER NOT NULL DEFAULT 1, is_supplier INTEGER NOT NULL DEFAULT 0, phone TEXT NOT NULL DEFAULT '', national_id TEXT NOT NULL DEFAULT '', address TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '', credit_limit INTEGER NOT NULL DEFAULT 0, archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS products(id INTEGER PRIMARY KEY, sku TEXT NOT NULL DEFAULT '', barcode TEXT NOT NULL DEFAULT '', name TEXT NOT NULL, name_norm TEXT NOT NULL DEFAULT '', category TEXT NOT NULL DEFAULT '', unit TEXT NOT NULL DEFAULT 'عدد', is_service INTEGER NOT NULL DEFAULT 0, purchase_price INTEGER NOT NULL DEFAULT 0, sale_price INTEGER NOT NULL DEFAULT 0, tax_bps INTEGER NOT NULL DEFAULT 0, low_stock_milli INTEGER NOT NULL DEFAULT 0, note TEXT NOT NULL DEFAULT '', archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE UNIQUE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode) WHERE barcode <> '';
CREATE TABLE IF NOT EXISTS warehouses(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, code TEXT NOT NULL DEFAULT '', sellable INTEGER NOT NULL DEFAULT 1, archived INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS accounts(id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL, grp TEXT NOT NULL, nature TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS cash_accounts(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, kind TEXT NOT NULL DEFAULT 'cash', number TEXT NOT NULL DEFAULT '', archived INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS document_sequences(kind TEXT PRIMARY KEY, next_number INTEGER NOT NULL DEFAULT 101);
CREATE TABLE IF NOT EXISTS documents(id INTEGER PRIMARY KEY, kind TEXT NOT NULL, number TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'draft', contact_id INTEGER REFERENCES contacts(id), warehouse_id INTEGER REFERENCES warehouses(id), date TEXT NOT NULL, due_date TEXT NOT NULL DEFAULT '', subtotal INTEGER NOT NULL DEFAULT 0, discount INTEGER NOT NULL DEFAULT 0, tax INTEGER NOT NULL DEFAULT 0, total INTEGER NOT NULL DEFAULT 0, cogs_total INTEGER NOT NULL DEFAULT 0, source_document_id INTEGER REFERENCES documents(id), reason TEXT NOT NULL DEFAULT '', idempotency_key TEXT UNIQUE, note TEXT NOT NULL DEFAULT '', revision INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL DEFAULT (datetime('now')), posted_at TEXT NOT NULL DEFAULT '', UNIQUE(kind, number));
CREATE TABLE IF NOT EXISTS document_lines(id INTEGER PRIMARY KEY, document_id INTEGER NOT NULL REFERENCES documents(id), product_id INTEGER NOT NULL REFERENCES products(id), qty_milli INTEGER NOT NULL, unit_price INTEGER NOT NULL, discount INTEGER NOT NULL DEFAULT 0, tax_bps INTEGER NOT NULL DEFAULT 0, line_total INTEGER NOT NULL, cost_total INTEGER NOT NULL DEFAULT 0, source_line_id INTEGER REFERENCES document_lines(id));
CREATE TABLE IF NOT EXISTS stock_movements(id INTEGER PRIMARY KEY, document_id INTEGER REFERENCES documents(id), product_id INTEGER NOT NULL REFERENCES products(id), warehouse_id INTEGER NOT NULL REFERENCES warehouses(id), date TEXT NOT NULL, kind TEXT NOT NULL, qty_delta_milli INTEGER NOT NULL, value_delta INTEGER NOT NULL, created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS stock_balances(product_id INTEGER NOT NULL REFERENCES products(id), warehouse_id INTEGER NOT NULL REFERENCES warehouses(id), qty_milli INTEGER NOT NULL DEFAULT 0, value INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(product_id, warehouse_id));
CREATE TABLE IF NOT EXISTS journal_entries(id INTEGER PRIMARY KEY, document_id INTEGER REFERENCES documents(id), date TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', reversal_of INTEGER REFERENCES journal_entries(id), created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS journal_lines(id INTEGER PRIMARY KEY, journal_id INTEGER NOT NULL REFERENCES journal_entries(id), account_id INTEGER NOT NULL REFERENCES accounts(id), debit INTEGER NOT NULL DEFAULT 0 CHECK(debit>=0), credit INTEGER NOT NULL DEFAULT 0 CHECK(credit>=0), contact_id INTEGER REFERENCES contacts(id), cash_account_id INTEGER REFERENCES cash_accounts(id), CHECK(debit=0 OR credit=0));
CREATE TABLE IF NOT EXISTS payments(id INTEGER PRIMARY KEY, kind TEXT NOT NULL, document_id INTEGER REFERENCES documents(id), contact_id INTEGER REFERENCES contacts(id), cash_account_id INTEGER REFERENCES cash_accounts(id), to_cash_account_id INTEGER REFERENCES cash_accounts(id), amount INTEGER NOT NULL CHECK(amount>0), date TEXT NOT NULL, reference TEXT NOT NULL DEFAULT '', category TEXT NOT NULL DEFAULT '', journal_id INTEGER REFERENCES journal_entries(id), created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS cheques(id INTEGER PRIMARY KEY, kind TEXT NOT NULL, contact_id INTEGER REFERENCES contacts(id), cash_account_id INTEGER REFERENCES cash_accounts(id), number TEXT NOT NULL, bank TEXT NOT NULL DEFAULT '', amount INTEGER NOT NULL CHECK(amount>0), due_date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', journal_id INTEGER REFERENCES journal_entries(id), created_at TEXT NOT NULL DEFAULT (datetime('now')));
CREATE TABLE IF NOT EXISTS audit_logs(id INTEGER PRIMARY KEY, at TEXT NOT NULL DEFAULT (datetime('now')), actor TEXT NOT NULL DEFAULT '', action TEXT NOT NULL, entity TEXT NOT NULL DEFAULT '', entity_id INTEGER, detail TEXT NOT NULL DEFAULT '');
CREATE INDEX IF NOT EXISTS idx_docs_kind_date ON documents(kind, date);
CREATE INDEX IF NOT EXISTS idx_docs_contact ON documents(contact_id);
CREATE INDEX IF NOT EXISTS idx_lines_doc ON document_lines(document_id);
CREATE INDEX IF NOT EXISTS idx_moves_product ON stock_movements(product_id, warehouse_id, date);
CREATE INDEX IF NOT EXISTS idx_jlines_journal ON journal_lines(journal_id);
CREATE INDEX IF NOT EXISTS idx_jlines_account ON journal_lines(account_id);
CREATE INDEX IF NOT EXISTS idx_jlines_contact ON journal_lines(contact_id);
CREATE INDEX IF NOT EXISTS idx_jlines_cash ON journal_lines(cash_account_id);
CREATE INDEX IF NOT EXISTS idx_contacts_norm ON contacts(name_norm);
CREATE INDEX IF NOT EXISTS idx_products_norm ON products(name_norm);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(1);
-- Chart of accounts baseline (reference data lives in SQL, not in code).
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('1100','صندوق و بانک','دارایی','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('1200','چک‌های دریافتی','دارایی','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('1300','حساب‌های دریافتنی','دارایی','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('1400','موجودی کالا','دارایی','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('1500','مالیات ورودی','دارایی','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('2100','حساب‌های پرداختنی','بدهی','بستانکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('2200','چک‌های پرداختی','بدهی','بستانکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('2300','مالیات خروجی','بدهی','بستانکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('3100','سرمایه و افتتاحیه','حقوق مالکانه','بستانکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('4100','درآمد فروش','درآمد','بستانکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('4110','برگشت از فروش','درآمد','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('4200','سایر درآمدها','درآمد','بستانکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('5100','بهای تمام‌شده کالای فروش‌رفته','هزینه','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('5200','هزینه‌های عملیاتی','هزینه','بدهکار');
INSERT OR IGNORE INTO accounts(code,name,grp,nature) VALUES('5300','تعدیل موجودی','هزینه','بدهکار');
