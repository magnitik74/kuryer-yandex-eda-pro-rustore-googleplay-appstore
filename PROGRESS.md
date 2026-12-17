# PROGRESS.md — Курьер PRO Еда (`v5.1`)

Актуальный срез состояния проекта для быстрого старта/продолжения в любой сессии без расхода токенов на перечитывание истории.

---

## 1. Изоляция репозиториев и окружения (СТРОГО)

- **Рабочий репозиторий `v5.1`:** `C:\Project\kuryer-yandex-eda-pro-v5.0.0`
  - Ветка: `v5.0.0` (пушить строго в `origin v5.0.0`).
  - Текущая проверенная версия: **`5.1.0+96`** (HEAD `0ac7eb8`).
  - Android `applicationId`: `fast.courier.job` | iOS `bundleId`: `com.fastjob.courier.pro.eat`.
- **Старый боевой репозиторий (`4.1.1+91`):** `C:\Project\kuryer-yandex-eda-pro-rustore-googleplay-appstore` (ветка `main`) — **НЕ ТРОГАТЬ**.
- **VPS (`191.217.231.15`, Москва):**
  - Бэкенд проекта: **`eda-core`** (`/var/www/eda-core`, PM2 порт `3010`, SSL `https://eda.191.217.231.15.sslip.io`, SQLite + FTS5: 46 статей БЗ / 331 чанк, `DELETE /v1/lead` реализован).
  - Соседний сервис **`ydostavka`** (`/var/www/ydostavka`, порт `3000`, `https://191.217.231.15.sslip.io`) — **НЕ ТРОГАТЬ**.
  - **Портал раздачи тестовых APK на телефон:** **`http://191.217.231.15:8088`** (`/var/www/eda-core/dl/`). Все тестовые сборки отдавать пользователю строго через `:8088` (локальный `curl.exe` проверять с флагом `--noproxy "*"`).

---

## 2. Что уже сделано и проверено на живом телефоне (POCO `2305EPCC4G`, 32-bit `armeabi-v7a`)

1. **SMS Auto-Fill и живучесть WebView (`+93`):**
   - Подключен Google SMS User Consent API (`SmsConsentHandler.kt` + `MainActivity.kt` + `sms_consent_service.dart`) без разрешения `READ_SMS` + JS-автоподстановка кода в `StatWebViewScreen` и зелёная плашка-дублёр. Проверено на POCO: код из СМС подставляется штатно.
   - `launchMode="singleTask"`, `RENDERER_PRIORITY_IMPORTANT`, `CookieManager.flush()`, бесшовный возврат без мелькания онбординга.
2. **Дизайн-система `v5.1` «Чистый Нео-Финтех» (`+94`, `docs/DESIGN_SYSTEM.md`):**
   - Белый холст `#FFFFFF`, плоские тональные Bento-карточки `#F5F3EF`, тёплый графит `#1F1714`, акцент `#FFD600`, изумрудный `#009E52`, 0 системных эмодзи, статичный нижний бар из 5 вкладок (`Главная | Помощник | Доход | Мой путь | Профиль`), неразрывные пробелы `\u00A0` в суммах, отсутствие товарных знаков/спирали Яндекса (только нейтральное «Еда»).
   - 3-экранный онбординг (`onboarding_v51_screen.dart`), конверсионная Главная (`home_hub_tab.dart`), двухсоставной Профиль (`profile_screen.dart`: создание профиля + полное удаление локальных и серверных данных `DELETE /v1/lead`).
3. **Сжатие APK `57.09 МБ → 19.20 МБ` и единый универсальный ARM-файл (`+95`):**
   - Удалены старые неиспользуемые ассеты v4, графика `assets/v51/*` переведена в WebP без потери качества, вырезаны эмуляторные архитектуры `x86` / `x86_64`.
   - Для RuStore собирается **строго 1 универсальный ARM APK** (`arm64-v8a` + `armeabi-v7a`, `useLegacyPackaging = true` только для `assemble*Rustore*`) — работает и на 32-битных (POCO C65), и на 64-битных Android:
     - `releases\RuStore\app-rustore-release.apk` (`19.20 МБ`)
     - `releases\GooglePlay\app-googleplay-release.aab` (`21.62 МБ`, `0` RuStore SDK, `0` `x86_64`, 16 KB page alignment сохранён).
4. **Сохранение Главной и сессии ЛК курьера + актуальные суммы (`+96`):**
   - Конверсионный блок на Главной остаётся доступным всегда (не заменяется экраном «Мой путь» после ввода СМС).
   - Сохраняются `last_cabinet_url` и cookies WebView для повторного входа в ЛК партнёра без потери сессии (`resumeCabinet: true`).
   - Актуализированы витринные ставки РФ на Главной: `до 190 000 / 165 000 / 145 000 / 110 000 ₽/мес` и `7 500 / 6 500 / 5 500 / 4 200 ₽/день`.

---

## 3. Текущий согласованный этап (`v5.1.0+97` — релиз в 2 стора: RuStore + Google Play)

Выполняем по команде старта:

1. **Плавность Android (устранение микрофризов):**
   - В `lib/theme/app_theme.dart` заменить рантайм-вызовы `GoogleFonts.golosText(...)` на локальный вариативный шрифт `GolosText` (`assets/fonts/golos/GolosText-VariableFont_wght.ttf`), убрать лишнюю зависимость `google_fonts` из `pubspec.yaml`.
   - Добавить `precacheImage` для `assets/v51/*.webp` во время сплэша + `cacheWidth` / `RepaintBoundary` на карточках.
2. **Новый кастомный Splash-экран `v5.1`:**
   - Заменить скучный сплошной жёлтый экран в `lib/screens/splash/splash_screen.dart` и синхронизировать нативный старт (`android/app/src/main/res/drawable/launch_background.xml`, `values/styles.xml`, `values-night/styles.xml`) в эстетике «Чистый Нео-Финтех» (`docs/DESIGN_SYSTEM.md`).
3. **Обновление скриншотов для сторов (`fast.courier.job`):**
   - Ориентир: `https://www.rustore.ru/catalog/app/fast.courier.job`.
   - **Скриншоты 1 и 2 НЕ меняем** — берём их точные пропорции/подачу за эталон.
   - **Скриншоты 3, 4 и 5 актуализируем** с новыми экранами `v5.1` и сохраняем в `releases\StoreScreenshots\` (для RuStore и Google Play).
4. **Политика конфиденциальности (`docs/privacy_policy.md`):**
   - Отразить мгновенное серверное удаление данных (`DELETE /v1/lead`: `lead_id`, события, логи чата) по кнопке «Удалить профиль» в приложении + соответствие Google Play Data Safety / RuStore для публикации на `https://magnitik74.github.io/privacy-policy/`.
5. **Финальная сборка `5.1.0+97` и выдача:**
   - Прогнать `flutter analyze` и `flutter test`, собрать в CI `app-rustore-release.apk` и `app-googleplay-release.aab`, положить в `releases\RuStore\` и `releases\GooglePlay\`, выгрузить тестовый APK на `http://191.217.231.15:8088` (попутно удалить старый `app-rustore-release-for-max.zip` из `releases\RuStore\`).

---

## 4. Отложено на следующий этап («запланируем далее»)

- Боевая аналитика `utm_mode = per_lead` на `eda-core` и склейка статусов/CSV из партнёрского кабинета `partners-app.yandex.ru` для ведения к ЦД-20.
- Интеграция ключей MyTracker, RuStore Push, Tracer и сервисного JSON для FCM.
- Сборка и релиз iOS (`.ipa` / App Store).
