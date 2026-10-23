# 01 — Architecture & Conventions

> Package names below are the **chosen libraries**. Versions are intentionally NOT pinned here:
> at step 0.3 check the latest stable versions on pub.dev (via `fetch`) and API usage via `context7`,
> then record the resolved versions in `docs/09_DECISIONS.md`.

## 1. Tech stack

| Concern | Choice |
|---|---|
| Framework | Flutter (stable, ≥ 3.35) / Dart 3 |
| Local DB | `drift` + `drift_flutter` (SQLite), `sqlite3_flutter_libs`, `drift_dev` + `build_runner` (dev) |
| State management | `flutter_riverpod` (plain providers / `Notifier` / `AsyncNotifier`; **no** riverpod_generator) |
| Navigation | `go_router` |
| Barcode (camera) | `mobile_scanner` |
| Barcode (hardware/HID keyboard wedge) | Flutter `Focus`/`KeyboardListener` based listener (no package) |
| PDF + printing | `pdf`, `printing` |
| Share / files | `share_plus`, `file_picker`, `path_provider`, `path` |
| Charts | `fl_chart` |
| i18n | `flutter_localizations`, `intl`, ARB files (`ar` default, `en`) |
| Crypto (PIN hash) | `cryptography` (PBKDF2) — verify current API via context7 |
| IDs | `uuid` |
| CSV | `csv` |
| Misc | `intl` (formatting), `collection`, `meta`, `package_info_plus`, `permission_handler` only if `mobile_scanner` does not cover permission UX |
| Testing | `flutter_test`, `mocktail`, `integration_test` (device), drift in-memory (`NativeDatabase.memory()`) |
| Lints | `flutter_lints` + stricter rules in `analysis_options.yaml` (see §9) |
| **Not used** | freezed, json_serializable, riverpod_generator, bloc, get_it, hive, shared_preferences for business data |

Fonts: bundle an Arabic-friendly font (**Cairo** or **Tajawal**, OFL licence) in `assets/fonts/` — never
download fonts at runtime (offline).

## 2. Layering (feature-first, three layers per feature)

```
presentation  →  domain  →  data
(widgets,        (entities,    (drift DAOs,
 providers)       services,     repositories
                  repo ifaces)  implementations)
```

- **domain/**: pure Dart. Entities (immutable classes or records, manual `copyWith`), value types,
  services (use-cases), repository **interfaces**. No Flutter, no drift imports.
- **data/**: drift tables/DAOs live in `core/db`; feature repositories implement domain interfaces and map rows ⇄ entities.
- **presentation/**: screens, widgets, Riverpod providers/notifiers. Widgets call services through providers; they
  never touch DAOs and never do money/stock math.
- **Transactions** are opened in **services** (via a `UnitOfWork`/`db.transaction` wrapper), spanning repositories.

## 3. Folder structure

```
lib/
  main.dart
  app/
    app.dart                  # MaterialApp.router, theme, locale
    router.dart               # go_router config, redirects (setup → lock → shell)
    shell/                    # bottom nav shells per Mode
    theme/                    # colors, typography, component themes
  core/
    money/                    # Money type, parsing, formatting
    quantity/                 # Qty (milli-units) type, parsing, formatting
    db/
      app_database.dart       # drift database, connection, pragmas, migrations
      tables/                 # one file per table
      converters/
    errors/                   # AppException hierarchy
    logging/                  # logger wrapper
    permissions/              # Role, Permission, PermissionService
    settings/                 # SettingsRepository, FeatureFlags, presets
    text/                     # Arabic normalization, digit conversion
    widgets/                  # shared widgets (buttons, money text, empty state, confirm dialog)
    utils/                    # clock, id generation, debounce
  features/
    setup/        auth/        settings/
    catalog/      stock/       shifts/
    sales/        customers/   suppliers/
    reports/      backup/      printing/
      <feature>/
        data/  domain/  presentation/
  l10n/
    app_ar.arb  app_en.arb
test/                         # mirrors lib/
integration_test/
assets/fonts/
docs/
```

## 4. Core types

### Money
- `Money` is a small immutable wrapper around `int piasters`. Operations: `+ − * (int)`, comparison,
  `percentOf(int percent)`, `mulQty(Qty q)`, `isNegative`, `abs`.
- **Rounding:** half-up (away from zero for positives). Single place: `Money.roundDiv(numerator, denominator)`.
- `Money.fromInput(String)` parses user input: accepts Arabic-Indic digits (٠-٩), Arabic decimal separator `٫`,
  thousands separators (`,` `٬`), at most 2 decimals; returns error type on invalid input.
- Format: `1,234.50` + currency suffix `ج.م` (RTL aware). Zero decimals are shown only when needed? **No:** always show 2 decimals for amounts.

### Qty
- `Qty` wraps `int milli` (×1000). Units that disallow fractions (`allow_fraction=false`) must have `milli % 1000 == 0`.
- `Qty.fromInput`, format (`2`, `2.5`, `0.250` → trim trailing zeros, max 3 decimals).
- Line total: `lineTotal = Money.roundDiv(qty.milli * unitPrice.piasters, 1000)`.

### Time
- All timestamps stored as **UTC epoch milliseconds (int)** via a custom converter (not drift's default seconds).
- Local display uses device timezone. "Business day" = local date shifted by `business_day_start_hour`.
- Inject a `Clock` (interface) everywhere; never call `DateTime.now()` in services (tests need control).

### IDs
- Integer autoincrement `id` (local FK). Plus `uuid` (v4 text, unique) on main entities for future sync.

## 5. Error handling

```
AppException (abstract, has code + Arabic-mappable key)
 ├─ ValidationException(field, key)
 ├─ BusinessRuleException(key)          // e.g. NoOpenShift, InsufficientStock, CreditLimitExceeded
 ├─ NotFoundException(entity)
 ├─ PermissionDeniedException(permission)
 └─ DataIntegrityException(details)     // should never happen; logged loudly
```
- Services throw `AppException` subclasses. Presentation maps `key` → ARB message and shows a friendly dialog/snackbar
  saying **what happened and what to do**. Unknown exceptions → generic message + logged with stack trace.
- A global error handler (`FlutterError.onError`, `PlatformDispatcher.instance.onError`) logs; never crash silently.

## 6. State management conventions (Riverpod)

- `Provider` for services/repositories (wired to `AppDatabase` provider).
- `StreamProvider` for DB-backed lists that must live-update (drift `.watch()`), always **limited/paginated**.
- `AsyncNotifier` for screens with actions (checkout, shift close). Expose immutable state classes.
- Cart state: `CartNotifier` holds an immutable `Cart` object; **all** totals come from `CartCalculator` (domain).
- No global mutable singletons; override providers in tests.

## 7. Database access rules

- Open with `PRAGMA foreign_keys = ON`, `journal_mode = WAL`, `synchronous = NORMAL` (FULL acceptable if perf allows),
  `busy_timeout`. Run `PRAGMA integrity_check` on demand (backup/restore) and optionally on startup after crash flag.
- Database file in the app's private documents directory (`getApplicationDocumentsDirectory`).
- DAOs expose typed queries; no raw SQL in presentation. Complex aggregates use drift `customSelect` inside DAOs with tests.
- **Never** `UPDATE`/`DELETE` posted records (see Golden Rules). Soft-delete master data (`is_active = 0`).
- Pagination: list queries take `limit/offset` or keyset; never load unbounded lists into memory.
- Indexes defined in `docs/02`; add `EXPLAIN QUERY PLAN` checks for report queries in step 6.1.
- Migrations: `schemaVersion` + `onUpgrade` stepwise (`from1to2`, ...). Use drift's schema dump + `SchemaVerifier`
  tests (see `docs/06`). Before any migration runs on a real device, create an automatic file backup copy.

## 8. Security

- **PIN**: 4–6 digits. Stored as PBKDF2-HMAC-SHA256 hash with per-user random salt and high iteration count (verify
  recommendation via context7). Compare in constant time. Failed-attempt counter with escalating lockout (see rules).
- **Recovery code** generated at setup, shown once, stored hashed; resets owner PIN.
- No DB encryption in v1 (logged as decision/backlog). Android: set `android:allowBackup="false"` (backups are done by our own export).
- Permissions: Android `CAMERA` only. No storage permission (use SAF/share intents). No internet permission in release manifest
  (debug builds keep it automatically for tooling — verify release manifest has none).
- Logs must not contain PINs, hashes, customer phone numbers, or full invoice payloads.

## 9. Code style & lints

- `analysis_options.yaml`: include `flutter_lints`, enable `strict-casts`, `strict-inference`, `strict-raw-types`; add rules:
  `prefer_const_constructors`, `avoid_print`, `always_declare_return_types`, `unawaited_futures`, `prefer_final_locals`,
  `require_trailing_commas`, `directives_ordering`, `avoid_dynamic_calls`, `use_build_context_synchronously`.
- Files `snake_case.dart`; classes `PascalCase`; providers `camelCaseProvider`.
- One public class per file for services/entities. Max ~300 lines per file; split otherwise.
- Prefer `final`, immutability, `sealed` classes / enums with exhaustive `switch`.
- Comments: explain **why**, in English. Public domain APIs get doc comments.
- No `dynamic`, no `!` on nullable without a reason comment.
- Generated files (`*.g.dart`) are committed? **No** — add to `.gitignore`; CI/dev runs `build_runner`. (Document the command in README.)

## 10. Build & run

- Dev: `flutter run` on device/emulator; codegen: `dart run build_runner build --delete-conflicting-outputs`.
- Tests: `flutter test`; device integration: `flutter test integration_test`.
- Release (step 6.3): `flutter build apk --release` (and `--split-per-abi` option), signed with the owner's keystore
  referenced from `android/key.properties` (**git-ignored**).
- App id placeholder: `com.kashir.pos`; display name "كاشير" (placeholder — see decision log).

## 11. Barcode input architecture

Two independent sources feed one `BarcodeService`:
1. **Camera**: `BarcodeScannerWidget` (mobile_scanner) with torch toggle, permission-denied UI, debounce
   (same code ignored within 1200 ms), success beep + haptic, error buzz on unknown code.
2. **Hardware scanner** (Bluetooth/USB acts as keyboard): `HardwareScannerListener` captures rapid keystrokes ending with
   Enter (inter-key gap < 50 ms, length ≥ 4) when no text field is focused, or from a dedicated focused hidden field on the sale screen.

`BarcodeService.lookup(String raw)` normalizes (trim, remove control chars, keep leading zeros) and resolves a
`product_barcodes` row (or package barcode) → `ScanResult.product(...) | ScanResult.notFound(code)`.

## 12. Printing & documents

- v1: generate **PDF** (80 mm thermal-style roll page, or A4) with `pdf` + Arabic font embedded; share via `share_plus`
  or print via `printing`. Direct Bluetooth ESC/POS printing is backlog.
- PDF builders are pure functions in `features/printing/` taking immutable view-models (testable, golden-light tests = text presence).
- Arabic shaping/RTL in `pdf`: use the embedded font and `TextDirection.rtl`; verify visually on device.

## 13. Logging

- Thin wrapper around `dart:developer` `log` (levels: debug/info/warn/error). `print` is banned.
- Log business events at info (shift opened/closed, invoice created id/number, backup done) **without** sensitive payloads.
- Audit log (DB) is separate and is for business accountability (see `docs/02` `audit_log`).
