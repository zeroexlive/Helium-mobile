# Changelog

## 0.4.0
- Finance Edition v3 redesign: design system (lib/widgets/kit_ui.dart)
  rebuilt from v3 style.css/tokens.json (white canvas, hairline cards,
  lime selection, tinted tiles/metrics, 76dp header with start-aligned
  title, square back control), all v3 icons and images.
- Dashboard: financial overview lead, cash & bank finance card (real
  1100 balance and today's in/out), bell header action, weekly sales
  bars from posted sales.
- Bottom navigation only on the five root screens; stack screens
  (forms, details, lists, scan, PDF) have none, per v3.
- Welcome screen finance illustration.
- New cash/bank account screen (cash-account-edit): type, bank account
  number, opening balance posted atomically (Dr 1100 / Cr 3100).
- Cash list gains Transfer funds.
- AI assistant screens from the v3 pack intentionally not implemented.

## 0.3.1
- Contact credit limit, product note, warehouse code and sellable type.

## Unreleased
- Reference-fidelity pass: integrated all provided design-kit assets
  (SVG icons, tokens, PNG illustrations/logo/app icon via base64
  materialize step), replaced Material icons and the drawn logo
  substitute, reworked dashboard/welcome/login/theme to the green-v2
  references. See docs/REFERENCE_FIDELITY.md.

## 0.1.0
- First Helium Mobile release slice: offline setup/login/security,
  five-tab shell, contacts/products/warehouses/cash, sales/purchases/
  quotes/returns with double-entry posting and weighted-average
  inventory, treasury + cheques, inventory operations, accounting,
  reports, appearance (fa/en, themes), backup export/restore.
- GitHub Actions workflow builds the release APK and publishes it
  on the Releases page (debug-key sideload signing, noted in README).
