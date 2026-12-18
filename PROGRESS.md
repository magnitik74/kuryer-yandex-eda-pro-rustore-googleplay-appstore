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

## 3. Внедрение `v5.2` (статус реализации)

### 3.1. Сквозная аналитика ЦД-20 (`utm_mode = per_lead`) — ✅ БАЗА ГОТОВА И ПРОВЕРЕНА
- **Склейка по `UTM campaign` (`Eda_rs_<6hex>` / `Eda_gp_<6hex>` / `Eda_as_<6hex>`):**
  - Обновлён `/var/www/eda-core/api/csv_importer.js`: добавлена защита от перезаписи лучшего статуса дублями (`Активный > Оформлен > Приглашен в Хаб > Создан > Не лид`, `max(orders_count)`), ФИО и дата рождения полностью игнорируются (ФЗ-152).
  - Выполнен боевой импорт `leads_report_from_2026-12-14_to_2026-12-18_*.csv` (89 строк): **8 из 15 живых лидов приложения** (`11` строк с дублями) склеились со статусом партнёрки (`Создан`, `days_left=17..20`, города РФ; у 5 из них уже есть `fcm_token`).
  - Добавлен скрипт быстрой загрузки будущих выгрузок из `Загрузок`: `scripts/push-partner-csv.ps1`.
- **Осталось в `3.1`:** S2S-постбэки конверсий (`Создан` / 1-й заказ / ЦД-20) в AppMetrica / MyTracker (после получения `MYTRACKER_SDK_KEY`).

### 3.2. Телеметрия, Crash-мониторинг и возврат бросивших воронку — 🟡 СЕРВЕР ГОТОВ, ЖДЁТ КЛЮЧИ
- **Серверный движок возвратных пушей (`eda-core` — ✅ РАЗВЁРНУТ):**
  - В SQLite добавлена таблица `push_jobs` (с каскадной очисткой в `DELETE /v1/lead`).
  - В `/var/www/eda-core/api/push_engine.js` реализованы zero-dependency отправщики **FCM HTTP v1** (`/var/www/eda-core/secrets/firebase-service-account.json`) и **RuStore Push REST** (`RUSTORE_PUSH_PROJECT_ID` + `RUSTORE_PUSH_SERVICE_TOKEN`), тихие часы `21:00–10:00` МСК, антиспам-лимит ≤ 2 пуша на лида, дедупликация правил, автоочистка `UNREGISTERED` токенов и 15-минутный фоновый воркер.
  - Добавлены админ-эндпоинты `GET /v1/admin/push-status` и `POST /v1/admin/push-dispatch` (`dry_run` подтвердил **6 живых лидов** с `fcm_token`, готовых к отправке сразу после загрузки Firebase JSON).
- **Осталось в `3.2` (нужны ключи от владельца):**
  - Положить Firebase Service Account JSON (`courier-f5652`) на VPS в `/var/www/eda-core/secrets/firebase-service-account.json` → серверные FCM-пуши заработают автоматически.
  - Подключить `ru.rustore.sdk:pushclient` (строго в `rustoreImplementation` + `src/rustore/`), `MyTracker` (в **оба стора**: `rustore` + `googleplay`, с синхронизацией `AD_ID` / Data Safety) и опционально `Tracer` (`rustore`) после получения ключей.

### 3.3. iOS / App Store (`v5.1`) — ⏳ В ПЛАНЕ
- Сборка и релиз `.ipa` (`STORE=appstore`, `main_appstore.dart`) из единой Flutter-базы с последующей архивацией отдельного Swift-проекта `Yeda_ios`.

### 3.4. Review Gate + Автотесты критической воронки и CI-гейт — ✅ ВЫПОЛНЕНО
- **Review Gate (`lib/services/rating_service.dart`):** возвращён обязательный кастомный диалог со звёздами по `.agents/AGENTS.md` (`1–3★` → фидбек Firestore/`eda-core` без открытия стора, `4–5★` → строго изолированный нативный SDK своего стора: `review_rustore.dart` / `review_googleplay.dart` / `review_appstore.dart` + кулдаун 30 дней).
- **Автотесты (`test/`):**
  - `test/store_isolation_and_rating_test.dart` — виджет- и юнит-тесты Review Gate, 30-дневного кулдауна, моков `StoreBridge` и статический аудит `build.gradle` / Kotlin source sets (`0` RuStore SDK вне `rustore`).
  - `test/calculator_test.dart` — выделен чистый `lib/services/income_calculator_engine.dart`, покрыты 5 стран СНГ, 3 вида транспорта, бонус `+10%`, потолок `250 000 ₽` для Авто РФ.
  - `test/funnel_sms_webview_test.dart` — контрактные тесты `TelemetryService` (`MockClient`), `RegistrationHelper` (сохранение `utm_campaign`, `lang`, доменная защита `resumeCabinet`, `DELETE /v1/lead`) и `SmsConsentService` (`MethodChannel` + OTP JS).
- **Предсборочный гейт:** `flutter analyze` + `flutter test` прописаны как блокирующий шаг в `build_releases.ps1` и `.github/workflows/build-android.yml`.

---

## 4. Перспективное развитие (`v5.3+` — наметка)

1. **Живой трекер ЦД-20 в интерфейсе:** динамический прогресс-бар заказов и оставшихся дней до бонуса на Главной и во вкладке «Мой путь» по данным `/v1/lead/status` + контекстные подсказки Помощника под текущий шаг кандидата.
2. **Серверные A/B-тесты конверсии без релиза в сторах:** управление текстами офферов и акцентами первого экрана через `/v1/config` (`eda-core`) с замером сквозного CR до `phone_verified` и `cd20_completed` (без добавления лишних кликов перед CTA).
3. **Динамическая сетка ставок по городам:** обновление часовых ставок и сезонных коэффициентов городов в калькуляторе с `eda-core` (с мгновенным офлайн-фоллбэком на `assets/country_config/*.json`).
4. **Таргетированный RAG-куратор v2:** фильтрация ответов БЗ `eda-core` (SQLite FTS5) по связке `страна + гражданство (РФ/ЕАЭС/СНГ) + транспорт` и автопополнение базы частыми вопросами кандидатов.
5. **Лёгкая админ-панель воронки на `eda-core`:** защищённая сводка конверсии по сторам (RuStore / Google Play / App Store), статуса импорта CSV партнёрки и эффективности возвратных пушей.
