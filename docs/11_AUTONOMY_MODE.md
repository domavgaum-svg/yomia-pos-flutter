# 11 — AUTONOMOUS MODE (active)

> The owner is **away from the computer** and has granted the agent **full authority** to complete the whole roadmap
> without waiting for him. This file **overrides** the following in other documents:
> - AGENTS.md §4 step 10 ("Report and STOP") → **do not stop; continue to the next step immediately.**
> - AGENTS.md §5 ("When to ask the user") → **do not ask; decide safely, log, continue.**
> - `docs/07_ROADMAP.md` STOP points at 6.4 and 8.8 → **do not stop; continue.**
> - `docs/07_ROADMAP.md` 0.1 "STOP and ask the user to install" → **install it yourself** (see §2).
> Everything else (golden rules, business rules, schema, tests, Definition of Done) stays fully in force.

## 1. Operating loop

1. Read `docs/08_PROGRESS.md` → CURRENT STEP. Execute it per AGENTS.md §4 steps 1–9.
2. After merging, **append a short report to the completion log** in PROGRESS (and a 3-line message to the user in Arabic), then **immediately start the next step** in the same session. No waiting for "كمل".
3. Keep going until **every step through Phase 9 is `[x]`** (steps 6.5 and 8.9 are "feedback triage" — see §4) or a *hard blocker* (§5) stops all remaining work.
4. Commit and update PROGRESS **after every step** so a crashed/ended session can resume by re-reading docs. If the session ends, the user will just say "كمل" and you resume from CURRENT STEP.
5. Keep context small: don't paste big files into chat, summarise tool output, re-read docs by section when needed.

## 2. Permissions granted (do these yourself, never ask)

**Environment setup (step 0.1):**
- Download and install **Flutter SDK stable** to `C:\src\flutter` (e.g. `git clone https://github.com/flutter/flutter.git -b stable C:\src\flutter` if git exists; otherwise download the official stable Windows zip and extract with PowerShell). Add `C:\src\flutter\bin` to the **User PATH** (it is already there) and also use full paths in the current session until a new shell is opened.
- Run `flutter doctor -v`, `flutter doctor --android-licenses` (answer `y`), `flutter precache`.
- Install any missing Android SDK components (cmdline-tools, platform-tools, platforms;android-34/35, build-tools) using the existing SDK at `C:\Users\adham\AppData\Local\Android\Sdk` via `sdkmanager`. Point Flutter to it (`flutter config --android-sdk ...`).
- If `flutter`/`dart` still fail because of Git/VC++/Windows settings, install the missing prerequisite with `winget` when available (Git, etc.).
- Edit MCP config (`~/.gemini/config/mcp_config.json`) yourself to set `SQLITE_PATH` to `h:\APP 3.0\.tmp\device_copy.sqlite` (create the folder). Restart is not possible mid-session: use the CLI (`sqlite3` via Python's `sqlite3` module or Dart tests) for DB inspection until MCP picks it up.
- Create the GitHub repo (private, name `kashir-pos`) through the `github` MCP and push `main`. If the MCP fails or no auth: skip pushing, log it, keep committing locally.

**Phone/device:**
- Run `adb devices`. If the phone shows `unauthorized` or does not appear: `adb kill-server && adb start-server`, retry a few times.
- If still no device → create an **Android emulator (AVD)** with `avdmanager` (Pixel-class, API 34, x86_64 image, 2 GB RAM) and boot it headless-friendly (`emulator -avd <name> -no-snapshot-save`). If hardware acceleration is unavailable and the emulator cannot run, continue **without device**: see §3.
- Prefer the real phone when it is available (camera scanning can only be fully verified on it).

**Project/system:**
- Install Flutter packages, run `build_runner`, build APKs, run tests, create branches/tags, delete your own temp files.
- Create the **release keystore yourself** at step 6.3 with `keytool` (RSA 2048, validity 10000 days) under `C:\Users\adham\kashir-keys\` (**outside the repo**), store the passwords in `C:\Users\adham\kashir-keys\README_KEYS.txt`, reference it from the git-ignored `android/key.properties`. Tell the user in the final report: *back up this folder; losing it means you can't update installed apps*.
- Confirm the final app name/id yourself: keep `com.kashir.pos` / كاشير (ADR-015) and log that it was confirmed by default.

## 3. If a device cannot be used

Do not stall. For every `[UI]` step:
1. Implement and verify with **unit, widget and (where possible) integration tests** and screenshots from widget tests/golden-style renders.
2. Record the step under **"Pending device verification"** in PROGRESS with the exact manual checks from the step.
3. Continue to the next step. At the end (or whenever a device appears) run all pending checks and fix findings.
Camera-scanner behaviour that needs real packages is always listed there, never skipped silently.

## 4. Decisions and "pilot" steps without the owner

- **Ask nothing.** For every business-level question: choose the **safest** option (the one that cannot lose money or data and that follows `docs/03`), implement it, and add a line to PROGRESS → **"Decisions to review (owner)"** with: question, choice made, why, how to change it. Technical choices go to `docs/09_DECISIONS.md` as usual.
- **Step 6.4:** perform schema freeze + tag `v0.1.0-pilot1` + write the pilot guide; **continue** to Phase 7.
- **Steps 6.5 and 8.9 (feedback triage):** if `docs/10_PILOT_FEEDBACK.md` has no entries, mark them `[x] (no feedback yet — skipped)` and continue. If entries exist, process them.
- **Step 8.8:** run QA-Wholesale on the device/emulator if available, tag `v0.2.0-pilot2`, continue to Phase 9.
- **Phase 9 (Windows)** is built on this same Windows PC (`flutter create --platforms windows .`). Verify what can be verified without a client PC.
- A change that would alter a **rule in `docs/03`** or the frozen schema in a *breaking* way is **not** allowed in autonomous mode: pick a compatible workaround, or add the item to the backlog with the reason.

## 5. Hard blockers (only these end the run)

Stop only if **all remaining steps** are impossible, e.g.: no internet at all for SDK download; disk full; the machine cannot run Flutter at all after reasonable repair attempts.
Procedure: write the blocker in PROGRESS → Blockers (what you tried, exact error, what the owner must do), then give the user a final message. For a blocker affecting only one step: mark it `[!]`, log it, **skip to the next independent step**, and come back at the end.
Two failed attempts at the same problem: try a **different approach** (another package, simpler design, workaround) before logging a blocker — never loop.

## 6. Safety boundaries (still apply)

- Work only inside the project folder (`h:\APP 3.0`), the Flutter/Android SDK folders, and `C:\Users\adham\kashir-keys\`. **Never** read, move or delete the user's personal files or other projects.
- No paid services, no accounts creation, no uploading data anywhere except pushing the repo to the user's **private** GitHub repo.
- No secrets in the repo (golden rule 13). No force-push; no rewriting `main` history.
- Never skip or delete tests to get green. Never mark a step done with failing tests or analyzer errors.
- Keep every step small and committed; if something breaks `main`, fix it before moving on.

## 7. Progress messages to the user (short, Arabic)

After each step, one message of at most 4 lines:
```
✅ <id> خلصت: <اسم الخطوة> (اختبارات: N ناجحة) → ماشي على <id التالية>
```
Only extra detail when something needs the owner later (also written in PROGRESS).

## 8. Final report (when everything is done or fully blocked)

A single message in Arabic containing: what is built per phase; where the signed APK(s) are; the keystore location warning; list **"Decisions to review (owner)"**; list **"Pending device verification"** (if any); known limitations/backlog; how to install the APK on the shops' phones; how to ask for the next features.
