# UI action matrix — Helium Mobile 0.1.0

Every visible control carries a stable `route.action` key in code
(`Key('...')`) and a single typed handler; navigation never depends
on translated labels. This matrix records the implemented action
families and their evidence. The kit's 944 reference controls are
**not** all implemented — see FEATURE_MATRIX.md for gaps; controls
for missing features are absent rather than dead/fake.

| Route / family | Action IDs (prefix) | Handler / service | Effect | Evidence |
|---|---|---|---|---|
| welcome | `welcome.new`, `welcome.restore` | router / restoreBackupFlow | start setup draft; inspect-restore | widget test (fresh install) |
| setup | `business.*`, `fiscal.*`, `warehouse.*`, `admin.*`, `recovery-key.*`, `backup.*`, `review.create`, `success.start`, `setup.next/back` | Repo.createWorkspace | staged validation; atomic workspace; recovery key shown once | domain tests (setup, protected) |
| login | `login.username/password(.visibility)/remember/submit/remove` | Repo.login (throttled) | session or generic error | domain test |
| remove-password | `remove-password.method/secret/submit`, `confirm-remove.*` | Repo.removePassword | clears protection only | domain test |
| security | `security.set-password/remove-password`, `set-password.*`, `change-password.current`, `security.recovery.*` | Repo.set/changePassword | new verifier + recovery key | domain test |
| shell | `shell.home/operations/reports/inventory/account` | StatefulShellRoute | tab switch, stacks preserved | widget structure |
| dashboard | `dashboard.*` metric/quick/document cards | Repo.dashboard | drill to scoped report/editor | domain acceptance |
| operations/reports/inventory/account menus | `operations.*`, `reports.*`, `inventory.*`, `account.*` | typed routes | open exact module | route table |
| contacts | `contacts.new/search/open.<id>`, `contact.new-sale/new-purchase/receive/pay/edit/archive/document.<id>`, `contact-edit.*` | Repo.saveContact/setContactArchived | CRUD/archive/balances | domain tests |
| products | `products.new/search/open.<id>`, `product-edit.*` incl. kardex/archive | Repo.saveProduct | CRUD, barcode uniqueness | domain tests |
| documents | `documents.<kind>.new/open.<id>`, `document-edit.contact/warehouse/date/add-line/product-search/product.<id>/line.<i>.remove/save-draft/post`, `return-edit.source`, `document.edit/post/convert/duplicate/return/receive-pay/void/delete-draft/journal.<id>` | Repo.saveDraft/postDocument/voidDocument/duplicateDocument | draft/post/void with stock+journals atomically | acceptance tests |
| treasury | `payments.new/open.<id>/delete.<id>`, `payment-edit.kind.*/contact/cash/to-cash/amount/save` | Repo.recordPayment/deletePayment | balanced journals | acceptance tests |
| cheques | `cheques.new/open.<id>`, `cheque.clear/bounce/cancel`, `cheque-edit.*` | Repo.recordCheque/chequeTransition | explicit state machine | cheque lifecycle test |
| inventory | `inventory.open.<id>`, `stock-adjust.*`, `stock-transfer.*`, `warehouses.*`, `cash.*` | Repo.stockAdjust/stockTransfer/saveWarehouse/saveCashAccount | movements + journals | ledger verification test |
| accounting | `accounts.open.<code>`, `journal.new/open.<id>`, `journal-edit.line.<i>.*/add-line/save`, `report.ledger.<code>` | Repo.manualJournal | balanced-only posting | verifyLedger |
| reports | `report.*` via Reports tab | Repo report queries | DB-computed values | acceptance totals |
| settings | `settings.*`, `appearance.language/theme/accent.<i>/calendar/display-unit/font-scale/apply/cancel/reset`, `backup.export/restore/auto`, `restore.confirm.*`, `error.retry/restore` | settings table / backup flows | persisted prefs; snapshot export; inspect-restore | manual/CI build |

Failure/cancel behavior: invalid input stays on the form with an
error; destructive actions confirm first; picker/share cancellation
is neither success nor error; posting failures roll back the whole
transaction and keep the draft.
