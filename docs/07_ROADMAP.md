# 07 — Roadmap (the map)

> Steps run **in order**. A step is DONE only when all of its **Done when** items and the Definition of Done (AGENTS.md §7) hold.
> `[THINK]` = use `sequential-thinking` first. `[UI]` = verify on device with `android` MCP and design with `stitch` first when the screen is major.
> References like "§S4" point to `docs/04`; "rules §6" to `docs/03`; "schema" to `docs/02`.

Release milestones:
- **R1 (Supermarket pilot)** = Phases 0–6 → tag `v0.1.0-pilot1`.
- **R2 (Wholesaler pilot)** = Phases 7–8 → tag `v0.2.0-pilot2`.
- **R3 (Windows)** = Phase 9.

---

## PHASE 0 — Environment & skeleton

### 0.1 Verify the development environment
**Goal:** know exactly what works on this machine.
**Tasks:**
- Run `flutter --version`, `dart --version`, `flutter doctor -v`.
- If Flutter/Dart missing or broken: **STOP and ask the user** to install (Flutter stable ≥ 3.35; Android Studio + Android SDK + cmdline-tools; accept licenses `flutter doctor --android-licenses`; enable USB debugging on a phone or create an emulator). Give short Arabic instructions. Do not install silently. Resume when user confirms.
- Confirm `dart mcp-server` starts; list the real tool names of `dart`, `sqlite`, `sequential-thinking`, `android`, `context7`, `github`, `stitch`, `mermaid`, `tieline` and write them in PROGRESS → Tool inventory.
- Confirm a device/emulator is visible via the `android` MCP.
- Decide a standard host path for the pulled DB copy: `<repo>/.tmp/device_copy.sqlite` and tell the user (once) to set `SQLITE_PATH` to it.
**Done when:** `flutter doctor` has no blocking issue for Android; a device is available; Dart MCP call (analyze/list devices) succeeds; tool inventory recorded.

### 0.2 Create project & repository
**Tasks:**
- Project root = the repo root already containing `AGENTS.md`, `GEMINI.md`, `docs/`. Run `flutter create --org com.kashir --project-name kashir_pos --platforms android .` (non-empty dir is fine; do not overwrite docs).
- `.gitignore` additions: `*.g.dart`, `*.freezed.dart` (unused), `.tmp/`, `*.sqlite`, `*.db`, `android/key.properties`, `*.jks`, `*.keystore`, `.env`.
- `README.md`: what the project is, how to run, codegen command, test commands, pointer to AGENTS.md.
- `git init`, first commit including docs. **Ask the user once** for GitHub repo name/visibility (suggest private `kashir-pos`), create via `github` MCP, push `main`.
- Set Android `allowBackup=false`; verify release manifest will not include INTERNET (debug may).
**Done when:** `flutter run` shows the default app on device; repo pushed; initial commit exists.

### 0.3 Dependencies, lints, folder skeleton
**Tasks:**
- Look up latest stable versions (pub.dev via `fetch`) and usage notes (context7) for all packages in `docs/01` §1. Add with `dart pub add`. Record resolved versions in `docs/09_DECISIONS.md` (ADR "Dependency versions").
- Check each package's minimum Android SDK; set `minSdkVersion` accordingly (prefer 24; document if higher).
- Create the folder skeleton from `docs/01` §3 with placeholder files where needed.
- `analysis_options.yaml` per `docs/01` §9. Fix all analyzer output.
- Bundle fonts (Cairo or Tajawal, OFL) in `assets/fonts/`, register in `pubspec.yaml`.
- Add `build_runner` config; verify `dart run build_runner build` works with a trivial drift class.
**Done when:** analyzer clean; app runs; codegen works; decisions logged.

### 0.4 [UI] App shell: theme, RTL, localization, router
**Tasks:**
- `MaterialApp.router` with Arabic default locale, RTL, ARB (`app_ar.arb`, `app_en.arb`), generated localizations.
- Theme per `docs/04` §2 (Material 3, bundled font, large touch targets).
- go_router with routes: `/setup`, `/lock`, shell with placeholder tabs for retail mode (بيع / المنتجات / لوحة المتابعة / المزيد) — placeholders only. Redirect logic skeleton reading a stub `AppState`.
- Shared widgets: `AppButton` (primary/secondary, large), `MoneyText`, `EmptyState`, `ConfirmDialog`, `AppScaffold`.
- Verify RTL on device with screenshot; font scale 1.3 check.
**Done when:** app boots to placeholder shell in Arabic RTL, nav works, screenshots reviewed, no overflow.

### 0.5 Logging, errors, clock, ids
**Tasks:**
- `core/logging` wrapper; global error handlers; `AppException` hierarchy (`docs/01` §5) with `key`s; `Clock` interface + `SystemClock` + `FakeClock`; UUID generator; `Debouncer`.
- Error → localized message mapper in presentation (`ErrorPresenter`).
**Tests:** exception mapping, FakeClock, debouncer.
**Done when:** all pass; used by a demo provider.

---

## PHASE 1 — Foundation

### 1.1 Money & Qty value types
**Tasks:** implement `Money`, `Qty`, rounding helper, parsers (Arabic digits/decimals), formatters (`ج.م`), arithmetic and line-total function per rules §1.
**Tests:** all of F1; property tests: `roundDiv` symmetry and monotonicity; formatting round trips.
**Done when:** F1 green; no `double` used for money anywhere (grep check noted).

### 1.2 [THINK] Database schema v1 (full target schema)
**Tasks:**
- Implement every table in `docs/02` with Drift: columns, `CHECK`s, FKs, indexes, partial unique index for open shift, custom timestamp converter (epoch ms).
- `AppDatabase`: connection (drift_flutter), pragmas (FK on, WAL, busy_timeout), `schemaVersion = 1`, `beforeOpen` hooks, seed (units, default category, counters).
- `TestDb.create()` in-memory helper + builders.
- Drift schema dump configured (`drift_dev schema dump`) for future migration tests.
- Write `docs/diagrams/erd.mmd` with the `mermaid` MCP (from `docs/02` §4) and keep it in sync.
**Tests:** every CHECK/unique/FK constraint rejects invalid data (one test per constraint group); partial unique index allows 1 open shift per device and rejects a second; seed present; foreign_key_check clean.
**Done when:** schema compiles, constraint tests green, ERD committed.

### 1.3 Settings, feature flags, presets, counters
**Tasks:** `SettingsRepository` (typed getters/setters + stream), `FeatureFlags` object, mode presets (`docs/00` §5), `CounterService.next(name)` (transactional, gap-free), settings keys list incl. `max_cashier_discount_pct` (5), `shift_difference_alert` (5000), `cost_method` (`last`), `scan_sound` (on).
**Tests:** presets apply correctly; counters gap-free under rollback; flag-off behaviour helper (`requireFlag`).
**Done when:** green; providers exposed.

### 1.4 Audit log service
**Tasks:** `AuditService.log(action, entity, entityId, details)` usable inside transactions; `AuditRepository` query (paged, filters).
**Tests:** writes inside/rolls back with outer transaction; no PII in tests' helper samples.
**Done when:** green.

### 1.5 [UI] First-run setup wizard + app gate
**Tasks:** screens S1 (all steps), writes settings/preset flags, creates owner with PIN hashing (placeholder hasher interface until 1.6 → implement real hasher here if simple), recovery code generation/display, `setup_completed` gate in router.
**Tests:** wizard state machine unit tests; widget test for PIN confirm mismatch.
**Manual check:** fresh install flow on device incl. recovery code screen; relaunch skips wizard.
**Done when:** acceptance met; settings persisted; owner exists.

### 1.6 [THINK][UI] Auth, roles, permissions, lock screen, users
**Tasks:** PBKDF2 hasher (verify API via context7), `AuthService` (login, lockout escalation, auto-lock timer using lifecycle + inactivity), `PermissionService` + `Permission` enum (matrix in rules §3), route guards, lock screen S2, users management S19, recovery-code PIN reset, "last owner" invariant.
**Tests:** F8 entire; lockout timing with FakeClock; hash verify; permission matrix table test (every role × permission).
**Manual check:** create cashier/manager, verify hidden actions, lockout, auto-lock.
**Done when:** F8 green; guards work.

---

## PHASE 2 — Catalog & stock

### 2.1 [UI] Categories & units
**Tasks:** repositories + services + S8 screens (add/edit/deactivate; units show `allow_fraction`).
**Tests:** uniqueness (normalized), cannot deactivate system units in use? (allowed only if no active product uses it).
**Done when:** CRUD works on device.

### 2.2 Search & barcode normalization services
**Tasks:** `TextNormalizer` (Arabic rules §2), `name_search` generator, `BarcodeNormalizer`, EAN-13 check digit helpers, internal barcode generator.
**Tests:** F7 fully.
**Done when:** green.

### 2.3 [UI] Products CRUD
**Tasks:** `ProductRepository`/`ProductService` (create/update/deactivate, multi-barcode, uniqueness incl. packages, price-change audit, opening stock on create), list screen with paged search/filters (S7), form with validation, detail with movement history placeholder. Quick-add API reused by sale screen later.
**Tests:** service tests (duplicate barcode, price audit, deactivate rules, name_search kept in sync on rename); list query pagination.
**Manual check:** add 20 products, search Arabic variants, edit price, deactivate.
**Done when:** acceptance + perf sanity with 5k seeded products (search < 200 ms).

### 2.4 [UI] Barcode input layer
**Tasks:** `BarcodeScannerWidget` (mobile_scanner; torch; permission-denied UI with "open settings"; debounce 1200 ms same code; beep + haptic), `HardwareScannerListener` (keyboard wedge), `BarcodeService.lookup`, sound assets, scan-test screen (debug menu) to verify on real packages.
**Tests:** lookup tests (barcode/package/not found, leading zeros); hardware listener timing logic unit tests with synthetic key events.
**Manual check:** scan 5 real products with the phone camera in normal and low light; torch works; permission denial path.
**Done when:** scanning reliable on device; notes on camera settings (formats enabled, resolution) logged in decisions.

### 2.5 [THINK][UI] Stock service & stock screens
**Tasks:** `StockService` (current stock query/streams, opening stock, manual adjustment, damage with note, low-stock/negative lists, valuation), stock overview S9 (retail: reachable from More/Products), product detail movement history (type labels, qty, user, date), adjust/damage sheets.
**Tests:** F4 (opening, adjustments, derived stock), valuation, low-stock rule, permissions.
**Done when:** green; screens verified.

### 2.6 [UI] CSV product import
**Tasks:** S22 flow with `csv` + `file_picker`: template download, column mapping (auto-detect Arabic/English headers: الاسم/name, الباركود/barcode, سعر الشراء/cost, سعر البيع/price, الكمية/qty, الوحدة/unit, القسم/category), validation preview (row-level errors), duplicate policy, transactional import in chunks, result summary (+ downloadable error CSV).
**Tests:** parser (BOM, quotes, Arabic text, semicolon delimiter), mapping, duplicates, large file (5k rows) performance, rollback on fatal error.
**Done when:** imports a 5k-row file < 10 s; errors reported clearly.

---

## PHASE 3 — Shifts & cash

### 3.1 [THINK] Shift service (domain + data)
**Tasks:** `ShiftService` — `open`, `current`, `recordCashMovement`, `computeExpectedCash`, `close` (rules §4), single-open-shift per device (DB + service), audit, difference alert threshold, "last counted cash" suggestion, 24 h banner flag query.
**Tests:** F2 all variants; second open fails; close freezes values and is idempotent-safe (second close fails); closed shift immutability; atomicity (§4 of `docs/06`) for `close`; permissions.
**Done when:** F2 + atomicity green.

### 3.2 [UI] Shift & cash movements screens
**Tasks:** S3 completely (open, summary, cash movement sheet, close flow with live difference, past shifts list), shift status chip in shell, Z report on-screen (PDF in 5.3).
**Manual check:** open → add expense/deposit → close with shortage/overage → view report.
**Done when:** verified with screenshots; numbers match F2 when reproduced by hand.

### 3.3 Shift guard integration
**Tasks:** `requireOpenShift()` guard used by sale/return/void/payment/cash-movement services; UI redirect to open-shift CTA; unit tests for each service guard (stubs where service not yet built).
**Done when:** guard helpers + tests exist and are referenced by TODO-free code.

---

## PHASE 4 — Retail POS

### 4.1 [THINK] Cart domain & calculator
**Tasks:** immutable `Cart`/`CartLine`; `CartCalculator` (line totals, line discounts, invoice discount amount/percent, caps, rounding, totals); price tier resolution; package price logic; JSON (de)serialization for held carts.
**Tests:** F1, discount edge cases (100%, > subtotal rejected, rounding remainder), serialization round trip, large carts.
**Done when:** green.

### 4.2 [UI] Sale screen
**Tasks:** S4 fully: scanner strip + hardware listener, cart list with stepper/undo delete, search sheet, totals bar, discount sheet (cap + manager approval flow), held carts (park/resume/delete, persisted in `held_carts`, purge > 7 days), no-shift state, stock/negative warnings.
**Tests:** cart notifier tests (scan same item increments, unknown barcode event), widget tests for stepper/RTL/font scale.
**Manual check:** scan 10 items, edit qty, remove with undo, park/resume.
**Done when:** smooth on device; screenshots reviewed; no jank (dropped frames) when adding items.

### 4.3 [THINK][UI] Checkout & invoice creation
**Tasks:** `InvoiceService.createSale` per rules §6 (single transaction, stock policy, credit rules if flag on, clock guard, numbering, snapshots, audit incl. price overrides/approver), payment sheet S5 (cash, quick chips, change), success screen, error presenters (`NoOpenShift`, `InsufficientStock`, `ClockTampered`…).
**Tests:** F4 (negative stock behaviours), F10, atomicity at each write position, double-submit prevention (service-level idempotency token or UI lock test), invoice invariants from `docs/06` §3.
**Manual check:** 5 sales, kill app right after pay (repeat), verify no partial data via sqlite MCP on pulled DB.
**Done when:** all green; invariants hold.

### 4.4 [UI] Quick add from unknown barcode
**Tasks:** bottom sheet from sale screen using `ProductService.quickCreate` (name, price, optional cost/qty, barcode prefilled), adds to cart on success; permission: manager+ OR setting "allow cashier quick add" (default on for retail, writes audit).
**Tests:** service tests; widget test of the sheet.
**Done when:** end-to-end works on device.

### 4.5 [UI] Receipts & invoice history
**Tasks:** `ReceiptPdfBuilder` (thermal 80 mm + A4 per `docs/04` §7, Arabic font, RTL), share/print, reprint marked "نسخة", invoices list/detail S12 (filters, day grouping, cashier sees own shift only), invoice detail actions placeholders for return/void.
**Tests:** builder produces non-empty PDF with expected text tokens (decode text or use builder's view-model assertions); list filters/permissions.
**Manual check:** share receipt PDF to WhatsApp on device; verify Arabic shaping visually.
**Done when:** receipts correct and readable.

### 4.6 [THINK][UI] Returns & void
**Tasks:** `InvoiceService.createReturn` (rules §7 incl. proration F5, restock, refund split, ledger when customer) and `voidInvoice` (rules §8); UI S13 + void dialog (reason, manager PIN approval when cashier is logged in — approver flow); invoice detail buttons enabled by rules.
**Tests:** F5, F2 variants (return refund & void affect expected cash correctly), F3 steps 4–5 (ledger), atomicity, permission matrix, exceeding returnable qty, return after shift closed (allowed, affects current shift), void after shift closed (blocked).
**Done when:** green; manual flows verified.

### 4.7 [UI] Low-stock & stock warnings polish
**Tasks:** low-stock badge on Products/More, list filter "نواقص", sale-time warnings (amber line), negative stock indicator; `low_stock_alerts` flag.
**Tests:** query tests; widget test for badge.
**Done when:** verified.

### 4.8 Retail UX walkthrough & polish
**Tasks:** run **QA-Retail** (`docs/06` §6) steps 1–10 on device with the `android` MCP; list friction points; fix: spacing, labels, haptics, speed. Record before/after notes in PROGRESS. Re-verify RTL & font scale.
**Done when:** QA-Retail steps 1–10 pass with no blocking issue; polish items fixed or logged in backlog.

---

## PHASE 5 — Dashboard, count, backup

### 5.1 [THINK] ReportService queries
**Tasks:** period helper (business day rule), queries for all metrics in rules §12 (net sales, counts, cash/credit split, collections, expenses, profit, hourly/daily series, top products, low stock, per-shift table, stock value, receivables if tables have data) as DAO-level aggregate queries with indexes.
**Tests:** F6 exactly; period boundaries with `business_day_start_hour` ≠ 0; voided excluded; empty-period zeros; EXPLAIN QUERY PLAN smoke (no full scans on large tables where avoidable).
**Done when:** green.

### 5.2 [UI] Dashboard
**Tasks:** S16 with period chips, KPI cards, `fl_chart` hourly/daily chart, top products, low stock, shifts table, backup reminder banner (visible when due), permission gating (cashier → "ورديتي").
**Manual check:** numbers equal hand calc for the QA data set.
**Done when:** verified; loads < 1 s on seeded data (record result).

### 5.3 [UI] Z report & day report PDF
**Tasks:** shift report screen + PDF (`docs/04` §7, rules §12), day report PDF (aggregates all shifts), share/print.
**Tests:** report view-model tests (F2/F6 numbers).
**Done when:** PDFs correct and shareable.

### 5.4 [THINK][UI] Stock count (جرد)
**Tasks:** `StockCountService` per rules §11 (start, saveItem with system snapshot, review, uncounted handling, confirm in one transaction, cancel), screens S11 (start, counting with scanner, review, history), report PDF, blind mode flag.
**Tests:** F4 count scenario, uncounted policies, partial counts, permission, atomicity, repeated scan increments.
**Manual check:** count 20 items, confirm, verify stock via sqlite MCP.
**Done when:** green; flow smooth on device.

### 5.5 [UI] End-of-day screen
**Tasks:** S17 checklist with live status (shifts closed, last count date, backup status), actions (close shift, start count, backup now, share day report), reachable from More and via dashboard prompt after closing the last shift.
**Done when:** verified.

### 5.6 [THINK][UI] Backup & restore
**Tasks:** `BackupService` per rules §13 (`VACUUM INTO`, naming, integrity check, share sheet, auto local backups keep 7, last_backup_at, reminders), restore (owner; validation; typed confirmation; pre-restore copy; replace DB safely while closing connections; restart app flow), screen S20.
**Tests:** F9; restore refusal cases; backup during activity doesn't corrupt; pre-restore file exists.
**Manual check:** backup → uninstall → reinstall → restore → numbers equal; test restoring a deliberately corrupted file.
**Done when:** green + manual check done.

---

## PHASE 6 — Release 1 hardening (supermarket pilot)

### 6.1 Seed script, performance, invariants
**Tasks:** debug-only seeding script (10k products / 50k invoices / 300k movements); measure targets (`docs/06` §7); fix with indexes or caches (before freeze); implement the fuzz/invariant test suite (`docs/06` §3) and atomicity matrix (§4) if not already complete.
**Done when:** targets met on a low-end emulator/phone or deviations documented with user-visible impact; fuzz suite green.

### 6.2 Copy, accessibility, empty/error states audit
**Tasks:** review all ARB strings (Arabic wording, plurals), ensure every screen has loading/empty/error states, semantics labels, contrast, font scale 1.3, long names, tablet-size sanity; remove debug menus from release.
**Done when:** checklist (in PROGRESS) complete with screenshots of key screens.

### 6.3 Release build & documentation for the owner
**Tasks:**
- Signing: explain to the user (Arabic, step by step) how to create a keystore and keep it safe; **the user creates it**. Configure `key.properties` (git-ignored) and Gradle signing.
- `flutter build apk --release` (+ per-ABI), install on a real phone, run QA-Retail fully (all 14 steps) in airplane mode.
- Write `docs/USER_GUIDE_AR.md` (cashier quick guide with short steps, screenshots optional) and `docs/INSTALL_AR.md` (how to install APK, enable unknown sources, first-run, backup habit, what to do if the phone is lost).
- Version `0.1.0+1`; show version in About.
**Done when:** signed APK installs and QA-Retail passes; guides written.

### 6.4 Schema freeze & pilot launch
**Tasks:** set `schema_frozen=1`, tag `v0.1.0-pilot1`, record freeze in decisions and schema changelog, from now on migrations only. Prepare `docs/10_PILOT_FEEDBACK.md` usage note. **STOP and tell the user**: install at Client A, observe on day 1, bring feedback; list what to watch (scan speed, confusion points, shift close difference, backup habit).
**Done when:** tag pushed; user informed. **Do not start Phase 7 until the user returns with pilot feedback or explicitly says to continue.**

### 6.5 Pilot feedback triage (when the user returns)
**Tasks:** read `docs/10_PILOT_FEEDBACK.md` (or user's message), classify items: bug / UX / feature / question; fix bugs as `fix` steps (new IDs like 6.5.1) with tests; put features behind flags where client-specific; update backlog and roadmap order if the user re-prioritises.
**Done when:** user-approved list of fixes done; `v0.1.1` tagged if changes shipped (with migrations if schema changed).

---

## PHASE 7 — Customers & credit (Client B foundation; usable by retail with flag)

### 7.1 [UI] Customers CRUD
**Tasks:** `CustomerService` + S14 list/form/detail shell (balance placeholder), search by name/phone, opening balance entry (manager+, ledger `opening_balance`), deactivate rules (rules §9). Quick-create from pickers.
**Tests:** CRUD, opening balance ledger entry, deactivate blocked with non-zero balance.
**Done when:** verified.

### 7.2 [THINK] LedgerService
**Tasks:** balance queries (single/list/with limit info), entries for invoice/return/payment/adjustment/void, FIFO aging calculation (display-only), statement query with running balance and date-range opening balance.
**Tests:** F3 all steps, aging buckets with FIFO example (write one: invoices 300 (40 days old), 200 (10 days old), payment 350 → remaining 150 in 0–30? compute: FIFO pays 300 + 50 of second → remaining 150 from the 10-day invoice → bucket 0–30 = 150), statement running balances, large ledger performance (1,000 entries < 100 ms).
**Done when:** green.

### 7.3 [UI] Credit in checkout
**Tasks:** enable credit/partial in payment sheet (flag-gated), customer picker with balance/limit, `credit_limit_policy` behaviours (warn confirm / block with manager override), update `createSale` flows & tests for credit; return refund split UI with debt reduction.
**Tests:** F3 limit scenario, partial invoice expected-cash, rules for `require_customer_on_credit`, atomicity with ledger write position.
**Manual check:** credit sale and partial sale on device.
**Done when:** green; flows verified.

### 7.4 [UI] Customer payments (سداد)
**Tasks:** payment sheet (full balance chip), `LedgerService.recordPayment` using open shift, payment receipt PDF (80 mm/A4), over-payment confirm, appears in shift expected cash and Z report/dashboard "debt collected".
**Tests:** F2 variant with payment; over-payment → negative balance; no shift → blocked.
**Done when:** green.

### 7.5 [UI] Customer statement
**Tasks:** statement screen + PDF (A4 table with running balance, date range), share.
**Tests:** view-model numbers (F3 timeline).
**Done when:** verified.

### 7.6 [UI] Debts overview
**Tasks:** receivables dashboard (total owed, aging buckets, top debtors, filter "تجاوز الحد"), call/WhatsApp intents to customer phone (optional deep link), included in dashboard cards.
**Tests:** aggregate queries vs fixtures.
**Done when:** verified.

---

## PHASE 8 — Wholesale mode

### 8.1 [UI] Wholesale mode infrastructure
**Tasks:** wholesale preset activation, wholesale bottom navigation (`docs/04` §3), Settings → Features screen (flags with explanations), mode switch with warning/dependency checks (e.g., turning credit off with non-zero balances is refused), price tier setting.
**Tests:** preset application, nav builder per mode/role, flag dependency rules.
**Done when:** switching modes works without restart bugs.

### 8.2 [THINK] Product packages
**Tasks:** `product_packages` CRUD in product form, barcode per package (unique across products), price derivation, stock conversion (base_qty = qty × factor), cart/invoice support for package lines, receipts in packages.
**Tests:** F4 package cases, uniqueness, price derivation rounding, mixed carton + piece in one invoice.
**Done when:** green.

### 8.3 [UI] Wholesale invoice screen
**Tasks:** S6 using the same `CartCalculator`/`InvoiceService`: customer-first flow, search-driven adding, unit/package selector, editable price/discount per line (permission), previous/new balance display, notes, payment types, A4 PDF preview with Share (WhatsApp)/Print.
**Tests:** reuse sale tests with package + wholesale tier; widget test for line editing.
**Manual check:** QA-Wholesale steps 1–3.
**Done when:** verified.

### 8.4 [THINK][UI] Suppliers & goods receipts
**Tasks:** `SupplierService`, `StockReceiptService` (rules §10 incl. cost policy `last`, packages), screens S15/S10, receipts list/detail/PDF, optional "return to supplier" (`purchase_return`) action (manager+).
**Tests:** receipt creates purchase movements & updates cost; package receipts; atomicity; permissions.
**Done when:** green; verified.

### 8.5 [UI] Warehouse screens
**Tasks:** S9 complete for wholesale (stock value, filters, movement ledger per product with running stock, damage/adjustment, count entry points, export stock list CSV/PDF).
**Tests:** valuation & running balance queries.
**Done when:** verified.

### 8.6 [UI] A4 invoice template & sharing polish
**Tasks:** finalize A4 invoice (logo placeholder from settings image? text-only v1), previous/new balance block, signatures, footer; WhatsApp share; consistent numbering; Arabic layout verification on printed preview (render PDF → image check via device).
**Done when:** invoices look professional; verified visually.

### 8.7 [UI] Wholesale reports
**Tasks:** reports listed in rules §12 (sales by customer/product, debts/aging, stock value, receipts summary, profit by product) with date ranges and PDF/CSV export.
**Tests:** query tests against fixtures.
**Done when:** verified.

### 8.8 Wholesale walkthrough & Release 2
**Tasks:** run **QA-Wholesale** (all steps) in airplane mode on device; fix issues; migrations if schema changed after freeze (with tests); update `USER_GUIDE_AR.md` (wholesale section); signed release APK; version `0.2.0`; tag `v0.2.0-pilot2`. **STOP** and tell the user to pilot with Client B (phone), listing what to observe.
**Done when:** QA-Wholesale passes; tag pushed.

### 8.9 Pilot 2 feedback triage
Same procedure as 6.5.

---

## PHASE 9 — Windows (when the wholesaler gets a PC)

### 9.1 Windows target
**Tasks:** `flutter create --platforms windows .`; verify packages work on Windows (drift, printing, share/file_picker); adapt: no camera → rely on keyboard-wedge scanner + search; larger layouts (two-pane lists, wider tables); A4 printing via `printing`; backup/restore with file dialogs; installer/packaging guidance (MSIX or portable zip) and DB location (user's documents/app data).
**Tests:** run unit/DB tests on Windows; manual QA-Wholesale on Windows.
**Done when:** Windows build runs QA-Wholesale.

### 9.2 Phone → PC data move
**Tasks:** verify backup from Android restores on Windows (same schema), document steps in Arabic (send backup via WhatsApp/USB → restore on PC).
**Done when:** verified round trip with sample data.

---

## PHASE 10 — Backlog (do not start without the user's approval)

- Thermal Bluetooth/USB printing (ESC/POS) and cash-drawer kick.
- Supplier payables ledger and supplier statements.
- Weighted-average cost method and profit by batch.
- Multi-device sync (use `uuid` columns): local network or cloud, conflict rules.
- Egyptian Tax Authority e-invoice/e-receipt integration for registered businesses.
- Card/wallet payments recorded as payment methods.
- Database encryption (SQLCipher) and device-level PIN binding.
- Barcode label printing (internal barcodes).
- Customer loyalty/discount tiers; price lists per customer.
- Expiry dates / batch tracking (pharmacy/food).
- Dark theme, tablet landscape layouts, English-first locale polish.
- Client C ordering app (separate repo) reusing product catalog export.

---

## Handling new client requests (any time)

1. Write the request in PROGRESS → Backlog with client name and a one-line value statement.
2. Decide: bug / UX tweak / optional feature (→ **feature flag** with default off) / out of scope (→ Phase 10).
3. If it changes a business rule or the schema, ask the user (AGENTS.md §5), update `docs/03`/`docs/02`, then implement as a numbered step inserted after the current one.
4. Never fork; never hard-code a client's name or behaviour.
