# 06 — Testing Strategy & Numeric Fixtures

> Money bugs are the worst bugs. The fixtures below are **exact expected numbers**; implement them as tests literally (amounts in piasters in code).

## 1. Test pyramid

| Level | Tooling | What |
|---|---|---|
| Unit (domain) | `flutter_test`, `mocktail` | Money, Qty, CartCalculator, normalization, permission logic, services with fake repos |
| DB / service integration | drift `NativeDatabase.memory()` | Real SQL: constraints, transactions, derived queries, services end-to-end |
| Migration | drift `SchemaVerifier` | After schema freeze: every old version → newest |
| Widget | `flutter_test` | Critical widgets: PIN pad, payment sheet, qty stepper, cart list, RTL layout smoke |
| Integration (device) | `integration_test` + `android` MCP manual | Full flows on emulator/phone |
| Invariant / fuzz | seeded random operations | Stock, ledger, expected cash always reconcile |
| Performance | seed script + timing asserts (advisory) | Targets in `docs/00` §7 |

Targets: **domain + services ≥ 90% line coverage** for `core/money`, `core/quantity`, `features/shifts`, `features/sales`, `features/stock`, `features/customers`, `features/reports`. No coverage target for pure UI.
Test file layout mirrors `lib/`. Name: `<unit>_test.dart`. Use `group`/descriptive names in English.
Provide test helpers: `TestDb.create()` (in-memory with seed), `Fixtures` builders (`aProduct()`, `aCustomer()`, `anOpenShift()`), `FakeClock`.

## 2. Fixtures (must pass exactly)

### F1 — Rounding & line totals
| Case | Input | Expected |
|---|---|---|
| a | qty 2.500, price 33.33 | line 83.33 (8332.5 → 8333 piasters) |
| b | qty 0.333, price 10.00 | 3.33 |
| c | qty 3, price 9.99 | 29.97 |
| d | 10% of 123.45 (12345) | 1235 piasters = 12.35 |
| e | qty 0.250, price 15.50 | 3.88 (387.5 → 388) |
| f | qty 1, price 0.00 | 0.00 (valid only with permission/flag) |
Also: `Money.fromInput("١٢٣٫٥٠") == 12350`, `"1,234.5" == 123450`, `"12.345"` → validation error (3 decimals), `"abc"` → error, `""` → error.
`Qty.fromInput("٢٫٥") == 2500`; whole-only unit rejects `2.5`.

### F2 — Expected cash of a shift
Opening 500.00; cash sales total 1,250.50; one credit sale 300.00 (no cash); cash debt payment 200.00; expense 75.00; cash refund on a return 50.00.
**expected = 500.00 + 1,250.50 + 200.00 − 75.00 − 50.00 = 1,825.50**. Counted 1,820.00 → **difference = −5.50** (shortage).
Variants: add deposit 100.00 → expected 1,925.50; voided cash sale of 40.00 must **not** change expected; partial sale total 300.00 paid 100.00 adds only 100.00.

### F3 — Customer ledger
Customer starts with opening balance +1,000.00. Then:
1. Credit invoice total 500.00, paid 0 → ledger +500.00 → **1,500.00**
2. Partial invoice total 300.00, paid 100.00 → credit 200.00 → **1,700.00**
3. Payment 400.00 → −400.00 → **1,300.00**
4. Return against invoice 1 with debt reduction 100.00 → −100.00 → **1,200.00**
5. Void of invoice 2 (open shift) → void entry −200.00 → **1,000.00**
Assert after each step. Credit limit 1,000.00: current 800.00 + new credit 300.00 = 1,100.00 > limit → policy `warn` returns warning, `block` throws without manager override.

### F4 — Stock
Product P (unit قطعة) base cost 5.00:
- opening +100 → 100; receipt (purchase) +50 → 150; sale −3 → 147.
- Start count: scan P → system_at_count = 147, counted 145. Sale of 1 occurs afterwards (stock 146). Confirm count → adjustment = 145 − 147 = **−2** → stock **144**.
- Negative stock: stock 2, sale of 3 with `allow_negative_stock=off` → `InsufficientStockException`, no rows written (assert counts of invoices/movements/ledger unchanged); with `on` → succeeds, stock −1, flagged in "sold below zero" report.
- Package: carton factor 12; sale of 2 cartons → `base_qty_milli = 24000`, movement −24.000, `unit_cost` on item = 5.00 × 12 = 60.00 per carton.
- Fractional product (kg): sale 2.500 kg → movement −2500.
- Void restores stock: after sale −3 then void → net 0 with a `void_reversal` movement.

### F5 — Return proration
Invoice: A 2 × 50.00 = 100.00; B 1 × 30.00 = 30.00; subtotal 130.00; invoice discount 10% = 13.00; total 117.00.
Return 1 × A: value before discount = 50.00; discount share = roundDiv(1300 × 5000, 13000) = 500 → **return value 45.00**.
Return 1 × A again → allowed (total returned 2 = sold 2). A third unit → `BusinessRuleException(returnExceedsSold)`.
Full return of everything totals **117.00** exactly (assert sum of prorated parts equals invoice total; any rounding remainder is assigned to the **last returned line**).

### F6 — Dashboard day
Invoices (completed): inv1 total 100.00 cash (cost 60.00); inv2 total 250.00 credit (cost 150.00); inv3 total 80.00 cash (cost 50.00). Return 30.00 cash (cost 18.00). One **voided** sale 500.00 (excluded). Expense 20.00.
- Net sales = 100 + 250 + 80 − 30 = **400.00**; invoices count **3**; average = 430.00 / 3 = **143.33**
- Cash collected on sales = 100 + 80 − 30 = **150.00**; credit sold **250.00**
- COGS = 60 + 150 + 50 − 18 = **242.00**; gross profit = **158.00**; estimated net = **138.00**
- Sales by hour buckets sum to gross sales 430.00 minus return effect per rules (assert bucket totals equal Σ sale totals).

### F7 — Search & barcode
- `normalize("أَحمد  شاي")` → `"احمد شاي"`; query "احمد" matches product "أحمد تي"; "مياه معدنيه" matches "مياه معدنية".
- Arabic-Indic digits in query convert: "٥٠٠ جرام" matches "500 جرام".
- Barcode `"0012345"` keeps leading zeros through lookup; duplicate barcode insert (also package barcode) fails with `ValidationException`.
- Internal barcode generator returns 13 digits with valid EAN-13 check digit and prefix `2`.

### F8 — PIN & permissions
- Wrong PIN ×5 → locked 30 s; 6th attempt within window rejected without incrementing hash compare cost info; success resets counter.
- Cashier cannot void/return/adjust stock/see cost → each throws `PermissionDeniedException`; manager can; owner-only: users, flags, restore.
- Cannot deactivate last owner.
- Discount > cashier cap requires manager approval record (approver id stored in audit).

### F9 — Backup & restore
- Backup file passes `integrity_check`; restore of a backup into an empty DB yields identical counts of rows per table and identical derived balances (stock/ledger/expected cash).
- Restore of a file with newer `user_version` is refused; corrupted file refused; non-SQLite file refused; state unchanged after refusal.

### F10 — Numbering & clock guard
- Invoice numbers are gap-free and strictly increasing across 1,000 sequential creates; a failed (rolled-back) checkout does **not** consume a number.
- Clock earlier than `last_invoice_at` by > 5 min → sale blocked with `ClockTamperedException`; within 5 min allowed.

## 3. Invariant / fuzz tests

Seeded random generator (fixed seeds in CI plus one rotating seed logged on failure). Perform N random valid operations
(sale cash/credit/partial, return, void, payment, expense, deposit, receipt, damage, count confirm, shift close/open) and assert after each batch:

1. `stock(product) == Σ movements` and matches an independent in-memory model.
2. `customer balance == Σ ledger` matches model; never mismatches invoice credit totals minus payments etc.
3. For every closed shift: stored `expected_cash` equals recomputation from records.
4. Every non-voided invoice: `total == subtotal − discount + tax`; `credit == total − paid`; `Σ item.line_total == subtotal`.
5. No posted row was updated except permitted void fields (use a DB trigger test helper or compare snapshots).
6. Foreign keys intact (`PRAGMA foreign_key_check` returns empty).

## 4. Transaction atomicity tests

For `createSale`, `createReturn`, `voidInvoice`, `closeShift`, `confirmCount`, `createReceipt`, `restoreBackup`: inject a failing repository/DAO at **each** write position
(e.g. wrapper that throws on the n-th insert) and assert **nothing** was persisted (row counts equal pre-state).

## 5. Widget tests (minimum set)

- PIN pad: digit entry, backspace, max length, lockout message.
- Qty stepper: increment/decrement, typed decimals for fractional units, min 1 / delete behaviour.
- Payment sheet: change calculation for chips; partial requires customer; credit hidden when flag off.
- Cart list RTL: no overflow at font scale 1.3 and long Arabic names.
- Dashboard cards render given a fake report model (numbers formatted per rules).

## 6. Manual QA scripts (used in steps 4.8, 6.3, 8.8)

### QA-Retail (≈15 min, on device, airplane mode ON)
1. Fresh install → setup wizard (retail) → write down recovery code.
2. Create 10 products (3 with barcodes scanned from real packages, 1 weighed in kg, 1 without barcode → internal barcode).
3. Open shift with 500.00.
4. Sale 1: scan 5 items, change a qty, remove a line (undo), pay cash 100 → verify change.
5. Park a cart, make another sale, resume the parked one, pay.
6. Scan an unknown barcode → quick add → completes sale.
7. Apply discount 5% as cashier (ok) and 10% (needs manager PIN).
8. Return one item (manager). Void one invoice (manager).
9. Add expense 20 with reason.
10. Close shift: count cash, see difference, share Z report PDF.
11. Dashboard numbers match a hand calculation. Run a stock count (blind), confirm, verify stock.
12. Backup → share → restore into a fresh install → compare dashboard numbers.
13. Kill app mid-checkout (force stop right after tapping pay, repeat several times): no half invoice; numbers consistent.
14. Rotate/lock/unlock; auto-lock; PIN.

### QA-Wholesale (≈20 min)
1. Setup wizard (wholesale). Add 5 products with cartons (12) and wholesale prices; receive goods from a supplier.
2. Customer "X" with opening balance 1,000.00, limit 5,000.00.
3. Invoice on credit (A4 PDF) → share to WhatsApp. Partial invoice. Payment 400.00.
4. Customer statement PDF: running balance correct.
5. Return and void flows; check ledger.
6. Warehouse: stock value, damage, adjustment, count.
7. Debts overview aging; reports match hand calculation. Backup/restore.

## 7. Performance checks (step 6.1)

Seed script (debug-only) creates 10k products, 50k invoices (≈250k items), 300k movements, 2k customers with ledger.
Measure on a low-end emulator/phone: cold start, product search, add to cart, checkout, dashboard (day/month), customers list, statement for 1,000-entry customer.
If any exceeds targets: inspect `EXPLAIN QUERY PLAN`, add indexes or cache via a new schema change (before freeze) and record in decisions.

## 8. CI-ish local gate

Before every merge: `format` → `analyze_files` (0 issues) → `run_tests` (all green) → (UI steps) device check. A failing test is fixed or the step is not done; never delete or skip a test to pass.
