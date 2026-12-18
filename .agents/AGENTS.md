# Правила проекта и архитектура («Курьер PRO Еда» v5.1+)

> Актуальный статус, релизы, VPS и ближайшие задачи всегда смотри в `PROGRESS.md`.
> Дизайн-система: `docs/DESIGN_SYSTEM.md`. ASO-метаданные: `docs/aso_v5.0.0.md` и `aso/google_play/`.

---

## Идентификаторы и окружение
- **Android (`applicationId`):** `fast.courier.job` (Google Play и RuStore)
- **iOS (`bundleId`):** `com.fastjob.courier.pro.eat`
- **Бэкенд:** `eda-core` на VPS `191.217.231.15` (`/var/www/eda-core`, порт `3010`, `https://eda.191.217.231.15.sslip.io`).
  - Соседний сервис `ydostavka` (`/var/www/ydostavka`, порт `3000`) — **НЕ ТРОГАТЬ**.
- **Тестовые APK на телефон:** раздача через `http://191.217.231.15:8088` (`/var/www/eda-core/dl/`).

---

## Дизайн и конверсия
- Цель №1 — **максимальная конверсия** и доходимость до партнёрской регистрации и ЦД-20.
- ЗАПРЕЩЕНО добавлять лишние клики, экраны или барьеры перед целевой кнопкой.
- Строго соблюдать дизайн-систему `v5.1` (`docs/DESIGN_SYSTEM.md`): белый холст `#FFFFFF`, Bento-карточки `#F5F3EF`, локальный `GolosText` (без `google_fonts`), 0 системных эмодзи, без товарных знаков/спирали Яндекса (только нейтральное «Еда»).
- Конверсионный блок на Главной должен оставаться доступным всегда; при возврате из СМС/фона WebView ЛК обязан сохранять сессию и cookies.

---

## Архитектура оценки приложения (`RatingService`) — ОБЯЗАТЕЛЬНОЕ ПРАВИЛО

Оценка реализуется ТОЛЬКО через `RatingService` (`lib/services/rating_service.dart`).

### Логика (Review Gate):
1. Сначала показываем СВОЙ кастомный диалог со звёздами (не нативный).
2. Оценка 1–3 звезды → тихо сохраняем в Firebase (коллекция `ratings`), показываем «Спасибо», **НЕ открываем стор**.
3. Оценка 4–5 звёзд → открываем **НАТИВНОЕ** окно стора.

### Изоляция сборок по сторам:
- RuStore (`STORE=rustore` / `main_rustore.dart`) → строго `review_rustore.dart` (`RustoreReviewClient`).
- Google Play (`STORE=googleplay` / `main_googleplay.dart`) → строго `review_googleplay.dart` (`InAppReview`), **0 RuStore SDK** в AAB.
- App Store (`STORE=appstore` / `main_appstore.dart`) → строго `review_appstore.dart`.

### ЗАПРЕЩЕНО:
- Вызывать нативный диалог оценки напрямую без кастомного диалога.
- Отправлять оценки 1–3 в стор.
- Смешивать SDK/вызовы сторов: сборка RuStore никогда не вызывает Google Play, а сборка Google Play никогда не включает и не вызывает RuStore.

---

## Сборка релизов (Build Outputs)
- Основные релизы собираются в GitHub Actions (`.github/workflows/build-android.yml`, `build-ios.yml`) или локально через Flutter flavors.
- Итоговые актуальные файлы хранятся строго в `releases/`:
  - `releases/RuStore/app-rustore-release.apk` — **1 универсальный ARM APK** (`arm64-v8a` + `armeabi-v7a`, без `x86`/`x86_64`, ~19 МБ).
  - `releases/GooglePlay/app-googleplay-release.aab` — Google Play AAB (0 RuStore SDK, 0 `x86`/`x86_64`, 16 KB page alignment, ~21 МБ).
  - `releases/StoreScreenshots/` — актуальные скриншоты сторов.
- Секреты (`deliveryKey.bin`, `android/app/key.jks`, `.env`, `key.properties`) **никогда не коммитить** в Git.

---

## Управление Firebase (`courier-f5652`)
Прямое управление через Service Account (`D:\projects\tools\firebase_manager\manage_firebase.js`):
- Статус модерации и ссылки: `node D:\projects\tools\firebase_manager\manage_firebase.js status`
- Режим Google Play (`0` — рефералки, `1` — модерация): `node D:\projects\tools\firebase_manager\manage_firebase.js set-googleplay 0`
- Режим RuStore: `node D:\projects\tools\firebase_manager\manage_firebase.js set-rustore 0`
- Изменить поле в `testAdmin/showTest`: `node D:\projects\tools\firebase_manager\manage_firebase.js set <fieldName> <value>`
