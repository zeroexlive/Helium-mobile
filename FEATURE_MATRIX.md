# Feature matrix — Helium Mobile 0.1.0

Honest status against the design kit (89 screens / 944 controls).
"Implemented" means real DB-backed behavior, not a mockup.

| Area | Status | Notes |
|---|---|---|
| First-run setup wizard | Implemented | welcome→business→fiscal→warehouse→admin→recovery (protected)→backup/appearance→review→success; atomic creation; no sample data |
| Login / security | Implemented | Argon2id, recovery key (verifier only), throttling, remove/set/change password; lock-on-background timeout not yet |
| Shell 5 tabs | Implemented | Home/Operations/Reports/Inventory/My Account, per-branch stacks |
| Dashboard | Implemented | reference layout: mint hero + welcome illustration, search pill, round tiles, quick actions, tinted summary metrics, latest activity — all values from DB |
| Provided kit assets | Implemented | all 41 kit SVGs in assets/icons (used via KitIcon; no Material icons), tokens.json, kit PNGs (mark, original logo, welcome, plant, coins, boxes, calculator, chart-board, receipt-success, app-icon-256) as base64 text in tool/assets_b64, materialized by tool/materialize_assets.py in CI/local; launcher icon from app-icon-256; invoice-qr-sample excluded as fictional sample data. See docs/REFERENCE_FIDELITY.md for per-screen status/gaps |
| Contacts | Implemented | CRUD, archive, search (normalized), balances, documents, quick sale/purchase/receive/pay |
| Products/services | Implemented | CRUD, archive, SKU/barcode uniqueness, low-stock, Kardex link |
| Sales/purchases | Implemented | draft/post, lines, discount, tax %, totals, negative-stock rejection, void by reversal, duplicate |
| Quotes | Implemented | draft only, convert to sale draft |
| Returns | Implemented | original invoice + line caps, original cost, separate refund via treasury |
| Treasury | Implemented | receipt/payment/transfer/expense/income with journals; delete by reversal |
| Cheques | Implemented | received/issued, clear/bounce/cancel state machine |
| Inventory | Implemented | balances, Kardex, adjustment receipt/issue, opening, transfers, warehouses CRUD |
| Accounting | Implemented | chart, journals, manual balanced journal, ledger |
| Reports | Implemented | contacts, sales/purchases, stock valuation, P&L, balance sheet, trial balance, ledger, cash flow, returns |
| Appearance | Implemented | fa/en RTL/LTR, light/dark/system, accent, Jalali/Gregorian, Toman/Rial, font scale, staged apply/cancel/reset |
| Backup/restore | Implemented | snapshot export via share sheet; inspect→confirm→swap with rollback; credentials preserved |
| Camera barcode scanner | **Missing** | manual barcode entry + search implemented; `mobile_scanner` integration + permission flow pending (SCANNER_PDF_SPEC) |
| Invoice PDF / print / share | **Missing** | needs local PDF generator with proven Persian shaping; not faked |
| CSV/report export | **Missing** | reports are on-screen only in this slice |
| Multi-user roles | **Missing** | single local admin; users screen says so |
| Period closing/locks | **Missing** | fiscal period stored; closing workflow pending |
| Physical count workflow | **Missing** | adjustment receipt/issue covers corrections; count session pending |
| Payment allocation UI | Partial | payments link optionally to documents in data model; allocation picker pending |
| Theme JSON import/export | **Missing** | appearance settings persist; JSON exchange pending |
| Draft autosave/process-death | Partial | drafts persist once saved; unsaved editor state is in-memory |
| AAB / Play signing | **Missing** | APK is debug-key signed for sideloading, noted in README/release |
| Golden/integration tests | Partial | domain acceptance + fresh-install widget tests; emulator/device, RTL/dark/large-text goldens pending |
