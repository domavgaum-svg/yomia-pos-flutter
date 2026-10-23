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

## Dependency versions (fill at step 0.3)

| Package | Version | Notes |
|---|---|---|
| | | |
