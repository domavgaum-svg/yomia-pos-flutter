# 04 — Screens & UX

> Audience: staff with low technical literacy, using a phone one-handed at a busy counter.
> Design first with the `stitch` MCP for any major screen (see `docs/05`), save the design reference link/notes in the step's PROGRESS entry, then implement.

## 1. UX principles

1. **One primary action per screen**, large (≥ 56dp), bottom-anchored, high contrast.
2. **Scan-first**: the sale screen opens ready to scan. No typing needed for a normal sale.
3. **Plain words** from the glossary (`docs/00` §6). No "SKU", "ledger", "transaction" in the UI.
4. **Always say what happened and what to do next**, e.g. "مفيش وردية مفتوحة — افتح وردية الأول".
5. **Confirm destructive actions** (void, clear cart, restore) with a clear dialog stating consequences. Offer **undo** (snackbar) for removing a cart line.
6. **Feedback for every scan**: success = short beep + light haptic + highlight line; unknown = error buzz + sheet "المنتج غير مسجل — إضافة؟".
7. **Numbers**: Western digits, thousands separators, 2 decimals for money, `ج.م` suffix. Quantities trim trailing zeros.
8. **No dead ends**: every empty list has an empty-state with an action button ("ضيف أول منتج").
9. **Never block on slow work** — show progress; DB operations are fast but PDF generation shows a spinner.
10. **Respect roles**: hide actions the user cannot perform instead of showing disabled mystery buttons (exception: show a lock icon + explanation for manager-override flows).

## 2. Visual design

- Material 3, seed colour a calm green or teal (decision at step 0.4; keep one primary + one accent + semantic red/amber/green).
- Font: Cairo/Tajawal bundled. Sizes: body 16, titles 20–24, totals 28–32 bold. Support system font scale to 1.3.
- Light theme default; dark theme optional (flag later). Ensure contrast ≥ 4.5:1.
- RTL everywhere (`Directionality` from locale). Icons that imply direction (arrows, back) must mirror correctly; check on device.
- Portrait phone primary; tablet/landscape and Windows layouts adapt (two-pane lists) in step 9.1 only.

## 3. Navigation structure

Boot flow (go_router redirects): **Setup wizard** (until `setup_completed`) → **Lock screen (PIN)** → **Shell**.

### Retail mode — bottom navigation
1. **بيع** (Sale) — sale screen (default)
2. **المنتجات** (Products)
3. **لوحة المتابعة** (Dashboard) — manager+; cashier sees "ورديتي" (shift summary)
4. **المزيد** (More) — invoices, shift, stock count, expenses, backup, settings, users, about

### Wholesale mode — bottom navigation
1. **فاتورة** (New invoice)
2. **العملاء** (Customers & balances)
3. **المخزن** (Warehouse)
4. **لوحة المتابعة**
5. **المزيد** — invoices, products, receipts, suppliers, shift, stock count, expenses, backup, settings, users

A persistent **shift status chip** at top of the shell: "وردية مفتوحة · 3 ساعات · 1,250.00" (tap → shift screen) or red "لا توجد وردية — افتح".
Lock icon in app bar to lock manually. Current user name shown in More.

## 4. Screen specs

Each spec: purpose · key elements · states · edge cases · permission.

### S1. Setup wizard (first run only)
Steps: Welcome → Business info (name required, phone/address optional) → Mode choice (two big cards with short descriptions: "سوبر ماركت/محل تجزئة" vs "تاجر جملة/موزع") →
Owner (name + PIN + confirm) → **Recovery code screen** (show once, big, "اكتبه في ورقة واحتفظ بيها", checkbox "كتبته" to continue, copy/share option) →
Receipt footer text (optional) → Done. Writes settings/preset flags, seeds units/category, creates owner. Cannot go back after finishing.

### S2. Lock / login
User list (avatar + name) → PIN pad (large numeric keys, dots indicator, haptic). Shows lockout countdown. "نسيت الرقم السري؟" → recovery code flow (owner only).
After success go to previous route or shell.

### S3. Shift screen (وردية)
- **No shift:** big "فتح وردية" card: opening cash field (prefilled from last close), confirm.
- **Open shift:** summary cards: opened at, by, invoices count, sales total, cash in drawer expected, credit sales, returns, expenses; buttons: **مصروف / سحب / إيداع** (cash movement sheet: type, amount, reason), **إغلاق الوردية**.
- **Close flow** (full screen): shows expected cash breakdown (expandable lines), field "الفلوس اللي في الدرج فعلاً" (numeric keypad), live difference with colour (green 0, amber small, red large), note field (required rule per `docs/03`), confirm → shows **Z report** with Share/Print PDF and "تم".
- Past shifts list (manager+): date, user, total, difference (red if shortage) → tap for Z report.

### S4. Sale screen (retail) — the most important screen
Layout (top → bottom):
1. App bar: shift chip, held-carts badge (tap list), menu (clear cart, price tier toggle if enabled).
2. **Scanner strip** (collapsible, ~25% height): live camera preview with aim frame, torch button, "اكتب الباركود/ابحث" button. When collapsed shows a compact "مسح" button that expands. Hardware scanner works without opening camera.
3. **Cart list**: each line shows name, unit price, qty stepper (− / number / +, tap number to type, supports decimals for weighed units), line total, swipe to delete (with undo). Newly added line flashes. Scanning the same product increments qty.
4. **Totals bar** (sticky): items count, subtotal, discount chip (tap to edit if allowed), **TOTAL** big.
5. **Pay button** (full width, bottom): "دفع 1,250.00". Disabled when cart empty.
Actions: **Park (تعليق)** current cart with optional name → starts a new cart; **Resume** from list; **Clear** with confirm; **Search by name** bottom sheet (search field auto-focus, results list with price and stock, tap to add).
Unknown barcode → bottom sheet: "الباركود ده مش مسجل" with **إضافة منتج جديد** (quick add: name, price, [cost], qty in stock optional, barcode prefilled) and **إلغاء**. After quick add, product is added to the cart.
Stock warnings: line shows amber "المتاح 2" when qty > stock (when negative stock allowed) or blocks with message (when disallowed).
No open shift → whole screen replaced by "افتح وردية" CTA (no scanning).

### S5. Payment sheet
Shows total. Tabs/segmented: **نقدي** (default), **آجل** (if credit enabled), **جزئي**. Cash: "المدفوع" field with quick amount chips (exact, next 5/10/50/100/200 up), live **الباقي للعميل** (change) in big text. Credit: customer picker (search/create, shows current balance and limit) + warnings. Partial: paid amount + customer; remainder shown.
Confirm → success screen: invoice number, total, change, buttons **طباعة/مشاركة الإيصال**, **فاتورة جديدة** (primary). Auto-return to new cart after 10 s optional (setting) — default no auto.

### S6. Wholesale invoice screen
Customer selector at top (required for credit; "عميل نقدي" option). Product add via search (name/barcode) or scan. Lines in a table-like list: product, unit/package selector, qty, price (editable if allowed), discount, total. Invoice discount, notes, payment type (نقدي / آجل / جزئي) and paid amount, previous balance and new balance shown for the customer. Save → A4 PDF preview with **Share (WhatsApp)** / Print.

### S7. Products list & form
- **List:** search bar (name/barcode), category filter chips, stock status chips (الكل / نواقص / بالسالب / غير نشط), each row: name, price, stock (colour), unit. FAB "منتج جديد". Scan button to jump to a product by barcode.
- **Form:** name*, category, unit*, barcodes (chips; add by scan/typing; generate internal barcode), cost, sell price*, wholesale price (flag), min stock, track stock toggle, notes, active toggle, **opening stock** (new products only), packages section (flag). Validation inline; duplicate barcode error shows the owning product. Price change warns "سيتم تسجيل تغيير السعر".
- **Detail:** stock now, movement history (type icons, qty, date, user), actions: adjust stock, damage, deactivate.

### S8. Categories & units management (simple lists with add/edit/deactivate).

### S9. Stock overview (المخزن)
Totals: stock value, items count, low-stock count, negative count. List with sorting (name, stock, value). Tap → product detail. Buttons: استلام بضاعة (flag), جرد, تسوية/تالف.

### S10. Goods receipt (استلام بضاعة) — flag
Supplier (optional, quick add), add lines (scan/search, qty, unit/package, unit cost), notes, total cost → Save. Receipts list with details.

### S11. Stock count (جرد)
- **Start screen:** choose full/partial, explanation line.
- **Counting screen:** scanner strip + list of counted items (name, counted qty with +/−, tap to type). Blind mode hides system qty. Progress: "تم جرد 124 من 480".
- **Review screen:** tabs: الفروقات (shortage/overage with value) / لم يتم جردها (full count) / الكل. Totals: قيمة العجز، قيمة الزيادة. Buttons: اعتماد الجرد (confirm dialog), حفظ مسودة، إلغاء.
- **History:** past counts with report share.

### S12. Invoices history & detail
List grouped by day: number, time, user, total, payment type badge, voided badge, customer. Filters: date, user, customer, type. Detail: lines, totals, payments, linked returns, buttons: إعادة طباعة (marks "نسخة"), مرتجع (manager+), إلغاء (manager+, open shift only), مشاركة PDF.

### S13. Returns screen
Find original invoice → select lines/qty (max returnable shown) → refund split summary → confirm → return receipt.

### S14. Customers (flag)
List with balance (red "عليه", green "له"), search, filter "عليهم مديونية", sort by balance. Detail: contact, limit, balance big, actions **سداد**, **فاتورة جديدة**, **كشف حساب**, recent activity. Payment sheet: amount (quick chips: full balance), note, confirm → payment receipt.
Statement screen: date range, running balance table, Share PDF. Debts overview: totals, aging buckets, top debtors.

### S15. Suppliers (flag): simple list/form + receipts per supplier.

### S16. Dashboard
Period selector chips: اليوم / أمس / الأسبوع / الشهر / مخصص. Cards (2-column grid): صافي المبيعات, عدد الفواتير, متوسط الفاتورة, نقدي, آجل, تحصيل مديونيات, مصروفات, الربح التقريبي (manager+). Charts: sales by hour/day; Top products list; Low-stock list; shifts table with differences; receivables (flag); backup reminder banner. Pull-to-refresh not needed (live streams) but include refresh. Tap cards to drill into the related list when feasible.

### S17. End of day (نهاية اليوم)
Checklist screen: ✔/✖ **كل الورديات مقفولة**, **اتعمل جرد** (optional, shows last count date), **اتعملت نسخة احتياطية** (today?), summary of the day (net sales, invoices, difference). Buttons: close shift, start count, backup now, share day report (PDF).

### S18. Settings (owner)
Sections: Business info, Features (flags with explanations, grouped; mode switch with warning), Receipt (format, footer, preview), Security (auto-lock, discount cap), Users (list, add/edit, reset PIN, deactivate), Backup (now, restore, auto), Numbers (invoice prefix), About (version, schema version, device code).

### S19. Users (owner)
List, add user (name, role, PIN), edit, reset PIN, deactivate. Rules from `docs/03` §3.

### S20. Backup & restore screen: last backup time, "نسخة احتياطية الآن" (share), auto-backup toggle & list of local copies, restore (owner) with validation summary and typed confirmation.

### S21. Audit log viewer (manager+): filterable list (date, user, action).

### S22. Product CSV import (manager+): pick file → map columns → preview (valid/invalid rows, duplicates) → choose duplicate policy (skip/update) → import with progress → result summary. Downloadable template.

## 5. States every screen must handle

Loading (skeleton/spinner) · Empty (message + CTA) · Error (message + retry, logged) · No permission (message) · No shift (where required) · Offline is normal (never show "no internet").

## 6. Arabic UI strings guidance

- Use simple Modern Standard Arabic with common Egyptian trade terms (آجل، وردية، جرد، مرتجع، نواقص).
- Buttons are verbs: "دفع"، "حفظ"، "تأكيد"، "إلغاء"، "إضافة".
- Error style: **what happened + what to do**. Example: "الكمية المطلوبة أكبر من المتاح (المتاح 3). عدّل الكمية أو اطلب موافقة المدير."
- Keep ARB keys structured: `sale_payButton`, `shift_closeConfirmTitle`, `error_noOpenShift`, etc. English file mirrors every key.
- Placeholders with ICU plurals for counts (Arabic plural rules!). Test `0, 1, 2, 3–10, 11+`.

## 7. Printing layouts

- **Thermal 80 mm receipt (PDF roll):** business name (bold), phone/address, invoice no. + date/time + cashier, items (name wraps, qty × price = total), subtotal, discount, **total (large)**, paid, change/remaining, footer text, "نسخة" marker for reprints, small "شكراً لزيارتكم".
- **A4 invoice:** header (logo placeholder, business info), invoice meta, customer block, items table (م، الصنف، الوحدة، الكمية، السعر، الخصم، الإجمالي), totals block, previous balance / this invoice / paid / new balance (when customer), notes, signature lines, footer.
- **Z report:** compact A4 or 80 mm.
- **Statement:** A4 table with running balance.
- All PDFs use the embedded Arabic font, RTL, and are generated offline.

## 8. Haptics & sound

Short beep asset (bundled, small wav/ogg) on successful scan; distinct low buzz on failure. Respect the device silent mode; add a setting "صوت المسح" (default on).
