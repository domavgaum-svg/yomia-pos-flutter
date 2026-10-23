# AGENTS.md — READ THIS FIRST, EVERY SESSION

> ## ⚡ AUTONOMOUS MODE IS ACTIVE — read `docs/11_AUTONOMY_MODE.md` right after this file.
> The owner is away and has granted full authority. **`docs/11` overrides §4 step 10 (no stopping after a step),
> §5 (do not ask the user; decide safely and log), and the STOP points in the roadmap.**
> Keep working step after step, without waiting for "continue", until the whole roadmap is done.

> This file is the entry point. Everything the agent needs to build this project
> without asking questions is in this file and in `docs/`. Follow it literally.

## 1. What this project is

An **offline-first Flutter app** (working title **"Kashir" / كاشير**) for small and
medium Egyptian businesses. One codebase, one app. Behaviour is controlled by a
**Mode** (`retail` | `wholesale`) plus **feature flags** (see `docs/00_PROJECT_OVERVIEW.md`).

Two pilot clients drive the first releases:

- **Client A — small supermarket.** Staff are not tech-savvy. Phone-based POS,
  camera barcode scanning, shifts, daily dashboard, end-of-day stock count.
- **Client B — mid-size wholesaler.** Invoices, credit customers (آجل), warehouse
  stock, fully offline. Phone now, Windows PC later.

Out of scope for this repo: the third client's ordering/delivery app (separate project).

## 2. Document map

| File | Purpose |
|---|---|
| `AGENTS.md` | This file. Rules, workflow, protocol. |
| `docs/00_PROJECT_OVERVIEW.md` | Vision, clients, scope, modes, feature flags, glossary. |
| `docs/01_ARCHITECTURE.md` | Stack, packages, folder structure, layering, conventions. |
| `docs/02_DATABASE_SCHEMA.md` | Every table, column, constraint, index, derived queries. |
| `docs/03_BUSINESS_RULES.md` | Exact rules for shifts, sales, returns, credit, stock, counts, reports. |
| `docs/04_SCREENS_AND_UX.md` | Screen specs, navigation, Arabic UX rules, glossary of UI terms. |
| `docs/05_MCP_PLAYBOOK.md` | Which MCP server to use when, and how. |
| `docs/06_TESTING.md` | Test strategy and **numeric fixtures** that must pass. |
| `docs/07_ROADMAP.md` | **The map.** All phases and steps with acceptance criteria. |
| `docs/08_PROGRESS.md` | **State.** Current step pointer, step statuses, blockers, backlog. |
| `docs/09_DECISIONS.md` | Decision log (ADR). Append new decisions here. |
| `docs/10_PILOT_FEEDBACK.md` | Template/log for client feedback. |
| `docs/12_BRAND_IDENTITY.md` | **Name (يومية / Yomia), logo, colours, typography, microcopy, step B.1.** Assets in `assets/brand/`. |
| `docs/11_AUTONOMY_MODE.md` | **Autonomous mode: permissions, no-stop loop, blockers. Overrides §4.10 and §5.** |

## 3. Session start protocol (mandatory)

1. Read this file.
2. Read `docs/11_AUTONOMY_MODE.md`. Open `docs/08_PROGRESS.md` and find **CURRENT STEP**.
3. Open that step in `docs/07_ROADMAP.md`, and read every doc section it references.
4. Skim `docs/09_DECISIONS.md` for anything that affects the step.
5. Run `git status` and `git branch`. Working tree must be clean; if not, understand why before continuing.
6. **Brand rule:** if `docs/12_BRAND_IDENTITY.md` exists and `docs/08_PROGRESS.md` has no row for step `B.1`, insert
   `- [ ] B.1 Apply visual identity (docs/12 §11)` **immediately after the current step** and make it the new CURRENT STEP
   (it is small and must be done before further UI work). Use the brand tokens (colours, fonts, copy) in every screen built afterwards.
7. Tell the user (in Arabic, one or two lines) which step you are starting. Then work.

## 4. The step loop

When the user says **"كمل" / "continue" / "next"** (or gives the first instruction), do exactly this:

1. **Plan.** For logic-heavy steps (shifts, checkout, returns, ledger, counts, migrations) use the
   `sequential-thinking` MCP before writing code.
2. **Verify packages.** Before using any package API, check current docs with `context7`
   (and `pub.dev` via `fetch` for latest versions). **Never rely on memory for package APIs or versions.**
3. **Branch.** `git checkout -b step/<id>-<slug>` (e.g. `step/2.2-products-crud`).
4. **Implement** following `docs/01`, `docs/02`, `docs/03`, `docs/04`. Business logic goes in
   pure-Dart services, UI stays thin.
5. **Test.** Write the tests listed in the step and in `docs/06_TESTING.md`. Run `analyze_files`
   and `run_tests` through the Dart MCP. Everything must pass with zero analyzer warnings.
6. **Verify on device** for any UI step: install/run via the `android` MCP, take a screenshot,
   exercise the flow, check `logcat` for exceptions. See `docs/05`.
7. **Update docs** if you changed anything they describe (schema → `docs/02` + ERD diagram;
   rule → `docs/03`; screen → `docs/04`). Record non-trivial choices in `docs/09_DECISIONS.md`.
8. **Update `docs/08_PROGRESS.md`:** mark the step `DONE` with date and commit hash, add any new
   backlog items, move **CURRENT STEP** to the next step.
9. **Commit & merge.** Commit message: `step(<id>): <summary>`. Merge branch into `main`
   (fast-forward or squash). Delete the branch.
10. **Report briefly and CONTINUE** (autonomous mode, `docs/11`): add the step to the completion log,
    send the short message from `docs/11` §7, and start the next step immediately. (In non-autonomous mode this
    would be: send the full report in §8 and STOP until the user says to continue.)

Never skip a step. Never start step N+1 while step N has unmet acceptance criteria.
In autonomous mode, run steps back-to-back until the roadmap is complete.

## 5. When to ask the user (NOT in autonomous mode — see `docs/11` §4)

In autonomous mode you never wait for answers: choose the safest option, log it under "Decisions to review (owner)"
in PROGRESS, and continue. The list below is what would normally require the owner:

Ask only for **big, irreversible, or business-level** matters:

- A change to a rule in `docs/03` or to the data model after the schema is frozen.
- Anything that costs money, needs an account, or sends data off the device.
- Deleting or migrating real client data.
- Installing system software (Flutter SDK, Android SDK) — **autonomous mode: allowed, do it yourself** (`docs/11` §2).
- Creating the GitHub repo — **autonomous mode: create private `kashir-pos`.**
- Release signing keystore — **autonomous mode: create it yourself outside the repo** (`docs/11` §2).
- A genuine contradiction between documents.
- You failed twice at the same problem (log it under **Blockers** in PROGRESS, then ask).

For everything else: **decide, implement, and log the decision** in `docs/09_DECISIONS.md`.
Do not ask the user about technical details they cannot judge.

## 6. Golden rules (non-negotiable)

1. **Money is an integer number of piasters** (قروش). Never `double`. 1 EGP = 100.
2. **Quantities are integer milli-units** (×1000) so 2.5 kg = 2500. Never `double`.
3. **Stock is derived** from `stock_movements`. No editable "current stock" number.
4. **Customer balance is derived** from `customer_ledger`. No editable balance.
5. **Posted records are immutable:** invoices, stock movements, ledger entries, closed shifts.
   Corrections are made by *new reversing records* (return, void, adjustment), never by editing.
6. **Every multi-table write happens in ONE database transaction**, inside a service — never in UI code.
7. **No sale without an open shift.**
8. **Offline-first.** The app must never require internet. No network calls at runtime, no analytics, no telemetry, no remote config.
9. **Business logic lives in `domain/` services (pure Dart) and is unit-tested.** Widgets contain no money/stock/shift math.
10. **Arabic + RTL first.** All user-visible text lives in ARB files. No hard-coded strings in widgets.
11. **Snapshot** product name, unit, price and cost into `invoice_items` at sale time.
12. **Schema versioning:** after the schema is frozen (step 6.4) never edit a released version; add a new version + migration + migration test.
13. **No secrets in the repo** (keystores, tokens, passwords). No personal data in logs.
14. **Any logic touching money, stock, shifts or ledger requires tests** (see `docs/06`).
15. **No orphan TODOs.** Every `TODO` in code must have a matching backlog line in PROGRESS.
16. **One feature = one flag when it is optional per client.** Client-specific requests are implemented
    behind a feature flag in the same codebase, never as a fork.

## 7. Definition of Done (every step)

- [ ] All tasks and acceptance criteria of the step are met.
- [ ] `analyze_files` clean (no errors, no warnings).
- [ ] All tests pass (`run_tests`); new logic has tests.
- [ ] UI steps: verified on device/emulator, screenshot taken, no exceptions in logcat, RTL looks right.
- [ ] No hard-coded user-facing strings; ARB updated (ar + en).
- [ ] Docs updated (schema/rules/screens/decisions as needed).
- [ ] `docs/08_PROGRESS.md` updated; **CURRENT STEP** advanced.
- [ ] Committed with `step(<id>): ...` and merged to `main`.

## 8. Report format (after each step, in simple Egyptian Arabic)

```
✅ خلصت الخطوة <id>: <اسم الخطوة>
- اللي اتعمل: <3–6 نقاط قصيرة>
- جرّبه بنفسك: <خطوات بسيطة على التليفون: افتح كذا، دوس كذا، المفروض يحصل كذا>
- الاختبارات: <عددها ونتيجتها>
- ملاحظات/قيود: <لو في>
- الخطوة الجاية: <id + الاسم> — قولّي "كمل" لما تحب.
```

## 9. Communication & language

- Talk to the user in **simple Egyptian Arabic**, short and clear. The user is learning-by-building; explain
  *why* briefly when a choice matters, but do not lecture.
- App name is **يومية / Yomia** (see `docs/12`); "Kashir" was only a working title.
- Code, identifiers, commit messages, and `docs/` are in **English**. UI strings are Arabic (primary) + English (ARB).
- Use "آجل" for credit sales, "وردية" for shift, "جرد" for stock count, "مرتجع" for return.

## 10. Environment notes

- Development machine: Windows, project at `h:\APP 3.0`. Flutter/Dart SDK is missing at start → step 0.1 installs it
  yourself (`docs/11` §2). `dart mcp-server` ships with the Dart SDK.
- MCP servers to use: `dart`, `sqlite`, `sequential-thinking`, `android`, `context7`, `github`,
  `stitch`, `mermaid`, `tieline`, `fetch`. Ignore `godot`, `data-agent-kit-*`, `gemini-api-docs`. See `docs/05`.
- Git: `main` is always releasable. Work happens on `step/*` branches. Tag releases `vX.Y.Z-<label>`.

## 11. If something is unclear

Order of authority when documents seem to conflict:
`docs/03_BUSINESS_RULES.md` > `docs/02_DATABASE_SCHEMA.md` > `docs/01_ARCHITECTURE.md` >
`docs/04_SCREENS_AND_UX.md` > `docs/07_ROADMAP.md`. If still ambiguous, pick the safest option
(the one that cannot lose money or data), log it in `docs/09_DECISIONS.md`, and continue.
