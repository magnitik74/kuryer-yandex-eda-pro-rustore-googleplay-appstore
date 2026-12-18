# Курьер PRO Еда (`v5.1`)

Кроссплатформенное Flutter-приложение для привлечения, онбординга и сопровождения курьеров доставки в РФ и СНГ (**RuStore • Google Play • App Store**).

* **Android `applicationId`:** `fast.courier.job`
* **iOS `bundleId`:** `com.fastjob.courier.pro.eat`
* **Текущая версия:** `5.1.0+97` (ветка `main`, архив предыдущего релиза — тег `v4.1.1+91`)

---

## Ключевые возможности `v5.1`

* **Дизайн «Чистый Нео-Финтех»** (`docs/DESIGN_SYSTEM.md`): светлый холст `#FFFFFF`, плоские Bento-карточки `#F5F3EF`, локальный вариативный шрифт `GolosText` (без `google_fonts`), ленивая подгрузка вкладок и WebP-ассеты (`0.63 МБ`).
* **Короткий 3-экранный онбординг + 5 вкладок:** `Главная | Помощник | Доход | Мой путь | Профиль`.
* **Автоподстановка СМС и сохранение сессии ЛК:** Google SMS User Consent API (без разрешения `READ_SMS`), `CookieManager.flush()` и мгновенный возврат в WebView кабинета.
* **Свой бэкенд `eda-core`:** база знаний (SQLite + FTS5), трекинг статусов лида (`/v1/lead/status`) и мгновенное удаление данных по запросу пользователя (`DELETE /v1/lead`).
* **Изолированные сборки для сторов:**
  * RuStore: универсальный ARM APK (`arm64-v8a` + `armeabi-v7a`, `~19.2 МБ`) с нативным `flutter_rustore_review`.
  * Google Play: AAB (`~21.6 МБ`, 0 RuStore SDK, 0 `x86`/`x86_64`, 16 KB page alignment) с `in_app_review`.
  * Кастомный Review Gate (`RatingService`): 1–3 звезды сохраняются в Firebase, 4–5 звёзд открывают нативное окно соответствующего стора.

---

## Структура проекта

* `lib/` — исходный код Flutter (`main_rustore.dart`, `main_googleplay.dart`, `main_appstore.dart`, экраны, сервисы, локализация).
* `assets/` — WebP-графика `v51/`, локальный `GolosText`, JSON-конфиги стран (`ru`, `kz`, `uz`, `kg`, `by`).
* `releases/` — готовые релизные бинарники (`RuStore/`, `GooglePlay/`) и скриншоты (`StoreScreenshots/`).
* `aso/google_play/` — ASO-описания Google Play по 5 странам и скрипт публикации (`aso-play.js`).
* `docs/` — дизайн-система (`DESIGN_SYSTEM.md`), политика конфиденциальности Ред. 3.1 (`privacy_policy.md`), ASO-гайд (`aso_v5.0.0.md`) и сжатая история версий (`HISTORY_SUMMARY.md`).
* `PROGRESS.md` — актуальный срез состояния проекта и план следующего этапа.

---

## Быстрые команды

```bash
flutter analyze
flutter test
```

Сборка релизов автоматизирована в `.github/workflows/build-android.yml` и `.github/workflows/build-ios.yml`.
Политика конфиденциальности: https://magnitik74.github.io/privacy-policy/
