# PROGRESS.md — Курьер PRO Еда (`v5.1`)

Актуальный срез состояния проекта для быстрого старта/продолжения в любой сессии без расхода токенов на перечитывание истории.

---

## 1. Единый репозиторий и окружение (после объединения 18.12.2026)

- **Единственная рабочая папка:** `C:\Project\kuryer-yandex-eda-pro-v5.0.0`
  - Главная ветка: **`main`** (объединена с `v5.0.0`; предыдущая боевая `4.1.1+91` зафиксирована Git-тегом `v4.1.1+91` на коммите `7749c75`).
  - Текущая проверенная версия: **`5.2.0+98`** (CI Run `50288056378` GREEN; RuStore `versionId: 2065039441` отправлена на модерацию с `publishType: INSTANTLY`).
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

## 3. Актуальный план и статус `v5.2` (упрощённый высококонверсионный контур)

> **Стратегическое решение (18.12.2026):** для органического ASO-трафика отказываемся от ручной возни с CSV-выгрузками, S2S-постбэками и внешними ключами (MyTracker / Tracer / RuStore Push / серверный FCM). Ставка — на **автономный 20-дневный агрессивный локальный дожим** (работает офлайн на всех телефонах, включая Huawei/RuStore без GMS) + **Review Gate** + **автотесты**.

### 3.1. Агрессивный 20-дневный локальный дожим до ЦД-20 (`LocalPushService`) — ✅ РЕАЛИЗОВАНО
- **Планировщик (`lib/services/local_push_plan.dart`) и сервис (`lib/services/local_push_service.dart`):**
  - **Трек А — «Дожим до заявки»:** **7 уникальных пушей за 5 дней** (`+45 мин`, `+4 ч`, Дни 1, 2, 3, 5) — стартует автоматически в `MainScreen` до первого клика «Оформиться» и отменяется при переходе на регистрацию.
  - **Трек Б — «20-дневный марафон ЦД-20»:** **38 уникальных пушей на все 20 дней** (Дни 0–3: 10 пушей; Дни 4–15: 18 пушей; Дни 16–20: 10 пушей с жёстким обратным отсчётом).
  - **Технические гарантии:** строгое дневное окно **`09:30–20:30` по реальному локальному времени телефона** (конвертация локального `DateTime` в `tz.UTC` epoch ms — 0 ночного спама в любом часовом поясе), минимальный интервал `90 мин`, сохранение `reg_push_campaign_started_at` (повторный вход в ЛК не сбрасывает марафон на День 0), `ScheduledNotificationBootReceiver` в `AndroidManifest.xml` (без `SCHEDULE_EXACT_ALARM`), авто-стоп при `20+` заказах в `RoadmapTab`, тумблер «Напоминания о слотах» в `ProfileScreen` (для гостя и активного профиля), роутинг тапов по `payload` (`resume_cabinet` / `open_roadmap` / `open_curator` / `open_calculator`), очистка при `deleteAccount()`.
  - **Тесты (`test/local_push_plan_test.dart`):** полный перебор всех 24 часов старта (0 ночных пушей, интервал ≥ 90 мин), уникальность всех 38 текстов, локализация РФ vs СНГ, 0 эмодзи / 0 запрещённых слов, возобновление без отката на День 0, аудит `AndroidManifest.xml`.

### 3.2. Review Gate + стор-изоляция SDK + автотесты воронки — ✅ ВЫПОЛНЕНО (CI `50246254674`)
- **Review Gate (`lib/services/rating_service.dart` + `.agents/AGENTS.md`):** обязательный кастомный диалог со звёздами → `1–3★` в фидбек (Firestore/`eda-core`) без открытия стора, `4–5★` → строго изолированный нативный SDK своего стора (`review_rustore.dart` / `review_googleplay.dart` / `review_appstore.dart`) + кулдаун 30 дней.
- **Автотесты (`test/`, 24/24 зелёные + `flutter analyze` OK):**
  - `test/store_isolation_and_rating_test.dart` — Review Gate, 30-дневный кулдаун, моки `StoreBridge` и аудит `build.gradle` / Kotlin source sets (`0` RuStore SDK вне `rustore`).
  - `test/calculator_test.dart` — чистый движок `lib/services/income_calculator_engine.dart` (5 стран СНГ, 3 вида транспорта, бонус `+10%`, потолок `250 000 ₽` для Авто РФ).
  - `test/funnel_sms_webview_test.dart` — `TelemetryService`, `RegistrationHelper` (сохранение `utm_campaign`, `lang`, доменная защита `resumeCabinet`, `DELETE /v1/lead`) и `SmsConsentService` (`MethodChannel` + OTP JS).
- **Предсборочный гейт:** `flutter analyze` + `flutter test` прописаны в `build_releases.ps1` и `.github/workflows/build-android.yml`.

### 3.3. iOS / App Store (`v5.2`) — ⏳ В ПЛАНЕ
- Сборка и релиз `.ipa` (`STORE=appstore`, `main_appstore.dart`) из единой Flutter-базы с последующей архивацией отдельного Swift-проекта `Yeda_ios`.

### 3.4. Замороженный серверный резерв (на будущее, если пойдёт платный трафик)
- На `eda-core` (`191.217.231.15`) уже развёрнуты и проверены: дедуплицирующий парсер партнёрского CSV (`csv_importer.js`, скрипт `scripts/push-partner-csv.ps1`), таблица `push_jobs` и движок FCM HTTP v1 / RuStore Push (`push_engine.js`).
- **В `v5.2` не требует никаких действий и ключей.** При запуске платной рекламы (VK Ads / Директ) размораживается в любой момент добавлением Firebase JSON / MyTracker Key.

---

## 4. Перспективное развитие (`v5.3+` — наметка)

1. **Серверные A/B-тесты конверсии без перевыпуска в сторах:** управление текстами офферов и акцентами Главной через `/v1/config` (`eda-core`) без добавления лишних кликов перед целевой кнопкой.
2. **Динамическая сетка ставок калькулятора по городам:** обновление часовых ставок с `eda-core` (с мгновенным офлайн-фоллбэком на `assets/country_config/*.json`).
3. **Таргетированный RAG-куратор v2:** фильтрация ответов БЗ `eda-core` (SQLite FTS5) по связке `страна + гражданство (РФ/ЕАЭС/СНГ) + транспорт` и автопополнение базы частыми вопросами кандидатов.
4. **Рост органики в сторах:** регулярные события RuStore (In-App Events по стандарту `AGENTS.md`) и итерации ASO по 5 странам (`aso/google_play/`).
5. **Разморозка сквозной аналитики и MyTracker (опционально):** только при переходе к масштабированию платной закупки трафика.
