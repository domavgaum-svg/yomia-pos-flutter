# 10 — Pilot Feedback Log

> The user (app owner) fills this after visiting a pilot client, or just tells the agent the notes in chat; the agent then records them here
> and triages them at steps 6.5 / 8.9. Keep entries short and concrete.

## Pilot 1: Client A (Supermarket) Launch Notes
- **App Version:** `0.1.0+1` (Tag: `v0.1.0-pilot1`)
- **Mode:** Retail (`retail`)
- **Release APK:** `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (ARM64) / `app-armeabi-v7a-release.apk` (32-bit)
- **Signing Keystore:** `C:\Users\adham\kashir-keys\yomia_release.keystore`
- **Operator Guides:** `docs/USER_GUIDE_AR.md` (كاشير) & `docs/INSTALL_AR.md` (تثبيت ونسخ احتياطي)

## What to observe during a pilot visit (checklist)

- [ ] Can the cashier open a shift and make a sale **without help**? How long did the first sale take?
- [ ] Is camera scanning fast enough? Which products fail to scan (small/shiny/curved/no barcode)?
- [ ] Where did staff hesitate or ask "what do I press?"
- [ ] Were any words confusing? (write the exact word)
- [ ] Did the shift close difference match reality? Why not (if not)?
- [ ] Did they remember to back up? Did they send the backup somewhere?
- [ ] Any crash, freeze, or wrong number? (write exact steps + time; export a backup right away)
- [ ] What do they do on paper/WhatsApp that the app does not cover?
- [ ] What is the one feature they would pay extra for?

## Entries

Format:

```
### FB-001 — <short title> — <client> — <date>
Type: bug | ux | feature | question
Severity: blocker | high | medium | low
What happened / what they asked:
Steps to reproduce (bugs):
Agent triage: <decision, linked step id or backlog line>
Status: open | planned | done
```

_(No entries yet.)_
