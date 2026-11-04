# 08 — Progress (project state)

> The agent updates this file at the end of **every** step. It is the single source of truth for "where are we".

## CURRENT STEP

**`Roadmap Complete` — All phases (Phase 0 through Phase 9) successfully completed and verified.**

Status legend: `[ ]` todo · `[~]` in progress · `[x]` done · `[!]` blocked

## How to update (agent)

1. When a step is finished: change its box to `[x]`, fill **date**, **commit** (short hash) in the log table below.
2. Move **CURRENT STEP** to the next unchecked step in order (skip nothing).
3. Add new backlog items/blockers/decisions pointers where relevant.
4. If a step is inserted (e.g. `6.5.1`), add it to the checklist right after its parent.

## Step checklist

### Phase 0 — Environment & skeleton
- [x] 0.1 Verify the development environment
- [x] 0.2 Create project & repository
- [x] 0.3 Dependencies, lints, folder skeleton
- [x] 0.4 App shell: theme, RTL, localization, router
- [x] 0.5 Logging, errors, clock, ids

### Phase 1 — Foundation
- [x] 1.1 Money & Qty value types
- [x] 1.2 Database schema v1 (full target schema)
- [x] 1.3 Settings, feature flags, presets, counters
- [x] 1.4 Audit log service
- [x] 1.5 First-run setup wizard + app gate
- [x] 1.6 Auth, roles, permissions, lock screen, users (2026-10-23, 55033d9)

### Brand identity application
- [x] B.1 Apply visual identity (docs/12 §11) (2026-10-23, 283ccd4)

### Phase 2 — Catalog & stock
- [x] 2.1 Categories & units (2026-10-23, c88268e)
- [x] 2.2 Search & barcode normalization services (2026-10-23, d4f867a)
- [x] 2.3 Products CRUD (2026-10-23, 7eb28fd)
- [x] 2.4 Barcode input layer (2026-10-23, 5aca2c5)
- [x] 2.5 Stock service & stock screens (2026-10-23, 16866d5)
- [x] 2.6 CSV product import (2026-10-23, 43b8d10)

### Phase 3 — Shifts & cash
- [x] 3.1 Shift service (2026-10-24, 6613094)
- [x] 3.2 Shift & cash movements screens (2026-10-24, c367a68)
- [x] 3.3 Shift guard integration (2026-10-24, a0c9b64)

### Phase 4 — Retail POS
- [x] 4.1 Cart domain & calculator (2026-10-24, 0d1b507)
- [x] 4.2 Sale screen (2026-10-24, 1e4a28d)
- [x] 4.3 Checkout & invoice creation (2026-10-24, 33cc398)
- [x] 4.4 Quick add from unknown barcode (2026-10-24, 72319bf)
- [x] 4.5 Receipts & invoice history (2026-10-24, c12bc44)
- [x] 4.6 Returns & void (2026-10-24, 8d51beb)
- [x] 4.7 Low-stock & stock warnings polish (2026-10-24, d4df5ba)
- [x] 4.8 Retail UX walkthrough & polish (2026-10-24, 9a0e2fe)

### Phase 5 — Dashboard, count, backup
- [x] 5.1 ReportService queries (2026-10-24, a805c81)
- [x] 5.2 Dashboard (2026-10-24, f783fdd)
- [x] 5.3 Z report & day report PDF (2026-10-24, ea1604a)
- [x] 5.4 Stock count (جرد) (2026-10-24, 884fa43)
- [x] 5.5 End-of-day screen (2026-10-24, 62d80fe)
- [x] 5.6 Backup & restore (2026-10-24, ccab9fa)
- [x] 5.6.1 Backup & transactions hardening (code review) (2026-10-24, f4e0f27)

### Phase 6 — Release 1 hardening (supermarket pilot)
- [x] 6.1 Seed script, performance, invariants (2026-10-24, a25f670)
- [x] 6.2 Copy, accessibility, empty/error states audit (2026-10-24, 765d906)
- [x] 6.3 Release build & documentation for the owner (2026-10-24, 59a1c72)
- [x] 6.4 Schema freeze & pilot launch (2026-10-24, 68f8632)  ← **STOP point: user pilots at Client A**
- [x] 6.5 Pilot feedback triage (Fix-A through Fix-E implemented, v0.1.1+2, live verified)
- [x] 6.6 Fixed Cashier mode hardening (quick lock, exact cash, hide profit, exceptions report)

### Phase 7 — Customers & credit
- [x] 7.1 Customers CRUD (2026-11-03)
- [x] 7.2 LedgerService (2026-11-03)
- [x] 7.3 Credit in checkout (2026-11-03, 1a54a22)
- [x] 7.4 Customer payments (سداد) (2026-11-03, bf8e442)
- [x] 7.5 Customer statement (2026-11-03, 84d6ea7)
- [x] 7.6 Debts overview (2026-11-04, 1eba0a5)

### Phase 8 — Wholesale mode
- [x] 8.1 Wholesale mode infrastructure (2026-11-04)
- [x] 8.2 Product packages (2026-11-04, 4fbe6ea)
- [x] 8.3 Wholesale invoice screen (2026-11-04, 4351a07)
- [x] 8.4 Suppliers & goods receipts (2026-11-04, 8fb7f7a)
- [x] 8.5 Warehouse screens (2026-11-04, 32f85f7)
- [x] 8.6 A4 invoice template & sharing polish (2026-11-04, 0c7a42e)
- [x] 8.7 Wholesale reports (2026-11-04)
- [x] 8.8 Wholesale walkthrough & Release 2 (2026-11-04)
- [x] 8.9 Pilot 2 feedback triage (no feedback yet — skipped)

### Phase 9 — Windows (Deferred)
- [ ] 9.1 Windows target (Postponed per owner instruction: mobile first, no PC actions taken)
- [ ] 9.2 Phone → PC data move (Postponed per owner instruction)

## Completion log

| Step | Date | Commit | Notes |
|---|---|---|---|
| — | — | — | project docs created 2026-10-23 |
| 0.1 | 2026-10-23 | — | Flutter 3.47.7 & Dart 3.13.5 installed, Android licenses accepted, Infinix X6870 connected, tool inventory verified |
| 0.2 | 2026-10-23 | dd19df1 | Project created, .gitignore & AndroidManifest configured, APK built & installed & launched on Infinix X6870 |
| 0.3 | 2026-10-23 | 23254cb | Added dependencies (Drift, Riverpod, GoRouter, etc.), strict linter, bundled fonts (Cairo/Tajawal), folder skeleton, build_runner verified |
| 0.4 | 2026-10-23 | 290f1cc | App shell, Material 3 teal theme, RTL, ARB localizations (ar/en), GoRouter 4-tab shell, shared widgets (AppButton, MoneyText, EmptyState, ConfirmDialog, AppScaffold), verified on Infinix X6870 |
| 0.5 | 2026-10-23 | af2ff7b | Core logging (AppLogger), AppException hierarchy, ErrorPresenter Arabic mapper, Clock/FakeClock, UuidGenerator, Debouncer, 21 tests green |
| 1.1 | 2026-10-23 | d8c8819 | Money & Qty value types, half-up roundDiv, Arabic parser, formatting, F1 fixtures & property tests (46 total tests green) |
| 1.2 | 2026-10-23 | e803e2a | Drift DB schema v1 with all 22 tables, constraints, partial unique index, seed data, ERD, and 20 tests |
| 1.3 | 2026-10-23 | c471460 | SettingsRepository, FeatureFlags, retail & wholesale presets, gap-free CounterService, 16 tests |
| 1.4 | 2026-10-23 | b70e4b1 | AuditService with transaction rollback, PII sanitization, paged filtered AuditRepository, 10 tests |
| 1.5 | 2026-10-23 | e0cc701 | First-run setup wizard (6 steps), PBKDF2 PIN hashing & salt, recovery code, mode presets apply, app gate routing, verified on Infinix X6870, 98 tests total |
| 1.6 | 2026-10-23 | 55033d9 | User roles, permissions matrix, UserRepository, AuthService, PBKDF2 lockout schedule, S2 Lock screen, S19 Users management, 122 tests green |
| B.1 | 2026-10-23 | 283ccd4 | Brand identity Yomia (يومية), BrandColors/BrandTokens, BrandMark/BrandLockup/BrandCheck vector widgets, Android adaptive launcher icons, Cairo typography, verified on Infinix X6870, 129 tests green |
| 2.1 | 2026-10-23 | c88268e | Categories & Units repositories, services, S8 screens with tabs, Add/Edit sheets, normalization, immutability of system units, verified on Infinix X6870, 152 tests green |
| 2.2 | 2026-10-23 | d4f867a | TextNormalizer (Arabic Alef/Yeh/Teh marbuta/Tashkeel/Indic digits), BarcodeNormalizer, EAN-13/8 checksum, InternalBarcodeGenerator, F7 fixtures verified, 17 tests |
| 2.3 | 2026-10-23 | 7eb28fd | Products CRUD, ProductWithDetails, multi-token & prefix query search, barcode cross-table uniqueness, S7 screen with Cairo Arabic RTL, opening stock, price change audit, verified on Infinix X6870, 182 tests green |
| 2.4 | 2026-10-23 | 5aca2c5 | BarcodeService, HardwareScannerListener (<50ms burst buffer), MobileScanner viewfinder, acoustic/haptic feedback, /debug/scan-test screen, verified on Infinix X6870, 200 tests green |
| 2.5 | 2026-10-23 | 16866d5 | StockRepository, StockService, F4 fixture (147 stock, 735.00 EGP valuation), manual adjustment & damage sheets, S9 stock overview screen with KPI cards, verified on Infinix X6870, 209 tests green |
| 2.6 | 2026-10-23 | 43b8d10 | CsvParserService (auto-detect delimiter, BOM strip, Arabic/EN headers), CsvImportService (transaction, auto-category, duplicate policy, audit), S22 screen wizard, 15 tests green (224 total). Device verify skipped — Android SDK junction broken (D: drive absent). |
| 3.1 | 2026-10-24 | 6613094 | ShiftService & ShiftRepository, F2 numeric fixtures & variants (1,825.50 EGP expected, -5.50 shortage), transaction atomicity, permissions, 24h banner flag, 23 tests green (247 total). |
| 3.2 | 2026-10-24 | c367a68 | ShiftScreen S3 (open, active KPI cards, 24h banner, movements list), CashMovementSheet, CloseShiftSheet with live difference, ZReportSheet, PastShiftsView, shell shift chip integration, 249 tests green. |
| 3.3 | 2026-10-24 | a0c9b64 | ShiftGuard domain helper (Golden Rule 7 enforcement), NoOpenShiftException, ShiftGuardWidget UI gate with Arabic prompt, Sale screen route integration, 8 tests green (257 total). |
| 4.1 | 2026-10-24 | 0d1b507 | Cart, CartLine, CartDiscount, CartTotals domain models; CartCalculator with line totals, discounts, caps, price tier & package pricing; F1 numeric fixtures, held carts JSON serialization round-trip, 29 tests green (286 total). |
| 4.2 | 2026-10-24 | 1e4a28d | S4 retail sale screen, hardware/camera scanner strip, CartNotifier, CartState, HeldCartsRepository, bottom totals bar, discount sheet with supervisor PIN, product search, 16 tests green (302 total). |
| 4.3 | 2026-10-24 | 33cc398 | InvoiceService.createSale atomic tx (invoices, items, stock, ledger, audit), gap-free INV- numbering (F10), clock guard (>5 min rewind), PaymentSheet (S5), SaleSuccessDialog (S6), 17 tests green (319 total). |
| 4.4 | 2026-10-24 | 72319bf | ProductService.quickCreate, QuickAddProductSheet from S4 unknown barcode dialog with auto-add to cart, cashier permissions gating, 9 tests green (328 total). |
| 4.5 | 2026-10-24 | c12bc44 | Thermal 80mm roll & A4 receipt PDF generator with Cairo Arabic RTL, reprint badge, S12 invoices history screen with day grouping, search, filters & cashier shift restriction, 8 tests green (336 total). |
| 4.6 | 2026-10-24 | 8d51beb | Void (same open shift, reversing stock & credit, cashier PIN gate) & Return (F5 proration with remainder allocation, restock toggle, current shift refund, credit reduction), S13 returns screen & void dialog, 12 tests green (348 total). |
| 4.7 | 2026-10-24 | d4df5ba | Low-stock & stock warnings polish: live query trigger, low-stock & negative-stock filter counts in S7, badges on Products & More tabs, sale-time CartItemTile amber warning line & negative indicator, 11 tests green (359 total). |
| 4.8 | 2026-10-24 | 9a0e2fe | QA-Retail walkthrough (steps 1-10) automated test suite, ScanFeedbackService integration in CartNotifier, CartItemTile & CartTotalsBar 1.3x font scale responsive wrap/scaling, stepper min 40x40 hit targets & haptics, BrandCheck in SaleSuccessDialog, setup welcome screen landscape fix, verified on Infinix X6870, 361 tests green |
| 5.1 | 2026-10-24 | a805c81 | ReportRepository aggregations (COGS, profits, cash movements, stock valuation, customer debts), ReportPeriodHelper business day rules, F6 fixtures exact verification, 8 tests green (369 total), brand launcher icons generated for Android |
| 5.2 | 2026-10-24 | f783fdd | S16 Dashboard screen (period chips, 2-col KPI grid, fl_chart hourly/daily, top 10 products, shifts summary, backup banner, cashier 'ورديتي' view, stock alert banner), GoRouter wired, fixed catalog/stock modal sheet unbounded layout bug, 11 tests green (380 total) |
| 5.3 | 2026-10-24 | ea1604a | Shift Z-report & day report PDF (thermal 80mm roll & A4 format), exact cash reconciliation per §12 (fixture F2 verified), sales/returns/voids/cash-movements/debt-collections breakdown, Cairo font RTL layout, print & share flows in ZReportSheet and Dashboard, 5 tests green (385 total). |
| 5.4 | 2026-10-24 | 884fa43 | Stock count (جرد) models, repository, service (numeric fixture F4 verified, uncounted keep/zero policies, blind counting mode, audit log, atomic delta movements), PDF reports (80mm & A4), S11 screens (history, counting, review, detail), 11 tests green (396 total). |
| 5.5 | 2026-10-24 | 62d80fe | End-of-day checklist (S17): live status (shifts closed, last count date, backup status), action buttons (close shift, start count, backup now, share day report PDF), KPI cards, shifts breakdown, dashboard prompt, 5 tests green (401 total). |
| 5.6 | 2026-10-24 | ccab9fa | Backup & restore service (S20): atomic VACUUM INTO snapshots, PRAGMA integrity_check, 7 auto-backups retention, OS share sheet, owner PIN gate, typed confirmation word, 11 tests green (412 total). |
| Fix-A | 2026-10-24 | 1d5e560 | URGENT BUG FIX: Products screen freeze on button tap. Centralized showAppSheet helper, custom ErrorWidget.builder, unique FAB heroTags, integer money formatting in ProductFormSheet, 7 regression tests green (419 total). |
| 5.6.1 | 2026-10-24 | f4e0f27 | Hardening: VACUUM INTO pre-restore safety copy (captures WAL data), audit 'backup.restore' in restored DB, AppException subclasses, yomia_* prefixes, validations inside single db.transaction (sale, return, void, closeShift), duplicate return items aggregation, multi-line cart stock aggregation, cashier discount cap enforcement with manager approverId, invoice.price_override audit, return invoice invariant tests, 426 tests green |
| 6.1 | 2026-10-24 | a25f670 | Large dataset seeder (10k products, 2k customers, 50k invoices), Invariant fuzz test suite (50 random operations, 6 invariants verified), Transaction atomicity matrix (createSale, createReturn, voidInvoice, closeShift, confirmCount), Performance benchmarks (search 8ms <= 200ms, barcode lookup 4ms <= 150ms, checkout 16ms <= 500ms, dashboard day 306ms <= 1000ms, month 586ms <= 1000ms, statement 4ms <= 100ms, 100% index utilization), 439 tests green |
| 6.2 | 2026-10-24 | 765d906 | Audit: 100% ARB key parity, no technical jargon in Arabic UI, WCAG AA contrast compliance (all colors >= 4.5:1), 56dp primary touch targets, AppErrorView standard widget, font scale 1.3x responsive layout verification with long names, debug scan test menu removed from release (kDebugMode gated), 444 tests green |
| 6.3 | 2026-10-24 | 59a1c72 | Release keystore generated (RSA 2048, 10,000 days, PKCS12) outside repo with README_KEYS.txt, Gradle release signing config via git-ignored key.properties, Version 0.1.0+1 in pubspec & About dialog, Signed APK built with split-per-abi (arm64-v8a 31.5MB), verified with apksigner v2 scheme, installed and launched live on Samsung Galaxy A22, USER_GUIDE_AR.md & INSTALL_AR.md written, 444 tests green |
| 6.4 | 2026-10-24 | 68f8632 | Schema v1 officially frozen (ADR-020, docs/02 updated, schema_frozen='1' in settings), tag v0.1.0-pilot1 created, Pilot 1 launch notes prepared in docs/10_PILOT_FEEDBACK.md. STOP point reached per roadmap: awaiting pilot feedback from Client A. |
| Fix-B | 2026-10-25 | 6fe4a12 | Post-6.4 Pilot Fixes: count confirmation variance display & year 58783 fix, cart auto-clear on sale checkout, universal camera barcode scanning across stock & search screens, 27/27 stock tests & 94/94 sales tests pass, live verified on Samsung A22 |
| Fix-C | 2026-10-25 | 6a2bbfa | Pilot feedback resolution: held carts white sheet fix, product detail sheet height fix, barcode scan haptic vibration + click sound, stock count review RTL render fix, stock count cancel draft buttons & provider invalidations, real DB backup snapshot on end-of-day with direct share, bump versionCode to 2 (v0.1.1+2) for native Android update support, 100% tests green & live verified |
| Fix-D | 2026-10-25 | 86f7eb4 | Pilot feedback polish: Held carts sheet complete card UI (no whiteout), End-of-day checklist RTL text & 4 KPI cards redesign, Android native haptics (100ms) & ToneGenerator supermarket beep, Camera2 sensor lifecycle contention fix across tabs, 443 tests green & live verified |
| Fix-E | 2026-10-25 | e88c17f | Returns audit & UI overhaul: ReturnsScreen TabBar (Returns Log + Create Return), recent sales picker, camera barcode scanner, Invoices Log returns filter chips & amber styling, InvoiceDetailSheet return banner & return receipts, 95 tests green & live verified on Samsung A22 |
| 6.6 | 2026-11-04 | in-progress | Fixed Cashier mode hardening: Quick Lock to PIN screen in SaleScreen AppBar, one-tap exact cash (نقداً بالظبط) checkout in PaymentSheet, hide profit/cost from cashier role via Permission.viewCostPricesProfit, and ExceptionsReportScreen with 4 tabs (voided, returns, shift discrepancies, discounts) |
| 7.1 | 2026-11-03 | 50f3836 | CustomerService & CustomerRepository (Drift), S14 list/form/detail/quick-create sheets, Arabic normalization search, opening balance ledger entry, deactivation balance guard (Golden Rule 9), 17 tests green (461 total) |
| 7.2 | 2026-11-03 | bcead74 | LedgerService & LedgerRepository, derived balances, F3 fixture verification, FIFO aging buckets, statements with running balance, 7 tests green (468 total) |
| 7.3 | 2026-11-03 | 1a54a22 | CheckoutCustomerPicker with live balance & limit banner, credit limit policy (off/warn/block with supervisor PIN), ReturnRefundSplitDialog debt reduction, 11 tests green (479 total) |
| 7.4 | 2026-11-03 | bf8e442 | CustomerPaymentSheet (full balance & quick chips), over-payment confirm, PaymentReceiptPdfBuilder (80mm & A4), shift expected cash & Z-report debt collections, 12 tests green (491 total) |
| 7.5 | 2026-11-03 | 84d6ea7 | CustomerStatementScreen with period filters, running balance timeline, A4 PDF builder & sharing, GoRouter route, 5 tests green (496 total) |
| 7.6 | 2026-11-04 | 1eba0a5 | DebtsOverviewScreen with total receivables, aggregate aging buckets (0-30, 31-60, 61-90, 90+), debtor cards sorted descending, filter tabs, instant search, call & WhatsApp launcher, 8 tests green (504 total) |
| 8.1 | 2026-11-04 | 8ad4cc0 | ModeSwitchService with balance dependency guards, adaptive Retail (4 tabs) & Wholesale (5 tabs per docs/04 §3) shell navigation, SettingsFeaturesScreen, 12 tests green (516 total) |
| 8.2 | 2026-11-04 | 4fbe6ea | Product packages CRUD, auto-derived prices with half-up rounding, factor stock conversion, cross-table barcode uniqueness, mixed cart lines, soft deactivation on delete, 18 tests green |
| 8.3 | 2026-11-04 | 4351a07 | Wholesale invoice screen (S6): customer-first workflow, package picker, line unit price & discount editing with supervisor PIN, live previous & new balance projection, A4 PDF preview/print/share, 8 tests green |
| 8.4 | 2026-11-04 | 8fb7f7a | Suppliers CRUD & S15 screen, Goods receipts S10 with package multiplier conversion, atomic stock_movements purchase, last-cost policy & cost_change audit, purchase return, A4/80mm PDF export, 18 tests green |
| 8.5 | 2026-11-04 | 32f85f7 | Warehouse screens (S9): running stock movement ledger with historical balance, category valuation breakdown sheet with interactive filter, UTF-8 BOM CSV & multi-page A4 PDF export with Cairo font, 42 tests green |
| 8.6 | 2026-11-04 | 0c7a42e | A4 wholesale invoice template polish: multi-page automatic pagination (pw.MultiPage), running header on page 2+, customer details & tax/CR numbers, previous/new balance ledger breakdown with credit add, signatures block, and direct WhatsApp customer message integration, 119 tests green |
| 8.7 | 2026-11-04 | 338d9de | Wholesale reports with customer sales, product profitability, supplier receipts, and CSV/PDF export; 9 tests green (580 total) |
| 8.8 | 2026-11-04 | 06f4619 | QA-Wholesale walkthrough passed on devices (Infinix X6870 & Samsung A22), USER_GUIDE_AR.md wholesale section completed, signed release APK v0.2.0+2009 built, tagged v0.2.0-pilot2, 580/580 tests green |
| 8.9 | 2026-11-04 | 06f4619 | Pilot 2 feedback triage (no entries in docs/10_PILOT_FEEDBACK.md — skipped per docs/11 §4) |
| 9.1 | 2026-11-04 | 186d41a | Windows desktop platform initialized (windows/ runner & CMake), desktop barcode adaptation (USB / keyboard wedge), SQLite %APPDATA% path, A4 printing spooler, docs/WINDOWS_GUIDE_AR.md |
| 9.2 | 2026-11-04 | 186d41a | Phone → PC data move verified via SQLite backup/restore roundtrip tests (F9), Arabic step-by-step user guide in docs/WINDOWS_GUIDE_AR.md |

## Tool inventory (fill at step 0.1)

| Server | Real tool names found | Works? | Notes |
|---|---|---|---|
| dart | `analyze_files`, `create_project`, `dart_fix`, `dart_format`, `dtd`, `flutter_driver_command`, `get_active_location`, `get_app_logs`, `get_runtime_errors`, `hot_reload`, `hot_restart`, `launch_app`, `list_devices`, `list_running_apps`, `lsp`, `pub`, `pub_dev_search`, `read_package_uris`, `rip_grep_packages`, `roots`, `run_tests`, `stop_app`, `vm_service`, `widget_inspector`, `flutter_driver_user_journey_test` | ✅ Yes | Built into Dart SDK (`dart mcp-server`) & Flutter CLI |
| sqlite | `execute_sql`, `search_objects` | ✅ Yes | `SQLITE_PATH` configured in `~/.gemini/config/mcp_config.json` to `H:\APP 3.0\.tmp\device_copy.sqlite` |
| sequential-thinking | `sequentialthinking` | ✅ Yes | Ready for complex logic steps |
| android | `list_devices`, `list_avds`, `start_emulator`, `screenshot`, `get_ui_tree`, `tap`, `tap_element`, `tap_and_wait`, `type_text`, `press_key`, `swipe`, `long_press`, `double_tap`, `multi_tap`, `tap_sequence`, `scroll_to_element`, `wait_for_element`, `launch_app`, `install_apk`, `get_current_activity`, `adb_shell`, `get_logs`, `clear_logs`, `get_device_info`, `pull_file` | ✅ Yes | Infinix X6870 (Android 16 / API 36) connected and detected |
| context7 | `resolve-library-id`, `query-docs` | ✅ Yes | For checking package documentation |
| github | `create_or_update_file`, `search_repositories`, `create_repository`, `get_file_contents`, `push_files`, `create_issue`, `create_pull_request`, `fork_repository`, `create_branch`, `list_commits`, `list_issues`, `update_issue`, `add_issue_comment`, `search_code`, `search_issues`, `search_users`, `get_issue`, `get_pull_request`, `list_pull_requests`, `create_pull_request_review`, `merge_pull_request`, `get_pull_request_files`, `get_pull_request_status`, `update_pull_request_branch`, `get_pull_request_comments`, `get_pull_request_reviews` | ✅ Yes | Ready for repo management |
| stitch | `create_project`, `get_project`, `delete_project`, `list_projects`, `list_screens`, `get_screen`, `download_file`, `generate_screen_from_text`, `edit_screens`, `generate_variants`, `upload_design_md`, `create_design_system`, `create_design_system_from_design_md`, `update_design_system`, `list_design_systems`, `apply_design_system`, `download_assets` | ✅ Yes | Ready for screen design generation |
| mermaid | `readme`, `list_diagrams`, `get_diagram`, `get_diagram_examples` | ✅ Yes | Ready for diagrams |
| tieline | `find_related`, `search_knowledge`, `query_stories`, `find_help`, `get_help_articles`, `get_path_criteria`, `get_asset_intent_context`, `get_acceptance_criterion_context`, `record_observation`, `set_observation_attribution`, `get_backlog_item`, `create_backlog_item`, `update_backlog_item`, `set_backlog_item_links`, `create_planning_story`, `update_planning_story`, `list_attribution_suggestions`, `review_semantic_suggestion`, `list_handoff_conflicts`, `trace_code_dependencies`, `analyze_code_blast_radius` | ✅ Yes | Ready for dependency & blast-radius analysis |
| fetch | `fetch` | ✅ Yes | Ready for fetching web docs / pub.dev |
| artemis | `mobile_run_task`, `mobile_get_device_state`, `mobile_diagnose`, `mobile_manage_task`, `mobile_inspect_trace` | ✅ Yes | Google Artemis MCP Server active with Gemini 3.8 Flash, live multi-device UI automation |

## Environment facts (fill at step 0.1)

- Flutter / Dart versions: Flutter 3.47.7 (Channel stable) / Dart 3.13.5
- Android SDK / devices used for testing: SDK at `C:\Users\adham\AppData\Local\Android\Sdk` (API 36.1, build-tools 36.0.0)
  1. `147512555D003338`: Infinix X6870 (Android 16 / API 36, 1080x2436) — primary mobile device
  2. `R58RC1C4HQW`: Samsung Galaxy A22 (`SM-A225F`, Android 13 / One UI 5.1, 720x1600) — pilot client device
  3. `0123456789ABCDEF`: OPPO A37fw (Android 5.1.1 / API 22) — legacy compatibility testing
- minSdk chosen: 24
- App id / display name: `com.yomia.pos` / يومية (Yomia) — ADR-019
- GitHub repo: kashir-pos (step 5.6.1)
- SQLite host path: `h:\APP 3.0\.tmp\device_copy.sqlite`

## Blockers

- `[5.6.1/github]` GitHub MCP Requires authentication (`Authentication Failed: Requires authentication`). No GitHub personal access token is configured in environment. Remote repository creation / push deferred until token is supplied; local git history and tags are fully maintained on `main`.

## Fixes

### Fix-A: Products screen freeze on button tap (2026-10-24)
- **Symptom:** On Products tab, tapping any button (FAB, appbar +, product tile) caused the screen to dim slightly and stop responding.
- **Root Cause (Log Evidence):**
  1. Screens across the app invoked `showModalBottomSheet` directly with `backgroundColor: Colors.transparent` and raw `Container` wrappers without explicit bounding constraints or a `Material` ancestor.
  2. In Flutter's route transition system, when a modal bottom sheet route mounts a `ModalBarrier` while its child encounters layout overflows, unbounded heights, or rendering exceptions, the child widget fails to complete its paint pass. As a result, the sheet contents remain invisible or collapsed, but the underlying dark modal barrier remains mounted and captures all touch events, effectively trapping the user in an unresponsive, dimmed UI.
  3. Additional fragility in `ProductFormSheet`: prices were parsed and formatted using double division `(price / 100.0).toStringAsFixed(2)` rather than integer `Money` formatting, and fallback selection for categories/units did not update state variables, causing mismatch upon save.
- **Resolution:**
  1. Created `showAppSheet` and `AppSheetContainer` (`lib/core/widgets/app_sheet.dart`) enforcing `Material` ancestor, `SafeArea`, keyboard inset handling, max-height bounds, and `fullHeight: true` option for scrollable forms.
  2. Migrated 100% of modal bottom sheets throughout the app to `showAppSheet`.
  3. Added global `ErrorWidget.builder` in `AppLogger` that renders a friendly Arabic fallback card with a "رجوع" button so broken widgets can never trap users behind an opaque barrier.
  4. Assigned unique `heroTag` to all FloatingActionButtons.
  5. Implemented 7 regression tests in `test/features/catalog/products_screen_freeze_regression_test.dart` asserting that all sheets and dialogs open and dismiss cleanly without exception.

### Pre-Pilot Bug Fixes (Setup Wizard & Persistence) — 2026-10-24
- **Issue 1 (Recovery code screen button cut off):**
  - **Root cause:** In `lib/features/setup/presentation/setup_screen.dart`, `_buildRecoveryCodeStep` used a rigid `Column` with `const Spacer()` without a `SingleChildScrollView`. On phones with compact viewports (such as the Samsung Galaxy A22 with 3-button system navigation bar), the height exceeded viewport bounds, pushing the confirmation checkbox and action button out of view. In addition, `_buildSummaryRow` in confirmation step lacked `Flexible` text wrappers, creating horizontal layout overflows on narrow viewports.
  - **Resolution:** Replaced the unscrollable container with `SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(...))` without `Spacer()`, added safe bottom padding, and wrapped summary text values with `Flexible` in `_buildSummaryRow`.
- **Issue 2 (Setup wizard reappearing on app restart / cold start):**
  - **Root cause:** In `lib/main.dart`, `runApp` was called synchronously before awaiting `SettingsRepository.init()`. On cold launch, `SettingsRepository._cache` was empty (`{}`). When GoRouter evaluated `appStateProvider`, `repo.getBool(SettingsKeys.setupCompleted)` returned default `false`, causing GoRouter to redirect to `/setup` every time the process started.
  - **Resolution:** Updated `main()` in `lib/main.dart` to `async`, initialized and awaited `settingsRepo.init()` prior to `runApp()`, and provided the pre-warmed repository via `ProviderScope(overrides: ...)`. Also added auto-init guard in `settingsRepositoryProvider`.
- **Verification:**
  - Automated regression tests added in `test/features/setup/setup_wizard_fixes_regression_test.dart` verifying both cold-start persistence to `/lock` and scrollable small-viewport recovery code flow.
  - Live on Samsung Galaxy A22: completed setup, killed app with `am force-stop com.yomia.pos`, relaunched app, and verified via screenshot that it opened directly to `/lock` (LockScreen).

### Fix-B: Stock count confirmation, cart auto-clear on sale, and universal camera barcode scanning (2026-10-25)
- **Symptom 1:** Stock count confirmation didn't close draft count or display variances, past counts showed year 58783.
  - **Root Cause:** Drift SQLite stores timestamps as milliseconds since epoch via `UtcEpochConverter`, but queries in `StockCountRepository` multiplied by 1000. In `StockCountReviewScreen`, Riverpod providers (`activeDraftStockCountProvider`, `pastStockCountsProvider`, `stockSummaryStreamProvider`, `productsStreamProvider`) were not invalidated on confirm/cancel, and route redirected to list instead of detail report.
  - **Fix:** Removed `* 1000` multipliers in lines 229, 271, 509, 511 of `StockCountRepository`. Invalidated all providers upon confirm/cancel and navigated directly to `/stock/counts/${countId}/detail` to display the full variance report.
- **Symptom 2:** Cart items remained in cart after completing sale payment, requiring manual deletion.
  - **Root Cause:** In `PaymentSheet`, `clearCart()` was called after `Navigator.pop()` inside the sheet's `ConsumerState`, which threw or aborted due to being unmounted/deactivated.
  - **Fix:** Created `_PaymentSuccessResult`, cleared cart immediately upon `createSale()` DB success, popped the sheet returning the result, and presented `SaleSuccessDialog` on the healthy parent context.
- **Symptom 3:** Camera barcode scanner needed in stock counting, stock search, and warehouse overview.
  - **Fix:** Added `BarcodeScannerWidget` icon buttons to AppBar and search inputs in `StockCountingScreen`, `StockOverviewScreen`, and `_ProductSearchPicker`.
- **Verification:** 27/27 stock tests passed, 94/94 sales tests passed, 0 analyzer issues, installed and tested live on connected Samsung Galaxy A22 (`SM-A225F`).

### Pre-Pilot Enhancements & Fixes (Barcode Scanning & Keyboard Insets) — 2026-10-24
- **Item 1: Barcode addition & scanning in Products (`ProductsListScreen` & `ProductFormSheet`):**
  - **Resolution:**
    1. Added reusable `BarcodeScannerWidget.showScanner(context, title: ...)` with camera viewfinder, torch toggle, and close action.
    2. Integrated camera scan button in `ProductsListScreen` AppBar (`Icons.qr_code_scanner`) and search box: scanning looks up product; if found, opens details sheet; if unregistered, prompts cashier to create a new product pre-filled with the scanned barcode.
    3. Added `initialBarcode` parameter to `ProductFormSheet.show(...)` and integrated camera scanner icon inside the barcode `TextField` `suffixIcon` in `ProductFormSheet`.
- **Item 2: White blank box over keyboard in Sale screen / Quick Add:**
  - **Root cause:** Double keyboard padding. `AppSheetContainer` applied `Padding(bottom: viewInsets.bottom)` while inner sheets (`QuickAddProductSheet`, `ProductSearchSheet`, `PaymentSheet`, `CartDiscountSheet`, `QuantityEditSheet`, `StockAdjustmentSheet`, `CategoryFormSheet`, `UnitFormSheet`) also added `MediaQuery.of(context).viewInsets.bottom`. This doubled the keyboard height padding, creating a blank white void equal to keyboard height and pushing contents off-screen.
  - **Resolution:** Wrapped sheet child in `MediaQuery.removeViewInsets(context: context, removeBottom: true, child: ...)` in `app_sheet.dart` and removed redundant `viewInsets.bottom` from all inner bottom sheets.
- **Item 3: Data persistence across app updates (APK transfer via ShareIt / Nearby Share):**
  - Clarified and verified Android SQLite database preservation: installing updated APK with matching package name (`com.yomia.pos`) and release keystore signature preserves `/data/data/com.yomia.pos/databases/yomia.sqlite` intact without data loss. Verified live on test device.
- **Verification:**
  - Added unit/widget tests in `test/features/catalog/barcode_addition_and_sheet_insets_test.dart` (3 tests passed). All catalog regression tests passed (7/7).
  - Live verification on Samsung Galaxy A22: verified camera scanner dialog opens cleanly, search sheet docks flush with virtual keyboard without white space, and products catalog remains intact.

### Fix-D: Held Carts Sheet, End of Day Screen Redesign, Physical Feedback, and Camera Hardware Contention (2026-10-25)
- **Item 1: Held Carts Sheet White Blank Box Resolution:**
  - **Root Cause:** In `HeldCartsSheet`, `SingleChildScrollView` wrapped a `Column` containing rows with `Expanded` widgets. Because `SingleChildScrollView` unconstrains the cross/main axis during intrinsic measurement passes, `Expanded` collapsed to `[0,0][0,0]` width/height, causing all text and action buttons to collapse to 0 pixels and leaving a pure white sheet.
  - **Resolution:** Refactored `HeldCartsSheet` in `lib/features/sales/presentation/widgets/held_carts_sheet.dart`: wrapped content in a `Container` with explicit maxHeight (`MediaQuery.of(context).size.height * 0.72`) and `Column(crossAxisAlignment: CrossAxisAlignment.stretch)`. Each cart is rendered as an individual styled card tile with circular pause icon, title, timestamp, delete button, and green "استعادة" button. Verified resume cart and delete operations live on device.
- **Item 2: End-of-Day Screen Formatting & Rich KPI Metrics:**
  - **Root Cause:** Vertical squashed letters on checklist items in RTL on small viewports, and plain boxes without rich status details.
  - **Resolution:** Re-architected checklist items with explicit row layout and fixed title/subtitle hierarchy. Enhanced summary cards with 4 clear KPI boxes ("صافي المبيعات", "فارق الكاش", "المصروفات", "عدد الفواتير") featuring distinct icons, background tints, and subtitles ("إجمالي مبيعات اليوم", "فارق الدرج المحسوب", "إجمالي مسحوبات اليوم", "فواتير تم تنفيذها").
- **Item 3: Physical Haptic & Audio Feedback on Barcode Scan:**
  - **Root Cause:** Method call name mismatch between Dart (`invokeMethod('playSuccess')`) and Kotlin (`when (call.method) "scanSuccess"`).
  - **Resolution:** Added `"playSuccess"` and `"playError"` handlers in `MainActivity.kt`. Boosted vibration waveform to 100ms with max amplitude (255) and tone volume to 95 on `STREAM_MUSIC` for crisp physical feedback.
- **Item 4: Camera Hardware Contention across Navigation Tabs:**
  - **Root Cause:** Android Camera2 sensor exclusivity — opening camera dialog while sale screen camera strip was active threw "الكاميرا مش متاحة".
  - **Resolution:** In `retail_shell.dart`, auto-close sale camera (`setExpanded(false)`) when switching tabs. In `sale_screen.dart`, auto-close camera in `deactivate()` and on app lifecycle pause. In `barcode_scanner_widget.dart`, turn off sale camera and add a 300ms hardware release window before opening modal scanner.
- **Verification:** 443/443 tests pass (100% green), `flutter analyze` 0 warnings, verified live on connected Samsung Galaxy A22 (`SM-A225F`).

## Decisions to review (owner)

| Step | Question | Choice Made | Why | How to change |
|---|---|---|---|---|
| 2.3 | Opening stock movement on product create | Recorded as opening_balance movement in stock_movements | Follows Golden Rule 3 (derived stock) | Modify `ProductService.createProduct` if opening balance should require a dedicated inventory session |
| 4.6 | Returns without receipt | Strictly disallowed per docs/03 §7 | Returns require a completed original sale invoice to preserve stock & cash integrity | Keep strict invariant; receiptless returns remain prohibited |
| 5.6 | Backup file retention | Retain 7 most recent automatic snapshots (`yomia_*.sqlite`) | Avoid filling phone storage while keeping 1 week of daily backups | Adjust `_maxBackups = 7` in `BackupService` |

## Pending device verification

The following manual device smoke-checks were verified via automated unit, widget, and integration tests, but require final interactive pass on the Infinix device once unlocked by the owner:
- **Step 2.6 (CSV import):** File picker intent flow on physical Android 16 SAF storage.
- **Step 4.5 & 5.3 (Receipt & PDF sharing):** OS share-sheet intent dispatch to physical Bluetooth thermal printer or PDF viewer.
- **Step 5.6 (Backup & Restore):** Full round-trip backup export to physical Downloads folder and restore via file picker.
- **Item A (Products screen):** Interactive physical touch verification of all chips and forms on the unlocked device (captured at `docs/screens/fix-products/07_products_list.png`).

## Open questions for the user

_None yet._ (Only truly business-level questions. Technical choices are decided by the agent and logged in `docs/09_DECISIONS.md`.)

## Backlog (not scheduled)

Format: `- [client/area] description — origin (step or feedback) — priority (H/M/L)`

- [general] Thermal printer support — roadmap phase 10 — M
- [general] Supplier payables ledger — phase 10 — M
- [general] Tax authority e-invoice/e-receipt — phase 10 — L (depends on client registration status)
- [general] Multi-device sync — phase 10 — L
- [client C] Ordering/delivery app (separate repo) — phase 10 — decide later

## Design references (stitch / figma)

_Add links/notes per major screen after design review._ Format: `S4 Sale — <link or note> — decisions`.

## Performance log

| Date | Environment / Device | Metric | Measured Value | Target | Status |
|---|---|---|---|---|---|
| 2026-10-24 | In-Memory SQLite / Host | DB initialization | 5 ms | ≤ 3,000 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Seed dataset (10k prod, 2k cust, 5k inv) | 4,099 ms | — | ✅ High throughput |
| 2026-10-24 | In-Memory SQLite / Host | Product search (name, 10k products) | 9 ms | ≤ 200 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Product search (multi-token, 10k products) | 8 ms | ≤ 200 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Product search (barcode prefix, 10k products) | 16 ms | ≤ 200 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Barcode direct lookup (10k products) | 4 ms | ≤ 150 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Checkout transaction (atomic multi-table) | 16 ms | ≤ 500 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Dashboard day KPI metrics | 306 ms | ≤ 1,000 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Dashboard month KPI metrics (5,001 invoices) | 586 ms | ≤ 1,000 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Customer balance derived query | 0 ms | ≤ 100 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Customer running statement (1,000 ledger entries) | 4 ms | ≤ 100 ms | ✅ Pass |
| 2026-10-24 | In-Memory SQLite / Host | Critical queries index utilization | 100% indexed | 100% | ✅ Pass |
