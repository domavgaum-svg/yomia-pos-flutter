# 12 — Brand Identity: **يومية / Yomia**

> Status: proposed by the assistant, pending the owner's final approval of the name. All values below are **tokens**:
> if the owner picks another name, change §1 and the wordmark text only; colours, shapes and rules stay.
> Applying this identity to the app is **step B.1** (see §11). Assets live in `assets/brand/`.

## 1. Name

| | |
|---|---|
| Arabic (primary) | **يومية** |
| Latin | **Yomia** (pronounced *yo-mee-ya*) |
| Meaning | "اليومية" is what Egyptian shop owners call the **day's takings and the day book** — "كام اليومية النهارده؟". The app is exactly that: shifts, daily dashboard, end-of-day close. |
| Tagline (primary) | **كل يوم تمام** |
| Tagline (alt) | يومك على الحساب |
| Android id | `com.yomia.pos` (replaces placeholder `com.kashir.pos`, see ADR-017) |
| Launcher label | `يومية` (ar) / `Yomia` (en) |

**Names considered and dropped** (quick web search on 2026-10-23, not legal clearance): "كاشير" (generic — several apps already use it), "حسبة" (too close to existing *Hsabati* POS and *Hesabe*),
"زمام / Zemam" (existing Cairo-based ERP with POS), "رصيد / Rasayd", "محلي / Mahali" and "الدفتر" (existing inventory/accounts apps).
**Owner to-do before printing or advertising:** search the name on Google Play, App Store, Facebook, domain registrars and the Egyptian trademark office. The quick search found no app named *Yomia* in this field, but that is not a guarantee.

## 2. Concept of the mark

**A sunrise with a check mark.** A half sun rises over a ledger line: *a new day* (يومية) that is *in order* (تمام ✓). A second, fainter line under it evokes the day-book / receipt roll.
Rays make it read as a sun at small sizes (without rays it looked like a dome). It is geometric (circles and rounded lines only) so it is easy to draw in code, scales cleanly and prints in one colour on thermal receipts.

## 3. Colour

### Brand colours
| Token | Hex | Use |
|---|---|---|
| `brandGreen` ("أخضر النخيل") | `#0B6B5C` | primary, app bar accents, buttons, icon background |
| `brandAmber` ("شمس") | `#F5A623` | the sun, highlights, badges. **Never for small text on light backgrounds** (contrast 2:1) |
| `ink` | `#14201D` | primary text |
| `paper` | `#F7F5EF` | app background (warm ledger paper) |
| `card` | `#FFFFFF` | cards, sheets |

### Light theme roles (map into Material 3 `ColorScheme`)
| Role | Hex | Notes |
|---|---|---|
| primary / onPrimary | `#0B6B5C` / `#FFFFFF` | contrast 6.4:1 |
| primaryContainer / onPrimaryContainer | `#BFEBDF` / `#00201A` | |
| secondary / onSecondary | `#F5A623` / `#3A2400` | amber only as fill with dark text (7:1) |
| secondaryContainer / onSecondaryContainer | `#FFE2A8` / `#2B1B00` | |
| background | `#F7F5EF` | |
| surface / onSurface | `#FFFFFF` / `#14201D` | |
| onSurfaceVariant | `#4A5B56` | secondary text (≥ 4.5:1 on white) |
| outline / outlineVariant | `#8A9A95` / `#D5DDD9` | |
| error / onError | `#C73A3A` / `#FFFFFF` | contrast 5.1:1 |
| success / successContainer | `#1B7F3B` / `#D6F2DD` | overage, paid, in-stock |
| warning / warningContainer | `#8A5A00` / `#FFF1CF` | low stock, partial, caution (amber family, readable text) |
| info | `#1F5FA8` | rare |

Semantics (do not mix): **shortage / debt owed / error = red**, **overage / paid / OK = green**, **low stock / partial = amber-brown**, brand green is for *actions*, not for status.

### Dark theme (optional later; tokens ready)
background `#0F1715`, surface `#16211E`, onSurface `#E6EEEB`, primary `#6ED7C0` (onPrimary `#00382F`), primaryContainer `#0B4F44`, secondary `#F5A623`, outline `#5F706B`, error `#FF8A80`.

## 4. Typography

- **Cairo** (OFL) bundled, no runtime download. Weights to bundle: 400, 500, 700, 800 only (keeps the APK small).
- Scale: body 16/24; label 14 medium; title-medium 18 bold; title-large 22 bold; headline 28 bold; **totals/amounts 30–34 ExtraBold**.
- Money and quantities use tabular figures if the font supports `FontFeature.tabularFigures()` (verify on device; otherwise skip). Western digits (0–9).
- Wordmark: **«يومية»** in Cairo ExtraBold (800); Latin **Yomia** in Cairo ExtraBold. No letter-spacing tweaks. Colour: `brandGreen` on light, white on dark/green.
- Never fake bold/italic for Arabic; no italics at all.

## 5. Logo construction (draw in code with `CustomPainter`, canvas 512×512)

Use these numbers for `BrandMark` (so it tints/scales without extra packages). Lines are round-capped.
- Sun: half-disc, centre **(256, 313)**, radius **120**, upper half only. Colour `brandAmber`.
- Rays (5): angles **30°, 60°, 90°, 120°, 150°** measured from the +x axis going up; from radius **146** to **176**; stroke **20**. Colour `brandAmber`.
- Ledger line 1: **x 84 → 428 at y 313**, stroke **30**. Colour white on green / `brandGreen` on light.
- Ledger line 2: **x 160 → 352 at y 373**, stroke **22**, same colour at **55% opacity**.
- Check: polyline **(220,256) → (240,278) → (290,228)**, stroke **24**, round joins, colour `brandGreen` (drawn over the sun).
- Mark bounding box ≈ x 69–443, y 127–384 (aspect ≈ 1.45 : 1). Use the SVG `viewBox="60 118 392 270"`.
- **App icon:** rounded square, radius 112/512, background `brandGreen`, mark as above (white lines).
- **Lockup:** mark + wordmark. Reading order follows direction: in RTL the mark is at the **start (right)** and the Arabic wordmark to its left; in LTR mark left, "Yomia" right. Height of wordmark cap ≈ 45% of mark height. Gap = 16% of mark height.

Variants provided in `assets/brand/`:
| File | Use |
|---|---|
| `icon.svg`, `icon_1024.png` | master app icon (rounded) |
| `icon_playstore_512.png` | Play Store listing (square, no rounding — store applies mask) |
| `icon_foreground.svg`, `icon_foreground_1024.png` | Android adaptive icon foreground (inside 66% safe zone) |
| `icon_monochrome.svg`, `icon_monochrome_1024.png` | Android 13 themed icon layer |
| `mark_color.svg`, `mark_color_512.png` | mark on light surfaces (about screen, empty states) |
| `mark_mono.svg`, `mark_mono_512.png` | black-only for thermal receipts, stamps, fax-like prints |

**Clear space:** at least ¼ of the mark's width on all sides. **Minimum size:** mark 24 dp in UI; lockup 96 dp wide; printed mark 12 mm wide.
**Don'ts:** don't recolour the sun, don't put the amber mark on white without the green ledger lines (use `mark_color`), don't stretch, don't add shadows/gradients, don't place the check outside the sun, don't use the app icon rounded square inside UI (use the mark).

## 6. Iconography & shape language

- **Material Symbols Rounded** (outlined, weight 500) for UI icons; filled only for the selected nav item.
- Shapes: generous radii — cards **16**, inputs **14**, buttons **16**, bottom sheet top **28**, chips/pills fully rounded.
- Elevation: prefer 1 dp outlines (`outlineVariant`) to shadows. One soft shadow level for floating pay bar.
- Spacing grid 4 dp; screen padding 16; touch targets ≥ 48 dp, primary actions 56 dp.
- Motion: 150–250 ms ease-out; success = a short check-mark draw (the brand check) + haptic; no bouncing, no long animations at the counter.

## 7. Where the brand appears in the app

- **App icon & name:** per §5; Android `app_name` = `Yomia` (default) and `يومية` in `values-ar`.
- **Splash:** `brandGreen` background with the white/amber mark centred (no text). Android 12+ splash uses the foreground icon.
- **Setup wizard (S1) & lock screen (S2):** `BrandMark` (large) + wordmark + tagline "كل يوم تمام". After setup, the *shop's* name is the hero in the app bar, not ours.
- **Empty states:** a faint sun-on-line illustration in `primaryContainer` tones + the CTA button.
- **Success moments:** brand check animation + the word "تمام".
- **About screen:** lockup, version, "صُنع في مصر 🇪🇬" (optional), contact line (owner fills later).
- **Receipts / PDFs (important):** the **shop's name and details are the header** (it is the shop's receipt, not ours). The brand appears only as a **small footer**: `mark_mono` ~10 mm + "يومية". Controlled by a new setting **`receipt_brand_footer`** (default **on**; owner can turn it off in Settings → Receipt). Thermal output is black-and-white only.
- **Reports/Statements PDFs (A4):** shop header; footer line "أُصدر بواسطة يومية" in small grey text (same flag).
- **Share text** when sending an invoice/backup: no ads; file name carries the shop name, not the brand.

## 8. Voice & microcopy

Warm, short, respectful; Egyptian trade words, plain Modern Standard Arabic structure (see `docs/04` §6). The word **تمام** is the brand's signature for success.

| Moment | Copy |
|---|---|
| Sale saved | تمام، الفاتورة اتحفظت |
| Shift opened | يوم جديد.. الوردية اتفتحت |
| Shift closed, no difference | قفلت يومك.. تمام ✓ |
| Shift closed, shortage | الدرج ناقص 5.50 ج.م — اكتب سبب لو تعرفه |
| Backup done | تمام، النسخة الاحتياطية جاهزة — ابعتها لنفسك على واتساب |
| Empty products | لسه مفيش منتجات — ضيف أول منتج أو استورد من ملف |
| No shift | مفيش وردية مفتوحة — افتح وردية الأول |
| Error pattern | **إيه اللي حصل** + **تعمل إيه** (never blame the user) |

Don't use: slang that may offend, emoji overload (max one ✓ or one flag), English jargon in Arabic UI.

## 9. Design system notes for `stitch` / theme code

- Create design system **"Yomia"** in `stitch` with the tokens in §3–§6 and generate S4 (sale), S5 (payment), S3 (shift), S16 (dashboard) in RTL Arabic.
- Theme code: `lib/app/theme/brand_tokens.dart` (colour/spacing/radius constants), `lib/app/theme/app_theme.dart` (ThemeData built from `ColorScheme` in §3 with explicit overrides — **do not** rely on `ColorScheme.fromSeed` alone because it will shift the greens), `lib/core/widgets/brand_mark.dart` (CustomPainter per §5) and `brand_lockup.dart`.
- Add semantic colours as a `ThemeExtension<AppSemanticColors>` (success, successContainer, warning, warningContainer, info).
- Money text style: `AppText.money` (ExtraBold, tabular if available); shortage/overage use semantic colours.

## 10. Brand checklist (QA)

- [ ] Icon looks right on device in: normal, themed (Android 13+), circular/squircle masks, light and dark launchers.
- [ ] Splash shows mark on green, no flash of white.
- [ ] Contrast ≥ 4.5:1 for all text roles; amber never used for small text.
- [ ] RTL lockup order correct; mark never mirrored.
- [ ] Receipt: thermal PDF prints legibly in black only; footer toggle works; shop name is the header.
- [ ] Wordmark renders in Cairo ExtraBold everywhere (no fallback font).
- [ ] Screenshots of lock screen, shell, sale screen saved to `docs/screens/B.1/`.

## 11. Step B.1 — Apply visual identity (insert immediately after the current step)

**Goal:** the whole app wears the Yomia identity; project is renamed from the placeholder.
**Tasks:**
1. Copy `assets/brand/*` into the repo (already provided) and register `assets/brand/` in `pubspec.yaml`.
2. **Rename app identity:** Android `applicationId` → `com.yomia.pos` (leave Kotlin `namespace`/package directories as they are unless trivially safe to change; the Dart package name `kashir_pos` stays internal), `app_name` string `Yomia` (+ `values-ar/strings.xml` = `يومية`), ARB `appTitle`. Supersedes ADR-015 → write **ADR-017**. Replace "Kashir/كاشير" **working-title** mentions in `docs/` and `README.md` with "Yomia/يومية" (leave the generic word "كاشير" when it means cashier/POS).
3. **Launcher icons & splash:** generate Android mipmaps from the PNG masters using the current recommended tooling (check with `context7`/`pub.dev`, e.g. `flutter_launcher_icons` with adaptive background `#0B6B5C`, foreground `icon_foreground_1024.png`, monochrome `icon_monochrome_1024.png`; `flutter_native_splash` for splash incl. Android 12). If a tool fails, create the mipmaps with a script and commit the resources.
4. **Theme:** implement `brand_tokens.dart`, `app_theme.dart` (explicit ColorScheme, semantic extension, text theme with Cairo weights, component themes: buttons 56 dp/radius 16, inputs, chips, cards, nav bar, bottom sheets, snackbars), `BrandMark` and `BrandLockup` widgets (CustomPainter per §5) with golden-light tests (renders without exceptions at 24, 96, 512 dp; RTL lockup order).
5. Apply to setup wizard, lock screen, About, empty-state widget; success check animation widget `BrandCheck`.
6. Add setting `receipt_brand_footer` (default on) to presets/settings screen; implement the footer in thermal and A4 PDF builders (when they exist; otherwise add a TODO line in PROGRESS backlog **and** a failing-until-implemented note tied to steps 4.5/5.3/7.5/8.6).
7. Run the brand checklist (§10) on device (or note under "Pending device verification").
**Done when:** analyzer + tests green; app shows icon/name/splash/theme per this document; ADR-017 written; PROGRESS updated (B.1 `[x]`), then continue with the interrupted step.

## 12. Future brand work (backlog)

Store listing graphics (feature graphic, screenshots frames), a one-page brochure for shop owners, WhatsApp business profile picture, shop-owner "sticker" for the counter ("نتعامل بـ يومية"), optional per-shop logo upload shown in receipt header (v2).
