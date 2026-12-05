# Helium Mobile — Reference Fidelity Audit

Audit only (2026-12-05). Sources: kit `Helium-Android-Green-v2-Vazirmatn/`
(`pages/*.html` ×89, `screens/*.png`, `screen-manifest.json`, `style.css`
green-v2 block, `assets/tokens.json`, `assets/*`, `DEVELOPMENT_PROMPT.md`,
`TYPOGRAPHY.md`) vs app `lib/app/router.dart`, `lib/app/theme.dart`,
`lib/widgets/common.dart`, `lib/features/{onboarding,auth,shell,catalog,
documents,treasury,reports,settings}.dart`, `pubspec.yaml`.
Sample names/amounts in kit pages are reference data only — never seed data
(per `AGENTS.md`); fidelity below means structure/style/assets, not copying
sample values.

**Verdict: Lucas is right.** The app is a functional Material-3 approximation
in the kit palette, not a screen-by-screen build of the references. No kit
SVG/PNG asset is bundled at all, the header/bottom-nav/card treatments differ
on every screen, several kit section orders are rearranged or merged, and
whole kit flows (scanner, PDF/print, search, notifications, help, stock
count) have no app screen. Nothing below is "exact"; the closest screens are
simple forms/lists whose field order happens to match.

Status key: **◐ partial** = same sections/order, wrong chrome/assets ·
**○ divergent** = sections merged/reordered/invented or key blocks missing ·
**✕ missing** = no app equivalent. (No screen earns "exact".)

---

## 1. Global design system: kit spec vs app

### 1.1 Colors (tokens.json + style.css green-v2)

| Token | Kit | App (`theme.dart`) | Status |
|---|---|---|---|
| primary | `#0B7A3E` | `0xFF0B7A3E` | ✓ (but user accent can override: teal/blue/violet/amber choices not in kit) |
| primary-dark (headings/records) | `#0B6739` | not defined; headings use text color | ✕ |
| mint / hero / active-nav | `#E3F2E7` (nav `#E3F3E8`, chip `#E2F4E7`) | `mint #E3F2E7`, nav indicator mint | ◐ |
| background | `#F3F6F5` | `#F3F6F5` | ✓ |
| surface | `#FFFFFF`, nav `#FCFEFD` | white | ✓ |
| text / muted | `#18332A` / `#536E60` | same constants (muted barely used; Material defaults leak via `hintColor`/`outline`) | ◐ |
| danger / warning | `#B74242` / `#9A681E` | same | ✓ |
| dark bg / surface | `#15231D` / `#23362B` (header/nav/tiles `#22362A`, hero `#284A35`, border `#33483B`) | bg/surface ✓; header uses bg, cards border `#33473C` | ◐ |
| metric tints | `#EEF8F0`, `#FFF8ED`, `#FFF1F0`, `#EFF8FC` (4-up cycle) | all metric cards white + mint icon chip | ✕ |
| notice | bg `#E8F5EB`, text `#0B6739`, radius 17 | no notice widget; errors are red `errorContainer` cards / SnackBars | ✕ |
| scanner | bg `#162C25`, frame `#81E6A0`, line `#82EF9C` | no scanner | ✕ |

Note: `style.css` also contains a superseded teal v1 layer (`#087F70` etc.);
green-v2 overrides it. The app correctly uses green-v2 primary, but its
accent-choice list reintroduces v1 teal `#087F70` as an option.

### 1.2 Typography (tokens.json / TYPOGRAPHY.md vs theme.dart)

Kit: Vazirmatn 400/500/600/700; caption 12, body/button 14, section 18,
page title 24, key amounts 28. CSS specifics: header title 19 centred
`#0B6739`; `h2` section 16; hero greeting 19, brand wordmark 32, onboarding
`.big` 23; metric value 17; record amount 13 bold `#0B6739`; nav label 10;
tile label 11; chip 12; field label 12 bold; `small` 11 muted; line-height 1.65.

App: Vazirmatn bundled (400/500/600/700, `pubspec.yaml`) ✓ — the one asset
family actually present. Sizes: headlineSmall 24/700, titleLarge 18/600,
titleMedium 16/600, body 14, caption 12, button 14/600, AppBar title 20/700
start-aligned (kit: 19 centred green), nav label 12/500 (kit: 10), metric
value 20/700 (kit: 17; token amount 28 used nowhere), section titles 18 via
`SectionTitle` (kit `h2` 16; token says 18 — app follows token, not CSS).
No 28sp amount style, no green heading color, default Material line-heights.

### 1.3 Chrome, spacing, cards (applies to every screen below)

| Element | Kit (style.css green-v2) | App | Gap |
|---|---|---|---|
| Page padding | `main` 12px top / 16 sides / 104 bottom (clears floating nav) | `ListView` 16 all round (20 onboarding/auth/appearance, 24 welcome/login) | ◐ bottom clearance absent |
| Header | bg = page bg, no border/shadow, padding 14×16; title 19 centred `#0B6739`; back + actions are 42×42 white circles, shadow `0 4px 14px #153E2710`, icon `back.svg` 21px; `helium-mark.png` logo 32px in header | Material `AppBar`: bg = page bg ✓, elevation 0, title 20 start-aligned, plain Material back arrow, no logo, no circular white buttons | ○ every screen |
| Bottom nav | fixed bar, radius 25 top corners, white 1px border, shadow `0 -4px 20px #234B3310`, bg `#FCFEFD`; 5 items (خانه/عملیات/گزارش‌ها/انبار/حساب من) icons `dashboard.svg, more.svg, chart.svg, box.svg, user.svg`; active = mint pill radius 18, green bold label 10px; **shown on all 68 non-onboarding kit pages, incl. editors/details** | Material `NavigationBar` (flat, square, surface bg, mint indicator), Material icons `home/grid_view/bar_chart/inventory_2/person` (+outlined), labels 12px; **only on 5 shell tabs** — pushed screens (all editors/lists/details) lose the nav entirely | ○ |
| Section card | white, 1px white border, radius **23**, shadow `0 4px 18px #234B3310`, padding 16, margin-bottom 14; records inside are divider rows (`.record` padding 14, hairline `#EDF1F0`), not separate cards | `Card`: radius **20**, elevation **0 (no shadow)**, visible border `#DCE7E0`, margin-bottom 12; lists render **one card per row** (`Card>ListTile`) instead of one section card with divider rows | ○ every list |
| Hero | mint `#E3F2E7`, radius **28**, padding 18, min-height 150, flex row: text + illustration 48% width radius 14 | no hero widget anywhere | ✕ |
| Buttons | full-width, min-height 48, radius **20**, shadow `0 3px 10px #234B3309`; primary green/white; secondary white, green text, border `#DCE7DF`; in-flow at page end (not FAB) | `Filled/OutlinedButton` height 52, radius **16**, no shadow; list "new" actions are **extended FABs** (kit: full-width primary button at top of list, e.g. شخص جدید) | ○ |
| Inputs | height 48, radius **15**, border `#DCE7DF`, bg `#FBFDFB`, label 12 bold **above** field, margin 10 | Material floating label inside field, radius 16, white fill, border `#D5E2DA`, padding 16×14, gap 12 (`TextFieldX`) | ◐ |
| Search | pill radius **32**, white border, shadow, padding 0×18 (`input.search`) | `SearchField`: standard radius-16 field, `Icons.search` prefix, inset 16/12/16/4 | ○ |
| Chips | white pill, border `#DCE7DF`, green 12px text; first/active mint `#E2F4E7` (همه/فیلتر/مرتب‌سازی row on lists) | no filter/sort chips on any list (only `SegmentedButton` in forms, radius-12 `ChipTheme` unused for this) | ✕ |
| Tiles (quick actions) | 4-col grid gap 8; white radius-20 shadow cards, padding 14×4, icon 26px green-tinted, label 11 centred; `.roundtiles`: 5-col, 58px white **circles** shadow, icon 27, label 11 bold below | `_MenuGrid`: max-extent 180 (≈2-col), height 104, radius-20 flat bordered cards, icon top-start, label 14/600 start-aligned — reads as menu cards, not kit tiles | ○ |
| Metrics | 2-col gap 10, tinted sections (above), min-height 100, padding 12, title 12, value 17 | 2-col gap 12, height 128, white cards, mint icon chip + 12px title row, value 20 | ○ |
| Empty state | (kit shows populated samples; no empty spec) | `EmptyState`: `Icons.inbox_outlined` 48 + muted text, padding 40×24 | invented, acceptable |
| Dialogs/sheets | kit models states as full pages (confirm-remove, pdf-error…) | Material `AlertDialog`/`showModalBottomSheet` (confirm, product picker, cheque actions, warehouse/cash edit) | ◐ functional, not reference-shaped |

### 1.4 Assets: provided vs bundled — the core complaint, confirmed

Kit `assets/`: 34 SVG icons, PNGs `helium-mark.png`, `helium-original-logo.png`,
`app-icon-256.png`, `welcome-illustration.png`, `receipt-success.png`,
`invoice-qr-sample.png`, `boxes.png`, `calculator.png`, `chart-board.png`,
`coins.png`, `plant.png`, plus `background.svg`, `illustration.svg`,
`tokens.json`, Vazirmatn TTF/WOFF2.

App `assets/`: **only `schema.sql` + Vazirmatn TTFs.** `pubspec.yaml` declares
no image/SVG asset; `lib/` contains zero `Image`/`SvgPicture`/`AssetImage`
uses and no SVG package. Every icon is a Material `Icons.*` glyph. The brand
mark is hand-drawn vector bars (`BrandMark` in `common.dart`: green rounded
tile + white H bars) instead of `helium-mark.png` / `helium-original-logo.png`
as `DEVELOPMENT_PROMPT.md` requires ("Use assets/helium-original-logo.png for
brand, helium-mark.png for icon, app-icon-256.png as source for adaptive
icon… provided SVG icons or equivalent Flutter vector icons").
Android `mipmap-*/ic_launcher*.png` exist, but nothing in the repo shows they
were derived from `app-icon-256.png`.

Kit icon usage (pages): nav/header set on 68 pages — `back.svg`,
`dashboard.svg`, `more.svg`, `chart.svg`, `box.svg`, `user.svg`,
`helium-mark.png` (89/89 pages); `chevron.svg` ×42 (record rows),
`scan.svg` ×14, `pdf.svg` ×14, `plus.svg` ×12, `search.svg` ×9,
`receipt.svg` ×9, `wallet.svg` ×5, `qr.svg`/`edit.svg`/`cart.svg` ×4,
`users.svg`/`return.svg`/`print.svg`/`book.svg` ×3, `share.svg`/`settings.svg`/
`lock.svg` ×2, `bell/calendar/check/download/flash/folder/help/moon/bank.svg` ×1.
Illustrations actually placed in pages: `welcome-illustration.png` (dashboard
hero), `receipt-success.png` (pdf-success), `invoice-qr-sample.png`
(invoice-qr, pdf-preview). Provided but unplaced in pages (available for
empty states/onboarding): `boxes/calculator/chart-board/coins/plant.png`,
`background.svg`, `illustration.svg`, `arrow/building/close/eye/info/key/
shield.svg` — also absent from the app.

---

## 2. Screen patterns (kit)

- **P-ONB** (`pages/on-*.html`, 21): no header/nav. Centred `.brand`:
  `helium-mark.png` 76×76 + "Helium" 32px + subtitle; `.progress` 6px mint
  track/green fill; `.big` title 23; muted body; fields; primary + secondary
  (+ tertiary exit/cancel) full-width radius-20 buttons stacked.
- **P-LIST** (contacts/products/sales/…): header (back circle + centred title
  + logo) → full-width primary "new" button → search pill → chips
  (همه/فیلتر/مرتب‌سازی) → one section card per record with `.record` head row
  (name + green amount/status) and `.kv` label/value rows (12px) → bottom nav.
- **P-FORM** (contact-edit/payment-edit/…): header → section card(s) headed
  اطلاعات اصلی with labelled fields → full-width primary save → nav.
- **P-INVOICE** (sale/purchase/return-edit, quotation): header → `.notice`
  draft banner → pair buttons اسکن بارکد/QR + جست‌وجوی کالا → اطلاعات سند card
  → اقلام سند card (item rows: qty × unit-price pair) → افزودن کالا →
  خلاصه مبلغ card (discount, total record, settlement chips نسیه/نقد/ترکیبی,
  amount) → ثبت قطعی primary + ذخیره پیش‌نویس secondary → nav.
- **P-REPORT** (report-*.html): header → search pill → chips → section cards
  of `.kv`/`.record` rows → خروجی PDF secondary button (`pdf.svg`) → nav.
- **P-MENU** (operations/more/reports/settings/profile): header → section
  card(s); operations = 3 headed sections of secondary buttons with icons;
  more/reports/settings = `.record` rows (icon + title + muted subtitle +
  `chevron.svg`); profile = identity section + secondary-button stack → nav.

App equivalents are uniformly: Material AppBar + `ListView(16)` of
radius-20 flat bordered cards / `ListTile`s / `_MenuGrid`, FAB on lists,
nav only on tabs. Per-screen rows below cite pattern + deviations; §1 gaps
(header, nav, card, assets) apply to **every** row and are not repeated.

---

## 3. Implemented screens → kit reference checklist

### 3.1 Onboarding & auth (`onboarding.dart`, `auth.dart`)

| App route / class | Kit reference | Required layout & section order | Icons / illustration | Status / gap |
|---|---|---|---|---|
| `/welcome` WelcomePage | `pages/on-welcome.html` (+`screens/on-welcome.png`) | P-ONB: brand block, progress, big title, body, راه‌اندازی primary, بازیابی secondary, خروج tertiary | `helium-mark.png` 76px | ◐ Order matches; drawn BrandMark 96px instead of PNG, no "Helium"+subtitle wordmark, no progress bar, no خروج, padding 24, spacer-centred vs top brand block |
| `/setup` step 0 business | `pages/on-business.html` | P-ONB + business fields, ادامه/بازگشت/لغو راه‌اندازی | `helium-mark.png` | ○ Merged into one wizard route; AppBar title + LinearProgressIndicator instead of brand+progress; no brand block; fields: name/owner/tax/phone/address (check vs page) |
| `/setup` step 1 fiscal | `pages/on-fiscal.html` | P-ONB fiscal period + currency | `helium-mark.png` | ○ Same chrome gap; date text fields `YYYY-MM-DD`, تومان/ریال SegmentedButton (kit: field/select styling) |
| `/setup` step 2 warehouse | `pages/on-warehouse.html` | P-ONB warehouse + initial cash, notice | `helium-mark.png` | ○ Same; notice missing |
| `/setup` step 3 admin | `pages/on-admin.html` | P-ONB admin account, notice | `helium-mark.png` | ○ Same; password-protection Switch invented placement |
| `/setup` step 4 recovery | `pages/on-recovery-key.html` | P-ONB key display, notice, کپی کلید/ذخیره کلید/ادامه/بازگشت | `helium-mark.png` | ◐ Copy exists (`Icons.copy`); save-key button + notice styling missing |
| `/setup` step 5 backup/appearance | `pages/on-backup.html` | P-ONB انتخاب پوشه + appearance | `helium-mark.png` | ○ No folder picker; theme/language SegmentedButtons instead |
| `/setup` step 6 review | `pages/on-review.html` | P-ONB review rows, ایجاد و شروع | `helium-mark.png` | ◐ KV review present as ListTiles in cards; no brand/progress |
| `/setup` step 7 success | `pages/on-success.html` | P-ONB notice + شروع استفاده | `helium-mark.png` | ◐ BrandMark 96 + button; no wordmark/notice card |
| `/login` LoginPage | `pages/on-login.html` (+dark png) | P-ONB: brand, progress, big title, business field, username, password, remember, notice, ورود/حذف رمز/خروج | `helium-mark.png` | ◐ Field order close; BrandMark 88, business shown as headline text not field, no progress/notice/خروج, error = red card (kit: `on-login-error.html` page) |
| `/account-select` AccountSelectPage | `pages/on-no-password.html` | P-ONB account choice, ورود/خروج | `helium-mark.png` | ○ AppBar + card list w/ CircleAvatar `Icons.person`; no brand block |
| `/remove-password` RemovePasswordPage | `pages/on-remove-password.html` (+`on-confirm-remove.html`, `on-removed.html`) | P-ONB notice, تأیید مالکیت/انصراف; then confirm page; then removed page | `helium-mark.png` | ○ AppBar form, SegmentedButton recovery/password; confirm = Material dialog; removed-success page missing |
| `/security` SecurityPage | `pages/on-security.html` (+`on-set-password.html`, `on-change-password.html`) | P-ONB-style stack: تعریف/تغییر/حذف رمز, تولید کلید اضطراری, قفل برنامه, بازگشت | `helium-mark.png`, `lock.svg` | ○ AppBar + inline password fields + buttons; set/change are not separate screens; no قفل برنامه button; recovery key shown in dialog |
| `/loading`, `/error` (router) | — none | — | — | Invented; error page (icon 56, retry/restore) has no kit reference |

### 3.2 Shell tabs (`shell.dart`)

| App route / class | Kit reference | Required layout & section order | Icons / illustration | Status / gap |
|---|---|---|---|---|
| Shell / bottom nav | `style.css .nav` on 68 pages | §1.3 nav spec, 5 destinations | `dashboard/more/chart/box/user.svg` | ○ Material NavigationBar, wrong icons/label size, absent on pushed screens |
| `/home` HomePage | `pages/dashboard.html` (+`dashboard-dark.png`, `references/approved-dashboard.png`) | Header هلیوم + `bell.svg`/`help.svg` actions → **hero** (greeting سلام… + welcome text + illustration right) → search pill button → **roundtiles ×5** (فروش/خرید/انبار/اشخاص/گزارش‌ها) → sectionhead عملیات سریع/مشاهده همه → **tiles ×4** (فاکتور فروش/دریافت وجه/ثبت خرید/افزودن کالا) → sectionhead خلاصه امروز/جزئیات بیشتر → **metrics ×4 tinted** (فروش امروز/پرداخت‌نشده/کم‌موجودی/مطالبات) → آخرین فعالیت card → اعلان‌ها/راهنما buttons | `welcome-illustration.png` in hero; `bell,help,search,cart,receipt,wallet,users,chart,box.svg` | ○ Most divergent main screen: no hero/illustration/greeting/search/roundtiles/notifications/help; starts with 6 white metric cards (different metrics), alert card, 4 menu-grid cards, recent docs. Title = business name + refresh icon |
| `/operations` OperationsPage | `pages/operations.html` | P-MENU: معاملات (فروش/خرید جدید، مرجوعی، پیش‌فاکتور، اسکن کالا) → مالی (دریافت و پرداخت، صندوق و بانک، هزینه و درآمد، چک‌ها، اسناد، کدینگ) → اطلاعات پایه (اشخاص، کالاها، انبارها) as icon secondary buttons in section cards | `cart,return,receipt,scan,wallet,bank,book,users,box.svg` | ○ Sections renamed (خرید و فروش/خزانه/حسابداری), rendered as 2-col menu cards not button rows; اسکن کالا missing; expense/income/transfer split into 3 tiles; settings tile added; contacts/products/warehouses folded into first section |
| `/reports` ReportsTabPage | `pages/reports.html` | P-MENU record rows: 9 reports, each title + muted subtitle + chevron, in one section card | `chevron.svg` (+nav set) | ○ 9 menu-grid cards, no subtitles/chevrons; titles shortened |
| `/inventory` InventoryTabPage | — no tab page; nearest `pages/inventory.html` (stock list) / `more.html` rows | Kit nav انبار leads to stock list | `box.svg` | ○ Invented menu hub (6 cards: list/products/warehouses/adjust/transfer/valuation); kit has no such hub |
| `/account` AccountTabPage | `pages/profile.html` | Identity section (name, مدیر محلی · business) → secondary stack: تنظیمات/ظاهر/امنیت محلی/پشتیبان‌گیری/کاربران/تاریخچه/قفل برنامه/خروج | `settings,moon,lock,folder,users,book.svg` | ○ Identity card w/ avatar icon + 6 menu cards + outlined sign-out; قفل برنامه missing; order differs |

### 3.3 Catalog (`catalog.dart`)

| App route / class | Kit reference | Required | Icons | Status / gap |
|---|---|---|---|---|
| `/contacts` ContactsPage | `pages/contacts.html` | P-LIST: شخص جدید primary → search → chips → record cards w/ kv (کد/نام/تماس/نوع/مانده/وضعیت) | `plus,search,chevron.svg` | ◐ Search + rows exist; FAB instead of top button, no chips, rows are ListTiles (name/subtitle/balance) not kv cards |
| `/contact/:id` ContactDetailPage | `pages/contact.html` | Header پرونده → metrics → عملیات شخص tiles (فروش/خرید/دریافت/پرداخت/مرجوعی…) → گردش حساب records → خروجی PDF | `cart,receipt,wallet,return,edit,pdf,print.svg` | ○ Button rows + recent-docs list; no metrics/tiles/ledger/PDF/print; archive action added |
| `/contact-edit/:id` ContactEditPage | `pages/contact-edit.html` | P-FORM اطلاعات اصلی → ذخیره شخص | nav set | ◐ Field set close (name/code/company/phone/id/address/note + type switches); no section card heading |
| `/products` ProductsPage | `pages/products.html` | P-LIST کالای جدید → search → chips → kv record cards | `plus,search,chevron.svg` | ◐ As contacts |
| `/product-edit/:id` ProductEditPage | `pages/product-edit.html` | P-FORM → ذخیره کالا + مدیریت بارکد کالا | `qr.svg` | ◐ Fields close; barcode management = plain barcode field (kit `product-code.html` missing); kardex/archive buttons added |
| `/warehouses` WarehousesPage | `pages/warehouses.html` | P-LIST (search/chips/kv cards; no new button in kit) | `search,chevron.svg` | ○ FAB + dialog-based create/edit invented; no search/chips |
| `/cash` CashAccountsPage | `pages/cash.html` | P-LIST حساب جدید → search → chips → kv cards | `plus,search.svg` | ◐ FAB + dialog edit (Segmented صندوق/بانک); no search/chips/kv |

### 3.4 Documents (`documents.dart`) — kinds: sale/purchase/quote/sale_return/purchase_return

| App route / class | Kit reference | Required | Icons | Status / gap |
|---|---|---|---|---|
| `/documents/sale` | `pages/sales.html` | P-LIST سند جدید → search → chips → kv cards | `plus,search,chevron.svg` | ◐ FAB, search ✓, no chips/kv |
| `/documents/purchase` | `pages/purchases.html` | P-LIST as above | `plus,search.svg` | ◐ Same |
| `/documents/quote` | (list) — kit has only `pages/quotation.html` editor | — | — | Invented list reusing DocumentsPage |
| `/returns` ReturnsPage | `pages/returns.html` | P-LIST سند جدید → search → chips → kv cards (both return kinds in one list) | `plus,search.svg` | ○ Hub with 2 menu cards splitting sale/purchase returns; no list/search |
| `/document-edit/sale/:id` | `pages/sale-edit.html` (+dark) | P-INVOICE | `scan,search.svg` | ○ No notice banner, no scan/search pair, no اطلاعات سند/اقلام سند/خلاصه مبلغ section cards (flat fields + ردیف‌ها title), line cards w/ qty/price/discount/tax fields, product picker = bottom sheet, settlement chips/amount missing, save/post buttons not kit pair order |
| `/document-edit/purchase/:id` | `pages/purchase-edit.html` | P-INVOICE | `scan,search.svg` | ○ Same |
| `/document-edit/quote/:id` | `pages/quotation.html` | P-INVOICE, ذخیره پیش‌فاکتور only | `scan,search.svg` | ○ Same; draft/post pair reused |
| `/document-edit/*_return/:id` | `pages/return-edit.html` | P-INVOICE | `scan,search.svg` | ○ Same; reference-invoice + reason fields added (functional, unstyled) |
| `/document/:id` DocumentDetailPage | `pages/invoice-view.html` | Header → invoice card (number, lines, totals records) → پیش‌نمایش چاپ/خروجی PDF/QR/اصلاح/ابطال/برگشت buttons | `print,pdf,qr,return.svg` | ○ Cards + action buttons (edit/post/duplicate/return/pay/void/delete) + linked journals; no paper-style invoice, print/PDF/QR actions missing |

### 3.5 Treasury (`treasury.dart`)

| App route / class | Kit reference | Required | Icons | Status / gap |
|---|---|---|---|---|
| `/payments` PaymentsPage | `pages/payments.html` | P-LIST دریافت/پرداخت جدید → search → chips → kv | `plus,search.svg` | ◐ FAB, no search/chips/kv |
| `/payment-edit/receipt\|payment` | `pages/payment-edit.html` | P-FORM اطلاعات اصلی → ثبت سند | nav set | ◐ Fields close; kind via route/chips, no section card |
| `/payment-edit/expense\|income` | `pages/expense-edit.html` (list: `expenses.html`) | P-FORM → ثبت سند | nav set | ◐ Editor merged into PaymentEditPage; **expenses list screen missing** |
| `/payment-edit/transfer` | `pages/cash-transfer.html` | P-FORM → ثبت انتقال | nav set | ◐ Merged; مبدأ/مقصد fields present |
| `/cheques` ChequesPage | `pages/cheques.html` | P-LIST چک جدید → search → chips → kv | `plus,search.svg` | ◐ FAB + status bottom-sheet actions; no search/chips |
| `/cheque-edit` ChequeEditPage | `pages/cheque-edit.html` | P-FORM → ذخیره چک | nav set | ◐ Segmented دریافتی/پرداختی + fields; no section card |

### 3.6 Reports, accounting, inventory (`reports.dart`)

| App route / class | Kit reference | Required | Icons | Status / gap |
|---|---|---|---|---|
| `/report/contacts` | `pages/report-contacts.html` | P-REPORT + خروجی PDF | `pdf,search.svg` | ○ Rows in cards; no search/chips/PDF |
| `/report/sales` | `pages/report-sales.html` | P-REPORT | `pdf,search.svg` | ○ Same |
| `/report/stock` | `pages/report-stock.html` | P-REPORT | `pdf,search.svg` | ○ Same |
| `/report/profit` | `pages/report-profit.html` | P-REPORT (multi-section kv) | `pdf,search.svg` | ○ Same |
| `/report/balance` | `pages/report-balance.html` | P-REPORT | `pdf,search.svg` | ○ Same |
| `/report/trial` | `pages/report-trial.html` | P-REPORT | `pdf,search.svg` | ○ Same |
| `/report/ledger` + `/ledger/:code` | `pages/report-ledger.html` | P-REPORT دفتر کل و معین | `pdf,search.svg` | ○ Split into report + per-account ledger page (invented route); no search/PDF |
| `/report/cashflow` | `pages/report-cash.html` | P-REPORT | `pdf,search.svg` | ○ Same |
| `/report/returns` | `pages/report-returns.html` | P-REPORT | `pdf,search.svg` | ○ Same |
| `/accounts` AccountsPage | `pages/accounts.html` | P-LIST search/chips/kv (no new button) | `search.svg` | ◐ Card rows only; no search/chips/kv |
| `/journal` JournalsPage | `pages/journal.html` | P-LIST سند دستی → search → chips → kv | `plus,search.svg` | ◐ FAB; no search/chips |
| `/journal-edit` JournalEditPage | `pages/journal-edit.html` | Header → سند دستی card (lines records) → ثبت قطعی | nav set | ◐ Dropdown account + debit/credit fields per line card; balance text; no section styling |
| `/journal/:id` JournalDetailPage | — none | — | — | Invented detail page |
| `/inventory-list` InventoryPage | `pages/inventory.html` | P-LIST تعدیل موجودی primary → search → chips → kv cards | `plus,search,chevron.svg` | ○ No adjust button/search/chips; low-stock icon rows only |
| `/kardex/:id` KardexPage | `pages/stock-ledger.html` | P-REPORT-style search/chips/kv + خروجی PDF | `pdf,search.svg` | ○ Card rows; no search/chips/PDF |
| `/stock-adjust` StockAdjustPage | `pages/stock-adjust.html` | Header → scan/search pair → اطلاعات گردش card → ثبت قطعی | `scan,search.svg` | ○ Segmented رسید/حواله/افتتاحیه + fields; no scan/search/section card |
| `/stock-transfer` StockTransferPage | `pages/stock-transfer.html` | As above | `scan,search.svg` | ○ Fields only |

### 3.7 Settings (`settings.dart`)

| App route / class | Kit reference | Required | Icons | Status / gap |
|---|---|---|---|---|
| `/settings` SettingsPage | `pages/settings.html` | P-MENU rows: دوره مالی و افتتاحیه، پشتیبان‌گیری، تاریخچه، کاربران، ظاهر، امنیت (title+subtitle+chevron, one card) | `chevron.svg` | ○ Separate card per row, CircleAvatar icons, no subtitles; fiscal row missing, accounts/journal rows added, order changed |
| `/appearance` AppearancePage | `pages/appearance.html` (+dark) | پوسته card (تم روشن/تاریک/سیستم، رنگ اصلی سبز/آبی/بنفش، اندازه فونت/آیکون، مقیاس رابط، تراکم، زبان) → پیش‌نمایش metrics card → اعمال تنظیمات | nav set | ○ Flat SegmentedButtons (language/theme/accent dots/calendar/unit/font slider) + preview ListTile + لغو/اعمال/بازنشانی; no section cards, no icon-size/UI-scale/density |
| `/backup` BackupPage | `pages/backup.html` | P-LIST search/chips/kv of backups | `search.svg` | ○ Create/share + restore buttons + switch; no backup list |
| `/users` UsersPage | `pages/users.html` | P-LIST search/chips/kv | `search.svg` | ○ Read-only card rows; no search/chips/actions |
| `/audit` AuditPage | `pages/audit.html` | P-LIST search/chips/kv | `search.svg` | ○ Card rows only |

---

## 4. Kit screens with no app equivalent (feature gaps)

| Kit page(s) | Missing capability |
|---|---|
| `more.html` | بیشتر hub (14 record rows w/ subtitles) — partially absorbed by operations/account/settings, never as reference |
| `search.html` | Global search (کالاها/اسناد/اشخاص grouped results); dashboard search pill also absent |
| `notifications.html` | Notifications centre (نیازمند توجه, mark-all-read); dashboard bell absent |
| `help.html` | Offline help (ایجاد فاکتور/راهنمای اسکن/راهنمای خروجی) |
| `scan.html`, `scan-permission.html`, `scan-manual.html`, `scan-result.html`, `scan-unknown.html`, `scan-ambiguous.html`, `scan-invoice.html` | Entire barcode/QR scanner flow (`.scanner` dark panel, `.scanframe`, flash/camera/manual states) — no camera code or route |
| `product-picker.html` | Full-screen product picker (app: bottom-sheet list in document editor only) |
| `product-code.html` | Barcode management per product (add/delete/scan codes) |
| `invoice-qr.html` | Invoice QR display/share/copy (`invoice-qr-sample.png`, `qr.svg`) |
| `print.html`, `pdf-options.html`, `pdf-preview.html` (+dark), `pdf-error.html`, `pdf-success.html` | Print preview + PDF options/preview/error/success (`.paper` invoice, `receipt-success.png`, share/download/print actions); no PDF generation in app |
| `stock-count.html` | انبارگردانی (count session) |
| `expenses.html` | هزینه و درآمد list (editor merged into payment-edit; no list) |
| `fiscal.html` | دوره مالی و افتتاحیه settings screen (only onboarding step 1 exists) |
| `on-cancel-setup.html` | Cancel-setup confirmation page (no cancel affordance in wizard) |
| `on-login-error.html` | Dedicated login-error page (app: inline red card) |
| `on-confirm-remove.html`, `on-removed.html` | Confirm/removed pages (app: dialog / silent return) |
| `on-set-password.html`, `on-change-password.html` | Separate set/change password pages (app: inline in `/security`) |
| `on-restore.html`, `on-restore-review.html` | Restore file-review pages (app: file-picker flow `restoreBackupFlow`, no review screen) |
| Dark variants `screens/*-dark.png` (dashboard, sales, sale-edit, scan, pdf-preview, appearance, on-business, on-login) | App dark theme exists but inherits all above gaps; header/nav/hero dark values (§1.1) not matched |

Rough coverage of 89 kit pages: ~52 have a recognisable app screen (all ◐/○,
none exact), ~10 are merged into another screen (expense/transfer editors,
set/change password, restore, login-error, confirm-remove…), ~27 have no
equivalent (scanner ×7, PDF/print ×5, search, notifications, help, more,
product-picker/code, invoice-qr, stock-count, expenses list, fiscal,
cancel-setup, removed, restore-review…).

## 5. Fix order implied by this audit (for planning, not done here)

1. Bundle kit assets (`helium-mark.png`, `helium-original-logo.png`,
   `welcome-illustration.png`, SVG icon set via flutter_svg or vector
   drawables) and use them in header/nav/tiles/empty states.
2. Rebuild chrome: centred green header title + circular white back/action
   buttons + logo; floating rounded bottom nav present on pushed screens.
3. Card system: radius 23 + soft shadow + section cards with divider
   `.record`/`.kv` rows; tinted metrics; hero; roundtiles/tiles; search pill;
   chips row; full-width primary "new" buttons instead of FABs; radius-20
   buttons; label-above inputs radius 15.
4. Reorder dashboard to hero→search→roundtiles→quick tiles→metrics→activity;
   operations/reports/settings/profile to P-MENU rows.
5. Missing flows: scanner, PDF/print/QR, global search, notifications, help,
   stock count, expenses list, fiscal settings, product codes.
