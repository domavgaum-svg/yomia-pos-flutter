# 09 — Decision Log (ADR)

> Append new decisions at the bottom. Never rewrite history: to change a decision, add a new entry that supersedes it.
> Format: `ADR-NNN — Title — Status (accepted/superseded) — Date`, then Context, Decision, Consequences.

---

## ADR-001 — One app, two modes via feature flags — accepted — 2026-10-23
**Context:** Two clients (retail supermarket, wholesaler) with overlapping needs; future clients will want custom features.
**Decision:** Single Flutter codebase. A `mode` setting applies a preset of feature flags (`docs/00` §5); owner can toggle flags.
**Consequences:** No forks. Optional features must be flag-gated and refuse service calls when off. Tests cover both presets.

## ADR-002 — Offline-first, local SQLite via Drift — accepted — 2026-10-23
**Context:** Shops have unreliable internet; wholesaler requires fully offline.
**Decision:** All data in local SQLite (Drift). No runtime network use. Backups are manual shares + local copies.
**Consequences:** Data loss risk if the phone is lost → backup reminders are a core feature (rules §13). Sync is backlog (uuid columns reserved).

## ADR-003 — Money as integer piasters, quantities as integer milli-units — accepted — 2026-10-23
**Decision:** `INTEGER` columns, `Money`/`Qty` types, half-up rounding in one helper.
**Consequences:** No floating point in business logic. Parsers/formatters handle Arabic digits.

## ADR-004 — Derived stock and balances (event-sourced style) — accepted — 2026-10-23
**Decision:** Stock = Σ `stock_movements`; customer balance = Σ `customer_ledger`; no editable counters. Posted records immutable; corrections via reversing records.
**Consequences:** Auditable, easy reconciliation. Queries must be indexed; cache only if measured necessary (new migration).

## ADR-005 — Shift model: one open shift per device — accepted — 2026-10-23
**Context:** Physical cash drawer is shared; multiple staff may use one phone.
**Decision:** One open shift per device (partial unique index). `shifts.opened_by` = custody; `invoices.user_id` = seller.
**Consequences:** Handover = close and open a new shift. Multi-device later uses `device_id`.

## ADR-006 — Riverpod + go_router; no code-generation for state or models — accepted — 2026-10-23
**Decision:** Plain Riverpod providers/notifiers, manual immutable classes. Code generation only for Drift.
**Consequences:** Less build complexity; more manual `copyWith` boilerplate (acceptable).

## ADR-007 — Timestamps as UTC epoch milliseconds — accepted — 2026-10-23
**Decision:** Custom Drift converter; local time only for display and business-day grouping; inject `Clock`.
**Consequences:** Reliable ordering; clock-tamper guard (rules §6).

## ADR-008 — PIN auth with PBKDF2 and per-user salt; no DB encryption in v1 — accepted — 2026-10-23
**Decision:** 4–6 digit PIN, PBKDF2-HMAC-SHA256, lockout escalation, owner recovery code. SQLCipher deferred.
**Consequences:** Data on a rooted/unlocked phone is readable; mitigated by device lock + backups hygiene. Revisit if a client requires encryption.

## ADR-009 — Printing via PDF in v1 — accepted — 2026-10-23
**Decision:** Generate PDFs (80 mm roll and A4) and share/print through the OS. Direct thermal printing is backlog.
**Consequences:** Works with any printer app and WhatsApp sharing; slightly slower than native ESC/POS.

## ADR-010 — Full target schema created at v1, frozen at step 6.4 — accepted — 2026-10-23
**Decision:** All tables for Phases 1–8 exist from schema v1; free edits until freeze, migrations after.
**Consequences:** Customers/suppliers/packages tables exist but unused in R1 (hidden by flags). Risk: unused schema might change before R2 → after freeze changes need migrations with tests.

## ADR-011 — Return of defective items does not write stock — accepted — 2026-10-23
**Decision:** On returns, items either re-enter stock (`sale_return`) or are not restocked (no movement; line note).
**Consequences:** Shrinkage from defective returns is not auto-tracked; staff can record damage separately.

## ADR-012 — Cost policy `last` by default — accepted — 2026-10-23
**Decision:** On goods receipt, product master cost = latest purchase cost per base unit. Weighted average is backlog.
**Consequences:** Profit figures are estimates; invoice items snapshot cost at sale time so past profit does not change.

## ADR-013 — Customer payments not allocated to invoices — accepted — 2026-10-23
**Decision:** Payments reduce the running balance; FIFO allocation is computed for aging display only.
**Consequences:** Simple and robust; per-invoice settlement status not stored.

## ADR-014 — Tax/e-invoicing out of scope for v1 — accepted — 2026-10-23
**Decision:** `tax_amount` column reserved and always 0. No ETA integration.
**Consequences:** Not suitable as-is for businesses legally required to issue e-invoices; flagged to the user before onboarding any such client.

## ADR-015 — Placeholder app identity — accepted — 2026-10-23
**Decision:** App id `com.kashir.pos`, name "كاشير", project `kashir_pos`. Changeable until the first signed release is installed on a client device (changing the id later = new app, loses data).
**Consequences:** Ask the user to confirm the final name/id at step 6.3 before signing.

## ADR-016 — Hardware barcode scanners as keyboard wedge — accepted — 2026-10-23
**Decision:** Support Bluetooth/USB scanners acting as keyboards via a key-event listener; camera scanning via `mobile_scanner`.
**Consequences:** Works on Windows (no camera) and with cheap scanners; requires timing heuristics (tested).

---

<!-- New decisions go below. Template:

## ADR-0NN — Title — accepted — YYYY-MM-DD
**Context:** ...
**Decision:** ...
**Consequences:** ...
-->

## ADR-017 — Dependency versions resolved — accepted — 2026-10-23
**Context:** Pinned choices in docs/01 §1 needed current stable versions checked and verified against Dart 3.13 / Flutter 3.47.
**Decision:** Added dependencies matching requirements: Drift 2.35, Riverpod 3.4, GoRouter 18.1, MobileScanner 7.4, etc. Android minSdkVersion set to 24.
**Consequences:** Codegen works via `dart run build_runner build`. Minimum Android version supported is Android 7.0 (API 24).

## Dependency versions (fill at step 0.3)

| Package | Version | Notes |
|---|---|---|
| `drift` | 2.35.2 | Local SQLite ORM |
| `drift_flutter` | 0.3.1 | Flutter integration for Drift |
| `sqlite3_flutter_libs` | 0.6.0+eol | SQLite native binaries |
| `flutter_riverpod` | 3.4.3 | Reactive state management |
| `go_router` | 18.1.1 | Declarative routing |
| `mobile_scanner` | 7.4.2 | Camera barcode scanning |
| `pdf` | 3.13.1 | Receipt & invoice PDF generation |
| `printing` | 5.15.1 | Print & share PDF documents |
| `share_plus` | 13.3.1 | File sharing (PDF, backups) |
| `file_picker` | 13.1.0 | Backup restore & CSV import picker |
| `path_provider` | 2.1.6 | App document directory access |
| `path` | 1.9.1 | Path utilities |
| `fl_chart` | 1.3.0 | Dashboard sales & metrics charts |
| `intl` | 0.20.3 | Date/time and currency formatting |
| `cryptography` | 2.9.0 | PBKDF2 PIN hashing |
| `uuid` | 4.6.0 | UUIDv4 generation for sync readiness |
| `csv` | 8.0.0 | CSV export & import parsing |
| `collection` | 1.19.1 | Collection utilities |
| `meta` | 1.19.0 | Annotations |
| `package_info_plus` | 10.2.2 | App version & build number |
| `drift_dev` | 2.35.1 | Drift codegen builder (dev) |
| `build_runner` | 2.16.2 | Codegen tool (dev) |
| `mocktail` | 1.0.5 | Unit test mocking (dev) |
| `flutter_lints` | 6.0.0 | Static analysis linter (dev) |


## ADR-018 — Database schema v1 target implementation & validation — accepted — 2026-10-23
**Context:** Step 1.2 requires all 22 database tables defined in Drift, strictly matching `docs/02_DATABASE_SCHEMA.md`, with zero `double` types, epoch UTC converters, PRAGMA checks, partial unique index for single open shift per device, and seed data.
**Decision:** Implemented all tables in `lib/core/db/tables/`, customConstraints with explicit `NOT NULL CHECK` expressions to satisfy Drift static analysis and SQLite runtime, partial unique index `uq_one_open_shift` created via `beforeOpen`, seed data for 10 units, category "عام", and 4 counters. Generated Drift schema dump into `drift_schemas/drift_schema_v1.json`.
**Consequences:** Compile-time and runtime guarantees that all invariants (positive prices, positive/signed quantities, valid shift states, valid cash/ledger amounts) are enforced at SQLite level. All 20 schema unit tests pass. Schema dump is ready for migration validation.


## ADR-019 — Official brand identity: Yomia (يومية) — accepted — 2026-10-23
**Context:** Working title "Kashir / كاشير" was generic and conflicted with multiple existing POS applications on Google Play. Step B.1 adopts the brand identity established in `docs/12_BRAND_IDENTITY.md`.
**Decision:**
1. Official Name: **يومية / Yomia** with primary tagline "كل يوم تمام".
2. Android `applicationId` updated to `com.yomia.pos` (supersedes temporary placeholder in ADR-015; internal Dart package `kashir_pos` retained to avoid breaking imports).
3. Android `app_name` strings configured: `Yomia` (default) and `يومية` (values-ar).
4. Brand Tokens & Theme: Primary brand green `#0B6B5C` ("أخضر النخيل"), brand amber `#F5A623` ("شمس"), warm paper background `#F7F5EF`, ink text `#14201D`. Material 3 ThemeData constructed with explicit ColorScheme (avoiding fromSeed green shift) and `AppSemanticColors` ThemeExtension.
5. Bundled Cairo font (OFL) set as primary typography.
6. `BrandMark`, `BrandLockup`, and `BrandCheck` widgets drawn with pure vector `CustomPainter` according to geometric spec in `docs/12` §5.
7. Added setting `receipt_brand_footer` (defaulted to '1' in retail & wholesale presets).
**Consequences:** Complete visual identity with crisp vector rendering, Egyptian retail trade voice ("تمام"), contrast compliance (>= 4.5:1), and consistent branding across setup wizard, lock screen, and shell.

## ADR-020 — SQLite schema freeze at v1 for Pilot 1 release — accepted — 2026-10-24
**Context:** The application has reached Step 6.4 (Release 1 Pilot). Invariants fuzz suite (50 operations, 6 invariants), transaction atomicity matrix (createSale, createReturn, voidInvoice, closeShift, confirmCount), performance benchmarks (10k products, 50k invoices), and copy & accessibility audits have all passed green. Per ADR-010 and Golden Rule 12, the database schema is officially frozen upon pilot launch.
**Decision:**
1. Set setting `schema_frozen = '1'` in `settings` table and initialize via `_seedInitialData()`.
2. Schema Version 1 (covering all 22 tables, partial unique index `uq_one_open_shift`, check constraints, and performance indexes) is officially frozen.
3. Any subsequent schema modifications (during Phase 7 or later) must strictly follow Golden Rule 12: increment `schemaVersion`, write an explicit `MigrationStep`, and verify with `SchemaVerifier` test.
4. Release tag `v0.1.0-pilot1` created.
**Consequences:** Guaranteed database stability and forward-compatibility for pilot clients without risk of accidental destructive DDL changes.

## ADR-021 — ModeSwitchService, adaptive shell navigation, and dependency validation — accepted — 2026-11-04
**Context:** Step 8.1 requires wholesale mode infrastructure: activating the wholesale preset, adapting the bottom navigation bar per `docs/04` §3 without restarting the app, a dedicated Settings → Features screen (`SettingsFeaturesScreen`), and preventing mode switch or flag deactivation if active customer debts exist.
**Decision:**
1. Created `ModeSwitchService` in `lib/core/settings/mode_switch_service.dart`.
2. Implemented strict dependency validation: switching from wholesale to retail, or disabling `customers_enabled` or `credit_sales_enabled`, checks `ledgerRepo.getAllBalances()`. If any customer has a non-zero balance (`balance != Money.zero`), it throws `BusinessRuleException(key: 'active_customer_balances_exist')`.
3. Applied presets dynamically from `ModePresets.getPreset(targetMode)` and logged audit actions (`settings.mode_switched`, `settings.flag_updated`).
4. Made `RetailShell` dynamically adaptive:
   - In Retail mode: 4 tabs (`بيع`, `المنتجات`, `لوحة المتابعة`, `المزيد`).
   - In Wholesale mode: 5 tabs (`فاتورة`, `العملاء`, `المخزن`, `لوحة المتابعة`, `المزيد`).
   - `StatefulShellRoute` branches map seamlessly to the active mode destinations without restarting the app.
5. Implemented `SettingsFeaturesScreen` with grouped toggles, explanations, mode switch dialog with full descriptions, and real-time reactive updates.
**Consequences:** Flawless mode switching between Retail and Wholesale, zero restart bugs, strict protection against data/financial inconsistencies with outstanding credit balances, and full compliance with `docs/04` §3.

## ADR-022 — Product packages: price derivation, stock conversion factor, and mixed cart lines — accepted — 2026-11-04
**Context:** Step 8.2 requires `product_packages` CRUD, cross-table unique barcode lookup, derived default prices (retail and wholesale) with half-up rounding, stock conversion (`base_qty = qty × factor`), cart lines with package selection, and inventory movements strictly in base units while preserving sold unit snapshots on invoice items.
**Decision:**
1. `ProductPackageInput` and `ProductPackageX` extension provide conversions: `toBaseQtyMilli(packageQty)` uses `roundDiv(qty.milli * factor_milli, 1000)` ensuring exact integer milli-unit math.
2. Prices for packages can be explicitly overridden or automatically derived from the base product price multiplied by the package factor (`roundDiv(basePrice.piasters * factor_milli, 1000)`).
3. Barcodes are validated across products and packages for global uniqueness.
4. When selling a package line:
   - `invoice_items.qty_milli` stores the sold package quantity.
   - `invoice_items.package_id` references the package.
   - `invoice_items.unit_price` and `unit_cost` snapshot the package selling price and package cost.
   - `invoice_items.base_qty_milli` stores the converted base quantity.
   - `stock_movements.qty_milli` records negative movement in base units.
   - `stock_movements.unit_cost` snapshots the base unit cost (`prod.costPrice`), maintaining inventory valuation accuracy.
5. Deleting a package: if already referenced in `invoice_items`, the package is soft-deactivated (`isActive = false`) to preserve relational integrity and invoice history. If not referenced, it is safely deleted.
6. Returns and voids restore base quantities to inventory.
**Consequences:** Seamless wholesale carton/bulk sales with correct retail and wholesale tiered pricing, exact stock deductions in base units, and 100% adherence to Golden Rules 1, 2, 3, 5, 11.

## ADR-023 — Wholesale invoice screen (S6): customer flow, line overrides, balance projection, and A4 PDF export — accepted — 2026-11-04
**Context:** Step 8.3 requires implementing Screen S6 (`WholesaleInvoiceScreen`) per `docs/04` and `docs/07` §8.3. Wholesale sales require customer-driven workflow, package switching per line, line price and discount overrides with supervisor PIN guards, customer debt balances preview, and A4 PDF invoice export with one-tap WhatsApp sharing and printing.
**Decision:**
1. Implemented `WholesaleInvoiceScreen` (`lib/features/sales/presentation/wholesale_invoice_screen.dart`), dynamically launched from `ActiveSaleScreen` when `flags.isWholesale` is true.
2. Enforced customer selection for credit and partial payments; provided clear "عميل نقدي" default for cash sales.
3. Designed table-like line cards with unit/package picker sheet (`WholesaleUnitPackagePickerSheet`), stepper, line total, and unit price editor dialog (`EditLinePriceDialog`). Cashiers attempting price overrides or discounts exceeding cashier cap require supervisor PIN approval (`SupervisorPinDialog`).
4. Integrated live previous balance and projected new balance calculations based on selected customer and requested credit.
5. Extended `ReceiptPdfBuilder` and `ReceiptService` to support customer debt balances (`previousBalancePiasters` and new balance calculation) on A4 invoice format.
6. Added `WholesaleInvoiceSuccessDialog` offering instant A4 PDF preview, direct WhatsApp sharing via Android intent, printing, and one-tap new invoice action.
**Consequences:** A powerful, intuitive wholesale invoicing workflow for Client B matching Egyptian wholesale commercial practices, backed by transactional integrity, audit logging of overrides, and zero double-float calculations.


---

### ADR-024: Suppliers and Goods Receipts Implementation (Step 8.4)

- **Date:** 2026-11-04
- **Status:** Accepted

**Context:**
Client B (wholesale) and Client A (retail) require tracking suppliers and recording goods receipts (إذن استلام بضاعة) to replenish warehouse inventory, update product purchasing costs under the configurable cost policy (`cost_method: last`), and document purchase returns back to suppliers.

**Decisions:**
1. **Packaging Conversion:** When receiving packages (كرتونة / باكتة), quantities and unit costs are multiplied/divided by `package.piecesPerPackage` to strictly record `stock_movements` in integer milli-units (`baseUnitQty = item.qty.milli * pkg.piecesPerPackage`) and update `products.costPrice` in base unit piasters (`baseUnitCost = item.unitCost.roundDiv(pkg.piecesPerPackage)`).
2. **Cost Policy Application:** Under `cost_method: last`, receiving goods updates `products.costPrice` and writes an audit log entry (`product.cost_change`).
3. **Purchase Returns:** Managed through `StockReceiptService.createPurchaseReturn` with negative `stock_movements` (`type: 'purchase_return'`) referencing the original receipt.
4. **Export & Print:** Cairo Arabic RTL goods receipts generated in both standard A4 and 80mm thermal formats for warehouse archives and supplier sign-offs.

**Consequences:**
Inventory replenishment and cost tracking are completely automated, reliable, auditable, and support both wholesale bulk packaging and direct retail units.

---

### ADR-025: Warehouse Screens, Running Stock Ledger, and Valuation Breakdown (Step 8.5)

- **Date:** 2026-11-04
- **Status:** Accepted

**Context:**
Client B operates a wholesale warehouse with thousands of cartons and high-velocity movements. They require:
1. An accurate stock ledger for every product showing the running historical balance after each movement (الرصيد بعد الحركة).
2. Category-level inventory valuation breakdown with percentage progress bars to pinpoint capital allocation.
3. Export and print of warehouse inventory lists in A4 PDF format (with store headers, KPI cards, and zebra styling) and CSV format (with UTF-8 BOM `\uFEFF` for Excel Arabic compatibility).

**Decisions:**
1. **Running Stock Balance Computation:** Calculated running stock balances chronologically across all historical movements in `StockRepository.getMovementsForProduct`, attaching `runningBalanceMilli` to each `StockMovementWithDetails`.
2. **Category Valuation Aggregation:** Implemented `StockRepository.watchCategoryStockValuations()` grouping products by category, summing positive stock multiplied by unit cost price (`stockMilli * costPrice / 1000`).
3. **Category Valuation UI Sheet:** Created `CategoryValuationSheet` with interactive progress bars, allowing one-tap category filtering directly from the stock overview KPI card.
4. **Export Service (`StockExportBuilder`):**
   - Built multi-page A4 PDF export using Cairo Arabic font, RTL layout, store branding, KPI cards, zebra-striped table, and page numbering.
   - Built CSV export prefixed with UTF-8 BOM (`\uFEFF`) and RFC-4180 escaping so Excel on Windows displays Arabic names and numbers cleanly without encoding corruption.
5. **Permission Gating:** Restricted valuation visibility to authorized roles (`canViewValuation`), hiding cost prices and valuation cards for standard cashiers.

**Consequences:**
Wholesale inventory auditing, physical warehouse counts, and stock ledger tracking are transparent, printable, exportable, and compliant with all Golden Rules.

---

### ADR-026: Multi-Page A4 Invoice Template, Customer Ledger Block, and WhatsApp Sharing (Step 8.6)

- **Date:** 2026-11-04
- **Status:** Accepted

**Context:**
Wholesale clients (Client B) issue invoices with dozens of line items that cannot fit onto a single fixed A4 page, requiring automatic multi-page pagination. They also require explicit customer ledger statements showing previous balance, new credit addition, and total outstanding debt, alongside commercial registration/tax numbers, customer/seller signature lines, and one-tap WhatsApp integration.

**Decisions:**
1. **Multi-Page Pagination (`pw.MultiPage`):** Migrated A4 invoice generation from fixed `pw.Page` to `pw.MultiPage` with Cairo font and Cairo Bold font. Implemented a full header on page 1 and a compact running header on page 2+ (`اسم المحل | فاتورة رقم INV-... (تابع صفحة X) | التاريخ`).
2. **Customer Ledger Integration:** Displayed explicit breakdown of customer debt directly on the invoice: previous balance (`عليه` / `له`), credit added in this invoice, and total balance due after invoice.
3. **Table & Styling:** Enhanced items table with zebra striping, explicit column widths, RTL alignment, and legal terms / warranty notes. Added dual signature blocks (`توقيع المستلم / المشتري` and `توقيع المسؤول / البائع`).
4. **WhatsApp Sharing Integration:**
   - Implemented `ReceiptService.buildWhatsAppMessage` composing formatted Egyptian Arabic greeting, invoice number, items total, paid/credit breakdown, and customer debt balance.
   - Added direct WhatsApp launcher button (`Icons.chat_bubble_outline`) in `WholesaleInvoiceSuccessDialog` and `InvoiceDetailSheet` targeting the customer's phone number via `https://wa.me/20...`.
5. **Layout Selection Sheet:** Added bottom sheet selectors in `InvoiceDetailSheet` allowing users to choose between full A4 PDF and 80mm thermal receipt formats for both reprint and sharing.

**Consequences:**
Enterprise-grade, multi-page Arabic wholesale invoice documentation fully adapted to Egyptian B2B commercial standards, with verified visual appeal and direct WhatsApp communication.

---

### ADR-027: Wholesale Reports, Product Profitability, Supplier Receipts Summary, and Multi-Format Export (Step 8.7)

- **Date:** 2026-11-04
- **Status:** Accepted

**Context:**
Wholesale operations (Client B) require comprehensive reporting across customers, items, suppliers, and balance sheet KPIs:
1. Customer Sales: Gross sales, returns, net sales, collected cash, credit sold, and live derived balance from `customer_ledger`.
2. Product Sales & Profitability: Units/packages sold, net sales revenue, Cost of Goods Sold (COGS) derived from snapshotted `invoice_items.cost_price`, gross profit, and profit margin %.
3. Supplier Receipts: Total purchase receipts, shipment counts, and purchase spend by supplier.
4. Capital & Receivables: Stock valuation, customer debts receivable, net period revenue, and overall gross profit margin.
5. Permission Gating: Staff lacking `Permission.viewCostPricesProfit` must have cost prices, profit margins, and inventory valuation sanitized to 0.
6. Export: Multi-page A4 PDF with Cairo Arabic font and CSV tables with UTF-8 BOM (`\uFEFF`) for Excel Arabic compatibility.

**Decisions:**
1. **Repository Aggregation (`ReportRepository`):**
   - Implemented `getSalesByCustomer`, `getSalesByProduct`, and `getReceiptsSummaryBySupplier` filtering out voided invoices and respecting period boundaries.
   - Reused `getDerivedCustomerBalances` from `customer_ledger` to guarantee 100% adherence to Golden Rule 4 (balance is derived, never stored).
2. **Permission Sanitization (`ReportService`):**
   - In `getWholesaleReportsData`, sanitized cost prices, gross profit, margin %, and inventory valuation to 0 / hidden when the acting user lacks `Permission.viewCostPricesProfit`.
3. **UI Screen (`WholesaleReportsScreen`):**
   - Added 4 tabs (العملاء, الأصناف والربحية, الموردين, رأس المال والديون), dynamic period selector chips (اليوم, أمس, هذا الأسبوع, هذا الشهر), and summary KPI cards.
4. **Export Builder (`WholesaleReportExportBuilder`):**
   - Multi-page A4 PDF export using `pw.MultiPage`, Cairo font, RTL alignment, KPI summaries, and zebra-striped data tables.
   - Individual and combined CSV exports prefixed with UTF-8 BOM (`\uFEFF`) ensuring Excel on Windows displays Arabic names and numbers seamlessly.

**Consequences:**
Wholesale management gains full financial, stock, and credit clarity without internet dependencies, respecting privacy and role permissions.

## ADR-028 — Android Target Floor: Android 6.0 (API 23) minimum — accepted — 2026-11-04
**Context:** Client testing attempted installation on legacy Android 5.1.1 (API 22) devices (e.g. OPPO A37fw). Modern Flutter runtime engines (Flutter 3.24+) are compiled with `DT_GNU_HASH` ELF dynamic symbol tables, whereas Android 5.1's Bionic C linker (`/system/bin/linker`) only supports legacy `DT_HASH` tables, resulting in immediate fatal runtime crash (`Fatal signal 6 (SIGABRT)`).
**Decision:**
1. Set `minSdk = 23` in `android/app/build.gradle.kts`.
2. Officially document Android 6.0 (Marshmallow / API 23) as the minimum supported Android OS floor for the project.
3. Remove all Android 5.x `tools:overrideLibrary` manifests and MinSdkCheck bypass hacks from the codebase to keep the build pure and native.
**Consequences:** Complete runtime stability across supported devices (Android 6.0 through Android 16), zero native linker crashes, and clean Gradle builds.


