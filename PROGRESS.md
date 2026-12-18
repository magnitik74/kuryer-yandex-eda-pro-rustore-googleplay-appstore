# PROGRESS.md — Курьер PRO Еда (`v5.1`)

Актуальный срез состояния проекта для быстрого старта/продолжения в любой сессии без расхода токенов на перечитывание истории.

---

## 1. Единый репозиторий и окружение (после объединения 18.12.2026)

- **Единственная рабочая папка:** `C:\Project\kuryer-yandex-eda-pro-v5.0.0`
  - Главная ветка: **`main`** (объединена с `v5.0.0`; предыдущая боевая `4.1.1+91` зафиксирована Git-тегом `v4.1.1+91` на коммите `7749c75`).
  - Текущая проверенная версия: **`5.1.0+97`** (CI Run `50047760060` GREEN).
  - Android `applicationId`: `fast.courier.job` | iOS `bundleId`: `com.fastjob.courier.pro.eat`.
  - ASO-тексты Google Play (5 стран) и `aso-play.js` перенесены в `aso/google_play/`.
- **VPS (`191.217.231.15`, Москва):**
  - Бэкенд проекта: **`eda-core`** (`/var/www/eda-core`, PM2 порт `3010`, SSL `https://eda.191.217.231.15.sslip.io`, SQLite + FTS5: 46 статей БЗ / 331 чанк, `DELETE /v1/lead` реализован).
  - Соседний сервис **`ydostavka`** (`/var/www/ydostavka`, порт `3000`, `https://191.217.231.15.sslip.io`) — **НЕ ТРОГАТЬ**.
  - **Портал раздачи тестовых APK на телефон:** **`http://191.217.231.15:8088`** (`/var/www/eda-core/dl/`). Все тестовые сборки отдавать пользователю строго через `:8088` (локальный `curl.exe` проверять с флагом `--noproxy "*"`).

---

## 2. Что уже сделано и проверено на живом телефоне (POCO `2305EPCC4G`, 32-bit `armeabi-v7a`)

1. **SMS Auto-Fill и живучесть WebView (`+93`):**
   - Подключён Google SMS User Consent API (`SmsConsentHandler.kt` + `MainActivity.kt` + `sms_consent_service.dart`) без разрешения `READ_SMS` + JS-автоподстановка кода в `StatWebViewScreen` и зелёная плашка-дублёр.
   - `launchMode="singleTask"`, `RENDERER_PRIORITY_IMPORTANT`, `CookieManager.flush()`, бесшовный возврат без мелькания онбординга.
2. **Дизайн-система `v5.1` «Чистый Нео-Финтех» (`+94`, `docs/DESIGN_SYSTEM.md`):**
   - Белый холст `#FFFFFF`, плоские тональные Bento-карточки `#F5F3EF`, тёплый графит `#1F1714`, акцент `#FFD600`, изумрудный `#009E52`, 0 системных эмодзи, 5 вкладок (`Главная | Помощник | Доход | Мой путь | Профиль`), без товарных знаков Яндекса.
   - 3-экранный онбординг (`onboarding_v51_screen.dart`), конверсионная Главная (`home_hub_tab.dart`), двухсоставной Профиль (`profile_screen.dart`: создание профиля + полное удаление данных `DELETE /v1/lead`).
3. **Сжатие APK `57.09 МБ → 19.17 МБ` и единый универсальный ARM-файл (`+95`–`+97`):**
   - Удалены старые ассеты v4, графика `assets/v51/*` переведена в WebP (`0.63 МБ`), вырезаны `x86` / `x86_64`.
   - `releases\RuStore\app-rustore-release.apk` (`19.17 МБ`, `arm64-v8a` + `armeabi-v7a`, выгружен на `:8088`).
   - `releases\GooglePlay\app-googleplay-release.aab` (`21.59 МБ`, `0` RuStore SDK, `0` `x86`/`x86_64`, 16 KB aligned).
4. **Плавность, сплэш, скриншоты и политика (`+96`–`+97`):**
   - `google_fonts` удалён, `AppTypography` на `const TextStyle` с локальным `GolosText`, ленивое монтирование вкладок (`_mountedTabs`), `cacheWidth` + `precacheImage`.
   - Конверсионный блок на Главной всегда доступен, сохраняются `last_cabinet_url` и cookies WebView.
   - Обновлённый белый сплэш `v5.1`, свежие скриншоты в `releases\StoreScreenshots\` (1–2 без изменений, 3–5 обновлены), Политика конфиденциальности Редакция 3.1 (`docs/privacy_policy.md` + `https://magnitik74.github.io/privacy-policy/`).

---

## 3. План дальнейшего развития (`v5.2+`)

1. **Сквозная аналитика ЦД-20:** боевой `utm_mode = per_lead` на `eda-core` и склейка статусов/CSV из `partners-app.yandex.ru`.
2. **Телеметрия и возврат пользователей:** ключи MyTracker, RuStore Push, Tracer и сервисный JSON для FCM (авто-пуши бросившим регистрацию).
3. **iOS / App Store (`v5.1`):** сборка и релиз `.ipa` из единой Flutter-базы (после этого можно архивировать отдельный Swift-проект `Yeda_ios`).
4. **Автотесты критической воронки:** покрыть в `test/` Review Gate (изоляция сторов), калькулятор и SMS/WebView-сценарии.
