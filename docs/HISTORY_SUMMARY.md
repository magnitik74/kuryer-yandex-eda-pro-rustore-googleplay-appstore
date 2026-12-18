# История версий и карта экосистемы («Курьер PRO Еда»)

> Сжатая выжимка устаревшей документации (`v2`–`v4`, июль–октябрь 2026). Полные старые версии сохранены в Git-истории (теги `v3.5.0+21`, `v4.1.1+91`).

---

## 1. Экосистема репозиториев (`magnitik74`)

| Репозиторий | Стек | Назначение |
| :--- | :--- | :--- |
| **`kuryer-yandex-eda-pro-rustore-googleplay-appstore`** *(текущий, зеркало GitVerse: `delivery-apps/...`)* | Flutter / Dart | Главный флагман (Android RuStore + Google Play, iOS App Store, Web). `applicationId`: `fast.courier.job`, iOS: `com.fastjob.courier.pro.eat`. |
| **`privacy-policy`** (`magnitik74.github.io/privacy-policy/`) | HTML / MD | Публичная политика конфиденциальности (Ред. 3.1) и страница поддержки (`support.html`). |
| **`kurier-pro-eda-pages`** | GitHub Pages | Публикация Web-демо и политики через `scripts/deploy-pages-local.sh`. |
| **`kuryer-pro-eda-ios`** *(бывший `pro-eda-ios-`, локально `Yeda_ios`)* | Swift / Xcode | Отдельная нативная iOS-сборка (до перехода App Store на единую Flutter-базу `v5.1`). |
| **`kuryer-dostavka-pro-android`** | Expo / RN | Смежный клиент «Доставка ПРО / Грузовой» (`com.fastjob.dostavka.gruzovoi`). |
| **`kuryer-pro-eda-web-portal`** | HTML / JS | Мультирегиональный веб-портал привлечения курьеров (RU, KZ, UZ, KG, BY). |

---

## 2. Эволюция версий

* **`v3.5.0+21` (лето 2026):** Первый стабильный Flutter-релиз «ЕдаGo» с калькулятором, выбором страны, WebView-регистрацией и Review Gate (`RatingService`).
* **`v4.1.1+91` (октябрь 2026, тег `v4.1.1+91`):**
  * Тёмная тема `#0E0E10`, 8-шаговый онбординг, GigaChat-куратор через Vercel/Firebase Functions, мультиязычность (5 стран СНГ), `targetSdk 36`, нативные пуши FCM/Local.
  * Недостатки, исправленные в `v5`: тяжёлый APK (~63,7 МБ), внешние шрифты, потеря сессии при возврате из СМС, избыточные экраны перед CTA.
* **`v5.0.0` → `v5.1.0+97` (декабрь 2026, актуальная ветка `main`):**
  * Полный переход на дизайн-систему «Чистый Нео-Финтех» (`docs/DESIGN_SYSTEM.md`), 3-экранный онбординг, 5 вкладок, 0 товарных знаков Яндекса.
  * Свой бэкенд `eda-core` на VPS (`191.217.231.15:3010`, SQLite + FTS5, `DELETE /v1/lead`).
  * Google SMS User Consent API (без `READ_SMS`) + сохранение cookies WebView ЛК.
  * Сжатие сборок: RuStore универсальный ARM APK `19.17 МБ`, Google Play AAB `21.59 МБ` (0 RuStore SDK, 16 KB page alignment).
  * Локальный `GolosText` без `google_fonts`, ленивое монтирование вкладок, обновлённые скриншоты и Политика конфиденциальности Ред. 3.1.
