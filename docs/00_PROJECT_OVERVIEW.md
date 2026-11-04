# 00 — Project Overview

## 1. Vision

A simple, reliable, **offline** cashier + inventory + credit-tracking app for Egyptian small
and medium shops, built so non-technical staff can use it on day one, and so the owner can
add a missing feature for a specific shop without forking the code.

Business model (for context only, not for the code): the developer offers the app to shops,
customises per shop through feature flags, and charges setup and/or subscription. Therefore:
**stability, data safety and customisability matter more than flashy features.**

## 2. Clients and their needs

### Client A — Small supermarket (Release 1)
- Staff: low tech literacy. Existing camera hardware exists but no cashier software.
- Wants: runs on a **phone**; **scan barcode with the phone camera** and record the sale;
  see what was sold and the **daily total** at end of day; **shifts** with closing;
  **dashboard**; **end-of-day stock count (جرد)**.
- Priorities: speed at the counter, huge buttons, minimal typing, never losing data.

### Client B — Mid-size wholesaler (Release 2)
- Wants: **invoices**, record **credit sales (آجل)** and customer payments, a **warehouse
  system** to record his goods, **fully offline**.
- Currently no PC; will try the **phone version** until a PC is available, then **Windows**.
- Priorities: correct customer balances, correct stock, printable/shareable A4 invoices
  (WhatsApp PDF), reports on debts and stock value.

### Client C — Larger wholesaler (NOT in this repo)
Customer-ordering app (Google Play) with "daily offers", orders sent to the merchant.
Separate project; may reuse the product catalog concepts later. Do not build here.

## 3. Product principles

1. **Never lose money or data.** Immutability, transactions, backups.
2. **Fast at the counter.** Adding an item to a sale takes ≤ 2 taps or 1 scan.
3. **Arabic-first, RTL, simple words.** No accounting jargon.
4. **Offline always.** Zero dependency on internet.
5. **Honest numbers.** Every number on screen is derivable from records and explainable.
6. **One codebase.** Differences between clients = Mode + feature flags.
7. **Small steps, tested.** Every step leaves `main` working.

## 4. Scope

### In scope (v1 → v2)
Shifts and cash drawer · products/categories/units/barcodes/packages · stock movements,
receipts, damage/adjustments, stock count · POS sale, discount, returns, void, receipts (PDF) ·
customers, credit invoices, payments, statements, debt overview · suppliers + stock receipts
(goods in) · dashboard and reports · users/roles/PIN · local backup/restore · CSV product import ·
Arabic/English UI · Windows build (later).

### Out of scope (backlog, see PROGRESS)
Cloud sync / multi-device · supplier payables ledger · thermal Bluetooth printing ·
Egyptian Tax Authority e-invoice/e-receipt integration · payment gateways / cards / wallets ·
employee payroll · accounting/GL · e-commerce · loyalty points · database encryption (SQLCipher).

> The data model leaves room for tax (`tax_amount`) and sync (`uuid` columns) but v1 implements neither.

## 5. Modes and feature flags

The app has one **Mode** chosen in the setup wizard (changeable by owner later) which applies a
**preset** of feature flags. Owner can then toggle individual flags in Settings → Features.
Flags are stored in the `settings` table (see `docs/02`) and read via `FeatureFlags` (see `docs/01`).

| Flag key | Meaning | `retail` preset | `wholesale` preset |
|---|---|---|---|
| `mode` | `retail` or `wholesale` | retail | wholesale |
| `customers_enabled` | Customers module | off | on |
| `credit_sales_enabled` | Allow آجل sales | off | on |
| `credit_limit_policy` | `off` / `warn` / `block` | warn | warn |
| `require_customer_on_credit` | Credit sale must have a customer | on | on |
| `wholesale_price_enabled` | Second price per product | off | on |
| `default_price_tier` | `retail` / `wholesale` | retail | wholesale |
| `packages_enabled` | Carton/piece packages | off | on |
| `suppliers_enabled` | Suppliers module | off | on |
| `stock_receipts_enabled` | Goods-in documents | off | on |
| `price_edit_at_sale` | Cashier may change unit price | off | on (manager+) |
| `discounts_enabled` | Discounts in sale | on | on |
| `held_carts_enabled` | Park/resume carts | on | on |
| `allow_negative_stock` | Sell below zero stock | on (warn) | off |
| `low_stock_alerts` | In-app low stock badge | on | on |
| `show_cost_to_cashier` | Cashier sees cost prices | off | off |
| `receipt_format` | `thermal80` / `a4` | thermal80 | a4 |
| `auto_local_backup` | Daily local backup copy | on | on |
| `blind_stock_count` | Hide system qty during count | on | on |
| `auto_lock_minutes` | Inactivity lock (0 = off) | 5 | 5 |
| `business_day_start_hour` | 0–23, day boundary for reports | 0 | 0 |

Rules:
- A flag that is **off** hides its UI entirely and its service methods must refuse with a clear error.
- Shifts, audit log, stock movements and PIN login are **always on** in every mode.
- Adding a client-specific feature: add a flag key here + defaults in presets + owner toggle UI.

## 6. Glossary (English ↔ Arabic UI term)

| English | Arabic UI term | Notes |
|---|---|---|
| Shift | وردية | One open at a time per device |
| Open / close shift | فتح / إغلاق الوردية | |
| Opening cash | رصيد بداية الدرج | |
| Expected / counted cash | المتوقع / المعدود | |
| Shortage / overage | عجز / زيادة | difference = counted − expected |
| Sale invoice | فاتورة بيع | |
| Return | مرتجع | |
| Void | إلغاء فاتورة | only in open shift |
| Credit sale | بيع آجل | |
| Customer balance | مديونية العميل / الرصيد | positive = owes us |
| Payment (from customer) | سداد | |
| Statement | كشف حساب | |
| Stock count | جرد | |
| Goods receipt | استلام بضاعة | |
| Damage | تالف | |
| Low stock | نواقص | |
| Carton / piece | كرتونة / قطعة | |
| Expense | مصروف | |
| Dashboard | لوحة المتابعة | |
| End of day | نهاية اليوم | |

## 7. Non-functional requirements

- **Platforms:** Android first (Minimum version: Android 6.0 Marshmallow / API 23; minSdk = 23; Android 5.1/API 22 and earlier are strictly unsupported due to modern Flutter engine DT_GNU_HASH linker requirements), Windows later.
- **Performance targets** (mid-range Android phone): cold start ≤ 3 s · add scanned item to cart ≤ 150 ms ·
  product search results ≤ 200 ms with 10,000 products · dashboard ≤ 1 s with 100,000 invoices.
- **Data volume:** 10k products, 100k invoices, 500k invoice items, 1M stock movements must work.
- **Reliability:** app killed at any moment must never leave a half-written invoice (transactions) and
  must restore held carts.
- **Privacy:** all data stays on device; backups are user-initiated shares or local files.
- **Accessibility:** min touch target 48dp (56dp on primary actions), body text ≥ 16sp, high contrast, system font scaling up to 1.3× without overflow.
- **Locale:** Arabic (ar-EG) default and RTL; English secondary. Currency EGP ("ج.م"). Western digits (0–9) by default.

## 8. Success criteria

- **Release 1 (Client A):** a cashier with no training can open a shift, scan 20 items, take cash, print/share a receipt,
  close the shift with correct expected cash, and the owner sees the right daily dashboard and can run a stock count.
- **Release 2 (Client B):** wholesaler issues an A4 invoice on credit, records a partial payment, sees an accurate
  customer statement, receives goods into stock, and sees stock value — all with Airplane Mode on.
