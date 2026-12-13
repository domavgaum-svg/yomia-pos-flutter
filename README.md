# Yomia POS — تطبيق يومية للمبيعات والمخزون (Flutter)

![Flutter](https://img.shields.io/badge/Flutter-Dart-4B5D46?style=flat)
![Offline-First](https://img.shields.io/badge/Architecture-Offline--First-A95135?style=flat)
![RTL](https://img.shields.io/badge/UI-Arabic%20RTL-C6A66A?style=flat)

تطبيق موبايل أوفلاين (**Offline-First**) لنقاط البيع وإدارة المخزون وحسابات الآجل، مبني بـ **Flutter & Dart** وقاعدة بيانات محلية (**Drift / SQLite**) ومصمم للأنشطة التجارية الصغيرة والمتوسطة في السوق المصري.

> **Live Portfolio:** [domavgaum-svg.github.io](https://domavgaum-svg.github.io/)

---

## لقطات من التطبيق الحقيقي (Real App Screenshots)

| شاشة البيع السريع | لوحة المتابعة اليومية | إدارة المخزون |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01_pos_sale.jpg" width="230" alt="Yomia POS Sale"> | <img src="docs/screenshots/02_dashboard.jpg" width="230" alt="Yomia Dashboard"> | <img src="docs/screenshots/03_inventory.jpg" width="230" alt="Yomia Inventory"> |

---

## أبرز المميزات
- إدارة المبيعات والفواتير والمخزون وحسابات الآجل محلياً بدون الحاجة لاتصال دائم بالإنترنت.
- واجهة عربية بالكامل (`RTL`) متجاوبة وسريعة للاستخدام اليومي.
- قاعدة بيانات محلية منظمة مع اختبارات آلية (`flutter test`).

## التشغيل المحلي
```bash
flutter pub get
flutter run
```
