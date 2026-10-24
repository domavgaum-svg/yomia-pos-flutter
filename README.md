# يومية (Yomia POS) — كل يوم تمام

تطبيق نقاط بيع (POS) وإدارة مخزون وحسابات آجل أوفلاين (Offline-First) مبني بإطار عمل Flutter، مصمم للأنشطة التجارية المتوسطة والصغيرة (تجزئة وجملة) في السوق المصري.

## وثائق المشروع والتعليمات

- انظر ملف [AGENTS.md](AGENTS.md) للقواعد العامة وبروتوكول التطوير.
- جميع وثائق البنية، والبيانات، وقواعد الأعمال موجودة في مجلد [`docs/`](docs/).

## التشغيل والتطوير (How to run)

```bash
# تشغيل التطبيق في وضع التطوير
flutter run

# تشغيل على جهاز أندرويد محدد
flutter run -d <device_id>
```

## توليد الأكواد (Code Generation)

```bash
dart run build_runner build --delete-conflicting-outputs
```

## الاختبارات (Testing)

```bash
# تشغيل جميع الاختبارات
flutter test

# فحص جودة الكود والـ Analyzer
flutter analyze
```
