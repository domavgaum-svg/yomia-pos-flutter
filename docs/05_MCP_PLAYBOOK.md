# 05 — MCP Playbook

> Tool names differ between MCP servers and versions. **At the start of step 0.1 list the tools each server exposes** and record the
> real names in `docs/08_PROGRESS.md` → "Tool inventory". Use the roles below, not assumed tool names.

## 1. Servers: use / ignore

| Server | Use? | Role in this project |
|---|---|---|
| `dart` (Dart & Flutter MCP) | **Core** | analyze, run tests, pub add/get, format, hot reload/restart, runtime errors, widget tree |
| `sqlite` | **Core** | inspect schema and run read-only queries on a **host copy** of the DB |
| `sequential-thinking` | **Core** | plan complex logic before coding |
| `android` | **Core** | install/run, screenshot, UI tree, tap/type, logcat, adb file pull |
| `context7` | **Core** | up-to-date docs for drift, riverpod, go_router, mobile_scanner, pdf, etc. |
| `github` | Core | repo, branches, PRs, issues, tags/releases |
| `stitch` | Design | generate/iterate screen designs and a design system |
| `mermaid` | Docs | ERD, state diagrams, flows → `docs/diagrams/*.mmd` |
| `tieline` | Safety | blast-radius analysis before touching shared core code |
| `fetch` | Utility | pub.dev pages, Flutter docs, changelogs |
| `figma` / `postman` | Optional | only if the user supplies Figma designs / a backend appears |
| `godot`, `data-agent-kit-*`, `gemini-api-docs` | **Ignore** | irrelevant; do not call |

## 2. When to use what (workflow mapping)

| Moment in the step loop | Tool |
|---|---|
| Before coding complex logic | `sequential-thinking`: state the invariants, edge cases, test list |
| Before using a package API | `context7` (resolve library → query docs); `fetch` pub.dev for latest version/changelog |
| Adding a dependency | `dart` MCP `pub add` (never hand-edit versions blindly); then `pub get` |
| After every code change | `dart` MCP: format, `analyze_files` |
| Running tests | `dart` MCP `run_tests` (or `flutter test` in terminal if MCP lacks a feature) |
| Code generation (drift) | `dart run build_runner build --delete-conflicting-outputs` in terminal |
| Designing a major screen | `stitch`: generate 1–2 options, pick, note decisions; keep consistent design system |
| Diagram needed/changed | `mermaid` → write to `docs/diagrams/` and embed/refresh in docs |
| Before editing shared core (money, db, stock/ledger/shift services) | `tieline` blast-radius check; then run **all** tests |
| Running the app / UI check | `android`: list devices → install/run → screenshot → inspect UI tree → interact → read logcat |
| Inspecting real data after manual testing | pull DB from device (§3) → `sqlite` MCP read-only queries |
| Git | `github` MCP or git CLI: branch, commit, merge, tag |

## 3. Inspecting the app's database with the `sqlite` MCP

The SQLite MCP reads a file on the **host** (configured by `SQLITE_PATH` in `~/.gemini/config/mcp_config.json`). The app DB lives on the device/emulator, so:

1. **Debug build only.** Pull a copy (replace `<pkg>`; path may differ with `drift_flutter` — check where `getApplicationDocumentsDirectory` points,
   typically `/data/data/<pkg>/app_flutter/` for documents and `/data/data/<pkg>/databases/`):
   ```
   adb exec-out run-as <pkg> cat app_flutter/<dbname>.sqlite > .tmp/device_copy.sqlite
   ```
   If the DB is in WAL mode also pull `-wal` and `-shm` files, or first trigger an in-app "export backup" (which does `VACUUM INTO`) and pull that file.
2. Point `SQLITE_PATH` at the copy (ask the user to update the config path and restart the session **only if** the path is not already set to `.tmp/device_copy.sqlite` — set this as the standard path at step 0.1 or 1.2 so no repeated edits are needed).
3. Run read-only queries to verify results against the expected numbers from `docs/06`.
4. `.tmp/` is git-ignored. Never commit database copies.

Prefer **Dart tests with in-memory drift** for correctness checks; use the `sqlite` MCP for ad-hoc inspection and bug hunting.

## 4. `android` MCP checklist for UI verification

1. List devices; if none, tell the user to connect a phone with USB debugging or start an emulator (low-RAM profile recommended for perf checks).
2. Install/run the debug build (or `flutter run -d <id>`).
3. Navigate the flow described in the step's "Manual check"; take a screenshot at each key screen and **look at it** (RTL alignment, truncation, overflow, contrast).
4. Dump the UI tree if elements are not tappable by label; verify semantic labels exist for key buttons.
5. Read `logcat` filtered on the app package and `flutter`: no exceptions, no `RenderFlex overflow`, no `setState` after dispose.
6. Test with: font scale 1.3, Arabic locale, airplane mode on, screen rotation (should stay portrait).
7. Save notable screenshots under `docs/screens/<step>/` only when the step asks for it (keep repo small).

## 5. `sequential-thinking` usage template

For steps flagged **[THINK]** in the roadmap, before coding produce (in thought steps): (1) invariants that must always hold,
(2) the transaction sequence, (3) failure modes and what rollback must guarantee, (4) the list of test cases with expected numbers,
(5) decisions to log. Then implement tests first when practical.

## 6. `tieline` usage

If `tieline` exposes blast-radius/dependency analysis: before changing `core/money`, `core/db`, `shifts`, `sales`, `stock`, `customers` services, run it on the files to change and list affected modules; make sure each affected module has passing tests afterwards. Record unexpected dependencies in `docs/09_DECISIONS.md`.

## 7. `github` usage

- Step 0.2: ask the user once for repo name/visibility (default private), create it, push `main`.
- Per step: branch `step/<id>-<slug>`; commit `step(<id>): ...`; merge to `main`; push. Use PRs only if the user asks.
- Tags: `v0.1.0-pilot1` (release 1 candidate), `v0.2.0-pilot2`, etc. Release notes (Arabic summary + English changelog) in GitHub releases; attach APK only if repo is private.
- Issues: mirror PROGRESS backlog items only if the user wants; otherwise PROGRESS is the single backlog.
- Never commit: keystores, `key.properties`, `.env`, `*.sqlite`/`*.db`, generated `*.g.dart`, `.tmp/`.

## 8. `stitch` usage

- Create (or reuse) a design system named "Kashir" with: primary/accent colours, Cairo/Tajawal typography, 16dp radii, large touch targets.
- For each major screen (S4 sale, S5 payment, S3 shift, S16 dashboard, S6 wholesale invoice, S11 count) generate **RTL Arabic** designs and review before coding.
- Implementation must follow the chosen design but remain Flutter-native widgets (do not paste generated HTML).

## 9. Failure handling

- MCP tool fails or is missing → fall back to CLI (`flutter`, `dart`, `adb`, `git`) and note it in PROGRESS "Tool inventory".
- Package API differs from memory → trust `context7`/official docs, not memory.
- Two failed attempts at the same problem → write it in **Blockers** with what you tried, then ask the user.
