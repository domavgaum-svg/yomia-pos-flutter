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

### FB-001 — شاشات معلقة ومستطيلات بيضاء عند إدخال البيانات — Client A (Supermarket) — 2026-10-25
- **Type:** bug
- **Severity:** blocker
- **What happened / what they asked:**
  عند الضغط على المنتجات أو فتح الفواتير المعلقة أو شاشات الجرد تظهر الشاشة على شكل مستطيل أبيض فارغ أو تنضغط بسبب مساحة الكيبورد، وتتجمد بعض الشاشات في الأجهزة ذات الدقة العالية.
- **Steps to reproduce (bugs):**
  1. الدخول على شاشة البيع وتعليق فاتورة ثم الضغط على الفواتير المعلقة.
  2. فتح شاشة تفاصيل المنتج أو مراجعة الجرد بوجود حقل إدخال نشط.
- **Agent triage:**
  تم توحيد كافة الشاشات المنبثقة تحت `showAppSheet` و `AppSheetContainer` مع إزالة تكرار `viewInsets.bottom`، وضبط `resizeToAvoidBottomInset: false` في شاشات الجرد، وعمل `FocusScope.unfocus()` التلقائي قبل الانتقال بين الشاشات.
- **Status:** done

### FB-002 — غياب التنبيه الحركي والصوتي عند مسح الباركود وتعطل الكاميرا — Client A (Supermarket) — 2026-10-25
- **Type:** ux / bug
- **Severity:** high
- **What happened / what they asked:**
  الكاشير في السوبر ماركت متعود يسمع "بييب" واهتزاز في اليد لتأكيد قراءة الباركود بسرعة بدون النظر للشاشة كل مرة. كما ظهرت رسالة "الكاميرا غير متاحة" عند الانتقال بين شاشة البيع وإضافة صنف من شاشة المنتجات.
- **Steps to reproduce (bugs):**
  1. مسح باركود منتج في شاشة البيع (لم يصدر اهتزاز أو صوت تنبيه).
  2. ترك الكاميرا مفتوحة في شاشة البيع ثم الذهاب لشاشة المنتجات ومحاولة مسح باركود صنف جديد.
- **Agent triage:**
  1. ترقية كود الأندرويد الأصلي في `MainActivity.kt` لاستخدام `VibrationEffect.createOneShot(120)` بدلاً من الـ waveform، وتوجيه النغمة لقناة `STREAM_NOTIFICATION` لضمان الصوت حتى لو كانت الميديا مكتومة.
  2. تحرير الكاميرا تلقائياً فور تبديل التبويبات مع مهلة 650ms لتحرير الحساس بالكامل وإضافة محاولة تلقائية في `BarcodeScannerWidget`.
- **Status:** done
