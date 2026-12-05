# AGENTS.md
- Flutter/Dart native Android only; no WebView, no backend, fully offline.
- Money is int64 minor units (IRR), quantities int64 milli-units; never double for money.
- UI calls repository services; widgets never write ledger rows.
- No sample/seed data ever; fresh install opens empty setup.
- Every control carries a stable route.action key; no caption-based dispatch.
- Vazirmatn bundled locally via pubspec; fetched at build time only, never runtime.
- Run flutter analyze + flutter test before claiming completion.
- Do not claim production readiness, tax compliance, or Play signing.
- No license file until Lucas chooses one.
