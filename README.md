# Helium Mobile — هلیوم

Fully offline, Persian-first (RTL) with English (LTR) accounting and
inventory app for Android, built with Flutter/Dart from the Helium
Android Green v2 design kit. Material 3 soft-green (`#0B7A3E`),
Vazirmatn everywhere, Drift/SQLite persistence, Riverpod state,
go_router typed routes with auth guards. No backend, no analytics,
no Internet permission for core workflows.

A fresh install contains **no sample data** and opens the setup
wizard (business → fiscal → warehouse/cash → admin → optional
password + recovery key → backup/appearance → review → create).
Protected workspaces log in at startup; unprotected ones open
directly.

## What works in this release

- Onboarding/setup + login/security: Argon2id password verifiers
  (hashlib), 160-bit recovery key shown once (verifier only stored),
  throttled login, password removal via password or recovery key,
  set/change password. App lock is not database encryption.
- Five bottom tabs: Home (dashboard computed from DB), Operations,
  Reports, Inventory, My Account.
- Contacts (customer/supplier, archive, balances, documents),
  products/services (SKU/barcode, low-stock), warehouses, cash/bank.
- Sales, purchases, quotes (convert to sale), sale/purchase returns
  against original invoice lines with remaining-quantity caps.
  Draft vs explicit posting; void by reversal; duplicate as draft.
- Double-entry journals + perpetual inventory with moving
  weighted-average cost per warehouse/product; no negative stock;
  every posting is one SQLite transaction (operational data + stock
  + balanced journals + audit). Money is integer minor units (IRR),
  quantities integer milli-units; Toman is exact display conversion.
- Treasury: receipts, payments, transfers, expenses, income;
  cheques with explicit clear/bounce/cancel transitions.
- Inventory: balances, Kardex, adjustment receipt/issue, opening
  stock, warehouse transfers.
- Accounting: chart of accounts, journal list/detail, balanced
  manual journals, ledger per account.
- Reports: debtors/creditors, sales/purchases, stock valuation,
  profit & loss, balance sheet, trial balance, general ledger,
  cash flow, returns — all computed from the database.
- Appearance: language fa/en, light/dark/system, accent, Jalali or
  Gregorian display, Toman/Rial display, font scale; staged preview
  with Apply/Cancel/Reset.
- Backup export (consistent SQLite snapshot shared via Android
  share sheet) and inspect-then-restore with rollback copy; restore
  preserves credentials and routes by restored protection.

Known gaps are recorded honestly in `FEATURE_MATRIX.md` and
`UI_ACTION_MATRIX.md` (camera barcode scanner, PDF/print/share of
invoices, multi-user roles, period closing, CSV export, and the
remaining kit screens are not in this slice). Nothing is faked:
missing features have no dead buttons pretending to work.

## Fonts and icons (text-only repository)

This repository is pushed through a text-only snapshot route, so
binary files are not committed:

- **Vazirmatn** TTFs (official v33.003, OFL-1.1; license text in
  `assets/fonts/OFL.txt`) are fetched at **build time** by
  `tool/fetch_fonts.sh` (SHA-256 verified) into `assets/fonts/`,
  then bundled via `pubspec.yaml`. The app never fetches fonts at
  runtime.
- **Launcher icons** are generated at build time by
  `tool/generate_icon.py` (pure-stdlib PNG writer drawing the green
  Helium mark).
- The Gradle wrapper jar is generated in CI (`gradle wrapper`).

For a local build:

```sh
sh tool/fetch_fonts.sh
python3 tool/generate_icon.py
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Release APK via GitHub Actions

`.github/workflows/android.yml` runs on pushes to `main`
(publishing/updating the `v0.1.0` release), on `v*` tag pushes, and
on manual dispatch (tag input, default `v0.1.0`): JDK 17, pinned Flutter
stable, font/icon generation, `flutter analyze`, `flutter test`,
`flutter build apk --release`, artifact upload, and publishing the
APK on the GitHub Releases page for the tag.

Signing: the release build is signed with the **debug key** so the
APK is installable by sideloading. It is not a Play Store release
signature; configure a real keystore (never commit signing keys)
before store distribution.

## Layout

- `lib/app` routing, shell session, theme
- `lib/core` money/date formatting, security
- `lib/data` Drift database + domain repository (all posting logic)
- `lib/features` onboarding, auth, catalog, documents, treasury,
  reports/accounting/inventory, settings/backup
- `assets/schema.sql` schema + chart-of-accounts baseline (SQL is
  the source; no business/sample data is seeded)
- `test/` domain acceptance tests + fresh-install widget test

No license has been chosen for Helium yet.
