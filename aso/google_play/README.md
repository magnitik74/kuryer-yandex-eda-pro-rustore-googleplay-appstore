# 📦 ASO Google Play: Хаб локализации «Курьер PRO Еда»

Централизованный репозиторий метаданных для Google Play Console по 5 ключевым странам: **Россия, Казахстан, Беларусь, Узбекистан, Кыргызстан**.

---

## 🎯 Базовый бренд и название во всех ГЕО:
* **Название (Title, ровно 30/30 символов):**  
  `Курьер PRO Еда-работа курьером`
* **Базовый язык:** Русский (язык 85%+ поисковых запросов в категории доставки в СНГ).

---

## 📁 Структура папки:

| Папка | ГЕО | Валюта / Потолок дохода | Местные сервисы для стелс-перехвата | Налоговая система |
| :--- | :--- | :--- | :--- | :--- |
| [`1_Russia_RU`](file:///C:/Project/ASO_Google_Play/1_Russia_RU/) | 🇷🇺 Россия | **до 250 000 ₽** | Самокат, Купер, Достависта, ВкусВилл, Яндекс Лавка | «Мой налог» (самозанятость) |
| [`2_Kazakhstan_KZ`](file:///C:/Project/ASO_Google_Play/2_Kazakhstan_KZ/) | 🇰🇿 Казахстан | **до 1 200 000 ₸** | Glovo, Wolt, Chocofood, Arbuz.kz | e-Salyq Azamat, ИИН |
| [`3_Belarus_BY`](file:///C:/Project/ASO_Google_Play/3_Belarus_BY/) | 🇧🇾 Беларусь | **до 4 000 BYN** | Delivio, Menu.by, Emall, Белпочта | НПД / ПДН, УНП |
| [`4_Uzbekistan_UZ`](file:///C:/Project/ASO_Google_Play/4_Uzbekistan_UZ/) | 🇺🇿 Узбекистан | **до 15 000 000 сум** | Express24, Uzum Tezkor, Bringo | Солиқ (Soliq), ПИНФЛ |
| [`5_Kyrgyzstan_KG`](file:///C:/Project/ASO_Google_Play/5_Kyrgyzstan_KG/) | 🇰🇬 Кыргызстан | **до 150 000 сом** | Namba Food, Glovo Кыргызстан | Түндүк (Тундук), ИНН |

---

## 📄 Файлы внутри каждой папки ГЕО:
* `title.txt` — заголовок приложения (строго до 30 знаков).
* `short_description.txt` — краткое описание с высоким CTR (строго до 80 знаков).
* `full_description.txt` — полное SEO/ASO описание (золотой стандарт 3500–3900 знаков) с буллитами преимуществ, форматами смен, списком городов и блоком FAQ.
* `listing.json` — метаданные в JSON для работы через Google Play Developer API.

---

## 🛠 Управление и валидация через CLI:

```powershell
# Проверить все файлы на соответствие правилам и лимитам Google Play:
C:\Project\aso.cmd validate "C:\Project\ASO_Google_Play\all_geo_aso.json"

# Аудит текущего живого состояния приложения в Google Play Console:
C:\Project\aso.cmd audit fast.courier.job
```
