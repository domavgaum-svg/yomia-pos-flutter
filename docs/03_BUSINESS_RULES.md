# 03 — Business Rules (authoritative)

> If code and this file disagree, the code is wrong. If this file seems wrong, ask the user (AGENTS.md §5).
> Every rule here that touches money, stock, shifts or ledger must have a test (see `docs/06`).

## 1. Numbers, rounding, validation

- Money = int piasters; Qty = int milli-units. Rounding is **half-up** (`(n + d/2) ~/ d` for non-negative values).
- Line total = `roundDiv(qty_milli × unit_price, 1000) − line_discount`; must be ≥ 0.
- Percent discount on a base amount `B`: `roundDiv(B × pct, 100)` where pct is an integer 0–100. (Fractional percents are not supported in v1.)
- Max single quantity per line: 1,000,000 units; max price: 100,000,000 piasters (1M EGP). Reject beyond that.
- Prices may be **0** only for products explicitly flagged by allowing 0 at product save (confirm dialog "سعر صفر؟"); sale lines with price 0 require manager+ unless product price is 0.
- Qty for units with `allow_fraction=false` must be whole (milli % 1000 == 0).
- Text fields are trimmed; names must be 1–120 chars; collapse inner whitespace.
- User numeric input accepts Arabic-Indic digits and `٫` / `,` decimal marks (normalize before parsing).

## 2. Search & barcode normalization

**Search text normalization** (`name_search` column and user query):
lowercase Latin; convert Arabic-Indic digits to Western; remove tashkeel (diacritics) and tatweel; unify `أ إ آ ا → ا`, `ى → ي`, `ة → ه`, `ؤ → و`, `ئ → ي`;
collapse whitespace. Query is split into tokens; a product matches if **every token** is a substring of `name_search`
(or the query equals/starts-with a barcode or SKU). Order results: exact barcode match, starts-with, then others by name; limit 50 per page.

**Barcode normalization:** trim whitespace; remove control chars; keep as **string** (leading zeros preserved); accept digits and letters (Code128).
Optional checksum validation for EAN-13/EAN-8 only as a *warning* when adding a barcode, never blocking lookup.
A barcode must be unique across `product_barcodes` and `product_packages.barcode`.
Items without barcodes: app can generate an **internal barcode** (prefix `2` + 11 digits + EAN-13 check digit) for printing/labelling (`is_internal=1`).

## 3. Users, roles, permissions

Roles: `owner` > `manager` > `cashier`.

| Permission | cashier | manager | owner |
|---|:-:|:-:|:-:|
| Open/close shift, record cash movements | ✓ | ✓ | ✓ |
| Create sale invoice | ✓ | ✓ | ✓ |
| View own invoices (current shift) | ✓ | ✓ | ✓ |
| View all invoices & history | ✗ | ✓ | ✓ |
| Apply discount (up to `max_cashier_discount_pct`, default 5%) | ✓ | ✓ (unlimited) | ✓ |
| Edit unit price at sale (flag on) | ✗ | ✓ | ✓ |
| Sell below zero stock when disallowed | ✗ | ✗ | ✗ (blocked) |
| Void invoice (open shift only) | ✗ | ✓ | ✓ |
| Create return | ✗ | ✓ | ✓ |
| Manage products/categories/barcodes | ✗ | ✓ | ✓ |
| See cost prices / profit | ✗ (unless `show_cost_to_cashier`) | ✓ | ✓ |
| Stock adjustments, damage | ✗ | ✓ | ✓ |
| Start stock count | ✗ | ✓ | ✓ |
| Confirm stock count | ✗ | ✓ | ✓ |
| Customers: view/create | ✓ (create only) | ✓ | ✓ |
| Edit customer / credit limit | ✗ | ✓ | ✓ |
| Record customer payment (سداد) | ✓ | ✓ | ✓ |
| Dashboard & reports | ✗ (shift summary only) | ✓ | ✓ |
| Backup / restore | ✗ | backup ✓ / restore ✗ | ✓ |
| Manage users, settings, feature flags | ✗ | ✗ | ✓ |
| Audit log | ✗ | ✓ read | ✓ |

Permissions are enumerated in code (`Permission` enum) and checked in **services** (throw `PermissionDeniedException`) and used by UI to hide actions.

### PIN rules
- 4–6 digits. Reject trivial PINs on owner setup (`0000`, `1234`, all same digit) with a warning (allow cashier but warn).
- Failed attempts: after 5 consecutive failures lock that user for 30 s, then 60 s, 5 min, 15 min (cap). Reset on success.
- Auto-lock after `auto_lock_minutes` inactivity (screen stays on the current route; PIN returns to it; open shift/cart unaffected).
- Owner PIN reset: with recovery code (shown once at setup; user told to write it down). If lost and the PIN is forgotten, restoring a backup does **not** bypass PIN. (Document clearly to the user; support path = re-install + restore data requires the PIN of that backup.)
- The last active owner cannot be deactivated or demoted.

## 4. Shifts (وردية)

- **One open shift per device at a time** (the physical cash drawer is shared). Any user with sale permission may sell into the open shift;
  `invoices.user_id` records who sold, `shifts.opened_by` is the cash custodian.
- **Open:** requires `opening_cash ≥ 0` (default = previous shift's `counted_cash`, editable). Writes audit `shift.open`.
- **No open shift ⇒ no sale, no return, no void, no cash movement, no customer payment.** UI routes the user to "open shift".
- **Close:** allowed by the opener, a manager, or owner.
  1. Block if there are held carts belonging to the shift? **No** — held carts survive; warn only.
  2. Compute `expected_cash` (see `docs/02` §3).
  3. User enters `counted_cash` (required, ≥ 0). `difference = counted − expected`.
  4. If `|difference| > 0` require an optional note; if `|difference| ≥ shift_difference_alert` (default 5000 piasters = 50 EGP) require a note.
  5. Freeze `expected_cash`, `counted_cash`, `difference`, `closed_by`, `closed_at`, `status='closed'` in **one transaction** + audit `shift.close`.
  6. Show the shift report (Z report): see §12.
- A closed shift is immutable. Its invoices can no longer be voided (use returns).
- Cash movements need a non-empty `reason`. Expense categories are free text in v1 (suggest recent reasons).
- If the device was left with a shift open for > 24 h, show a banner "الوردية مفتوحة من أكتر من يوم" (do not auto-close).

## 5. Pricing & discounts

- Effective unit price: if `default_price_tier='wholesale'` and `wholesale_price` set → wholesale price else `sell_price`.
  For packages: package price if set, else base price × factor (rounded half-up).
- Price edit at sale (when allowed): changes only that line's `unit_price`; never the product master. Log audit `invoice.price_override` details (product id, old, new) — written with the invoice.
- Line discount (amount) and invoice discount (amount **or** percent, converted to amount and stored as amount).
- Cashier discount cap: `max_cashier_discount_pct` of subtotal (default 5). Above → needs manager PIN prompt (the manager enters own PIN; audit records approver).
- Invoice total can never be negative; discount ≤ subtotal.
- Selling below cost: allowed but flagged for managers in reports (don't block).
- Tax: `tax_amount` is always 0 in v1.

## 6. Sale invoice (checkout)

Preconditions: open shift; ≥ 1 line; all lines valid; user has permission; if credit: feature on + customer selected + credit-limit policy satisfied.

**Payment cases:**
- Cash: `paid_amount = total` (when customer hands more, UI shows change; stored paid_amount is the **invoice total**, not the tendered amount).
- Credit (آجل): `paid_amount = 0`, `credit_amount = total`.
- Partial: `0 < paid_amount < total`, remainder credit (requires customer).
- `credit_amount = total − paid_amount` always.

**Credit limit policy** (`credit_limit_policy`): compute `newBalance = currentBalance + credit_amount`. If customer has `credit_limit` and `newBalance > credit_limit`:
`off` → ignore; `warn` → confirm dialog; `block` → refuse unless manager+ overrides with PIN (audit).

**Stock policy:** for each line with `track_stock`, projected stock = current − base_qty. If projected < 0:
`allow_negative_stock=on` → allow with warning toast (log in report "sold below zero"); off → refuse (`InsufficientStockException`).

**Transaction (all or nothing), in order:**
1. Re-validate shift, permission, line values, price caps.
2. Compute totals with `CartCalculator`.
3. Check stock/credit policies.
4. Reserve next number from `counters.invoice`; number = `invoice_prefix + zero-padded 6-digit seq`.
5. Insert `invoices` row + `invoice_items` (with snapshots: name, barcode, unit name, price, cost, base qty).
6. Insert `stock_movements` (`sale`, negative base qty, `unit_cost`) for tracked items.
7. If `credit_amount > 0`: insert `customer_ledger` (`invoice`, +credit_amount).
8. Update setting `last_invoice_at`; audit `invoice.create`.
9. Delete the held cart if the sale came from one.
The UI disables the pay button while the call runs (prevent double-submit) and shows the result screen only after commit.

**Clock guard:** if the device clock is earlier than `last_invoice_at` by more than 5 minutes, block selling and tell the user to fix date/time (prevents ordering/reporting corruption).

## 7. Returns (مرتجع)

- Requires manager+, open shift, a **completed sale invoice** (search by number/scan/customer/date).
- User picks lines and quantities. Returnable qty per line = sold qty − Σ already returned for that line (across all returns of that invoice). Cannot exceed.
- Return value per line = `roundDiv(returned_qty × original unit_price, original qty)`-style proportional to the **original line_total** (so discounts are respected): `value = roundDiv(line_total × returned_qty, original_qty)`. Invoice-level discount share is also prorated: `value −= roundDiv(invoice_discount × value_before / subtotal)`. Store the final per-line value as the return line_total.
- Refund split: `total = Σ return lines`. If invoice has a customer and `balance > 0`: default `debt_reduction = min(total, balance)`, remainder cash; user may change but `debt_reduction ≤ min(total, balance)`. No customer → full cash refund (`paid_amount = total`, `credit_amount = 0`).
- Return invoice: `type='return'`, `original_invoice_id`, `paid_amount` = cash refunded, `credit_amount` = debt reduction.
- Stock: default **restock** (`sale_return`, +base qty, cost snapshot from original). User may mark an item "تالف / مش راجع المخزن" → write `damage`-type? **No:** write nothing to stock (item was already out); record note on the line. (Keep it simple; log decision.)
- Ledger: if `credit_amount > 0` insert `customer_ledger` (`return`, −credit_amount).
- Cash effect on shift: refunded cash reduces expected cash of the **current** open shift (see expected cash formula).
- Returns are numbered from `counters.return` with prefix `R`.

## 8. Void (إلغاء فاتورة)

- Manager+ only, **only while the invoice's shift is still open**, only `type='sale'`, status `completed`, and **no returns exist** against it.
- Mandatory reason text.
- In one transaction: mark `status='voided'`, set `voided_at/by/reason`; insert reversing `stock_movements` (`void_reversal`, +base qty) for tracked items;
  if the invoice had credit, insert `customer_ledger` (`void`, −credit_amount); audit `invoice.void`.
- Voided invoices stay visible in history (clearly marked) and are excluded from all totals and from expected cash.

## 9. Customers, credit, payments

- Customer balance = Σ ledger amounts (positive = owes us). Display "عليه" for positive, "له" for negative (store credit/over-payment).
- **Opening balance** (from old notebook): ledger entry `opening_balance` with signed amount, requires manager+, note required.
- **Payment (سداد):** amount > 0 entered by user; creates ledger `payment` with `−amount`, `payment_method='cash'`, `shift_id=current open shift`.
  Over-payment (amount > balance) → allowed after confirm (balance becomes negative = credit in customer's favour).
  Payments are applied to the running balance (no per-invoice allocation stored).
- **Adjustment:** manager+ only, signed amount, note required (e.g. write-off). Audit logged.
- **Statement (كشف حساب):** chronological ledger with running balance, optional date range, opening balance for the range; shareable PDF.
- **Aging (display only):** allocate payments FIFO to oldest unpaid invoice credit amounts and bucket remaining by invoice age: 0–30, 31–60, 61–90, 90+ days. Not stored.
- A customer with a non-zero balance cannot be deactivated. Customers with history are never deleted.
- Credit limit: see §6.

## 10. Stock

- All stock changes are `stock_movements`. Types and signs per `docs/02`.
- **Opening stock:** entering initial quantities creates `opening` movements (manager+). Allowed anytime but audited.
- **Manual adjustment / damage:** manager+; requires `note`; creates `manual_adjustment` (±) or `damage` (−).
- **Goods receipt (استلام بضاعة)** (flag `stock_receipts_enabled`): lines with product (or package), qty, unit cost; creates `purchase` movements (base qty = qty × factor; `unit_cost` per base unit = line unit cost / factor, rounded half-up).
  **Cost policy** (setting `cost_method`, default `last`): `last` → set `products.cost_price` to the latest purchase cost per base unit; (`average` is backlog).
  Receipt cannot be edited after save; mistakes corrected with adjustment or `purchase_return` movement through a "return to supplier" action (manager+, backlog if not built).
- **Stock valuation** = Σ over products of `current_stock × cost_price` (current master cost). Show also "products with no cost" count.
- **Low stock** = `track_stock` and `current_stock ≤ min_stock_milli` and `min_stock_milli > 0` (and negative stock flagged separately "رصيد بالسالب").
- Products with history are never hard-deleted; deactivate instead. Deactivated products can't be added to new sales but remain in history and reports.
- Changing a product's price/cost writes audit `product.price_change` (old/new).

## 11. Stock count (جرد)

1. **Start** (manager+): choose `full` (all active tracked products) or `partial` (select categories/products or scan items). Creates `stock_counts` draft. Warn if a shift is open ("الأفضل تقفل الوردية الأول") but allow.
2. **Counting:** scan or search a product, enter counted quantity (default behaviour: scanning the same item again **adds +1**; user can edit the number directly). On each save, store
   `system_qty_milli` = system stock **at that moment** and `counted_qty_milli`.
   With `blind_stock_count` on, hide system quantity while counting.
3. **Review screen:** lists counted items with difference `counted − system` (shortages red, overages green) and **value of difference** (`diff × cost`). For `full` counts, lists **uncounted** products with two options: "اعتبرها زي ما هي" (default, no change) or "اعتبرها صفر" (counts uncounted as 0) — requires owner confirmation text.
4. **Confirm** (manager+): in one transaction create `count_adjustment` movements for each item with `diff ≠ 0` where `diff = counted − system_at_count_time` (applied as a delta so later sales are preserved), set status `confirmed`, audit `count.confirm`. A confirmed count is immutable.
5. **Cancel:** draft only; no movements.
6. End-of-day screen shows "آخر جرد: <date>" and offers to start one.
7. Count report (PDF/share): date, user, items with system/counted/diff/value, totals of shortage and overage value.

## 12. Reports & dashboard definitions

All exclude `voided` invoices. "Period" = business day / week / month / custom range using `business_day_start_hour`.

**Dashboard (manager+) metrics for the selected period:**
- **Net sales** = Σ sale totals − Σ return totals.
- **Invoices count** (sales only); **average invoice** = gross sales / count.
- **Cash collected on sales** = Σ paid_amount (sales) − Σ paid_amount (returns); **credit sold** = Σ credit_amount (sales);
  **debt collected** = −Σ ledger payments; **expenses** = Σ cash_movements.expense; **withdrawals/deposits** listed.
- **Gross profit** and **estimated net profit** (see `docs/02`); hidden from cashiers.
- **Sales by hour** (bar chart, local time); **sales by day** for week/month.
- **Top products** by quantity and by revenue (top 10), **bottom/slow** optional.
- **Low stock list** (count + top items), **negative stock** count.
- **By shift:** for each shift in period: opener, times, sales total, expected, counted, difference.
- **Receivables** (when customers enabled): total outstanding, top 10 debtors, new debt in period, collected in period.
- **Stock value** (cost) and item count.

**Shift (Z) report:** shift info, opening cash, invoices count and totals (cash/credit/partial), returns, voids count and value, cash movements by type with reasons,
debt payments, expected vs counted vs difference, top 5 items. Printable/shareable PDF. Cashiers can view the report for their own shift.

**Wholesale reports:** sales by customer, sales by product, statement per customer, debts/aging, stock value, receipts summary by supplier/period, profit by product.

## 13. Backup & restore

- **Manual backup** (manager+): create a consistent copy using `VACUUM INTO` (or SQLite backup API) to a temp file, name `kashir_<business>_<yyyyMMdd_HHmm>_v<schema>.db`,
  verify with `PRAGMA integrity_check`, then open the share sheet (WhatsApp/Drive/etc.). Record `last_backup_at`.
- **Auto local backup** (flag on): after each shift close and at most once per 24 h at app start, copy to app-private `backups/` and keep the last 7. (Phone loss is not covered — hence the share-out reminder.)
- **Reminder:** if `last_backup_at` > 3 days (or never) show a banner on dashboard and at shift close: "اعمل نسخة احتياطية وابعتها لنفسك على واتساب".
- **Restore** (owner only): pick a `.db` file; validate: SQLite header, `integrity_check` ok, has expected tables, `user_version ≤ app schemaVersion`
  (older → migrate after restore, newer → refuse with message "حدّث التطبيق"). Show summary (business name, counts of products/invoices, last invoice date).
  Require typing the word `استرجاع` to confirm, then: copy current DB to `pre_restore_<timestamp>.db`, replace the DB, run migrations, restart app flow. Audit `backup.restore` (written to the restored DB).
- Restoring never merges; it replaces.

## 14. Numbering

- Sale: `invoice_prefix + 000001…`; Return: `R` + prefix + seq; Receipt: `RC` + seq; Count: `C` + seq. Sequences never reuse numbers (voided invoices keep their number).
- `device_code` is reserved to make numbers unique when multi-device arrives (backlog).

## 15. Business day

`business_day_start_hour` (0–23, default 0). Business day of a timestamp = local date of `(timestamp − startHour hours)`. Reports and "today" use this definition.

## 16. Data retention

- Nothing posted is deleted. Held carts older than 7 days are purged automatically on app start.
- Auto local backups: keep 7. Pre-migration/pre-restore copies: keep the latest 3 of each.
