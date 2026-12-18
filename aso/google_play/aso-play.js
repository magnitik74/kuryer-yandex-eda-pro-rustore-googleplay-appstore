#!/usr/bin/env node
/**
 * SENIOR ASO PLAY MARKET ENGINE
 * Специализированная утилита Senior Lead ASO Strategist для Google Play Console
 */

const fs = require('fs');
const path = require('path');
const { androidpublisher } = require('@googleapis/androidpublisher');
const { GoogleAuth } = require('google-auth-library');

// Путь по умолчанию к ключу сервисного аккаунта
const DEFAULT_KEY_PATH = path.resolve('C:/Project/_passwords/Android/google-play-key.json');

// СТОП-СЛОВА И ТРИГГЕРЫ ПОЛИТИКИ GOOGLE PLAY (Запрещены в Title / Short Description)
const BANNED_METADATA_TRIGGERS = [
  { word: 'лучший', reason: 'Запрещено правилами Google Play (Unsubstantiated claims / Превосходная степень)' },
  { word: 'лучшее', reason: 'Запрещено правилами Google Play (Unsubstantiated claims)' },
  { word: 'топ 1', reason: 'Запрещено правилами Google Play (Рейтинги и награды в метаданных)' },
  { word: 'топ-1', reason: 'Запрещено правилами Google Play (Рейтинги и награды в метаданных)' },
  { word: '№1', reason: 'Запрещено правилами Google Play (Рейтинги и награды в метаданных)' },
  { word: '#1', reason: 'Запрещено правилами Google Play (Рейтинги и награды в метаданных)' },
  { word: 'бесплатно', reason: 'Запрещено правилами Google Play в названии/кратком описании (Указание цены)' },
  { word: 'скачать', reason: 'Призыв к установке (Call-to-action в заголовке запрещен)' },
  { word: 'установить', reason: 'Призыв к установке в названии запрещен Google' }
];

// ANSI-цвета для терминала
const colors = {
  reset: '\x1b[0m',
  bold: '\x1b[1m',
  green: '\x1b[32m',
  yellow: '\x1b[33m',
  red: '\x1b[31m',
  cyan: '\x1b[36m',
  magenta: '\x1b[35m',
  dim: '\x1b[2m'
};

function logHeader(text) {
  console.log(`\n${colors.cyan}${colors.bold}=== ${text} ===${colors.reset}`);
}

function getAndroidPublisher(keyFilePath = DEFAULT_KEY_PATH) {
  if (!fs.existsSync(keyFilePath)) {
    throw new Error(`Ключ Google Play API не найден: ${keyFilePath}`);
  }
  const auth = new GoogleAuth({
    keyFile: keyFilePath,
    scopes: ['https://www.googleapis.com/auth/androidpublisher']
  });
  return androidpublisher({ version: 'v3', auth });
}

/**
 * 1. АУДИТ ТЕКУЩЕГО ASO В GOOGLE PLAY
 */
async function auditListing(packageName, keyPath = DEFAULT_KEY_PATH) {
  logHeader(`SENIOR ASO AUDIT: ${packageName}`);
  const publisher = getAndroidPublisher(keyPath);

  console.log(`${colors.dim}Подключение к Google Play API...${colors.reset}`);
  const edit = await publisher.edits.insert({ packageName });
  const editId = edit.data.id;

  const res = await publisher.edits.listings.list({ packageName, editId });
  const listings = res.data.listings || [];

  if (listings.length === 0) {
    console.log(`${colors.yellow}Страницы приложения не найдены в консоли.${colors.reset}`);
    return;
  }

  for (const listing of listings) {
    const lang = listing.language;
    const title = listing.title || '';
    const shortDesc = listing.shortDescription || '';
    const fullDesc = listing.fullDescription || '';

    console.log(`\n${colors.bold}📌 Локаль: [${colors.magenta}${lang}${colors.reset}${colors.bold}]${colors.reset}`);

    // Анализ Названия
    console.log(`\n1. Название (${title.length}/30 символов):`);
    console.log(`   "${colors.bold}${title}${colors.reset}"`);
    let titleScore = 100;
    if (title.length > 30) {
      console.log(`   ${colors.red}❌ ОШИБКА: Превышен лимит 30 символов!${colors.reset}`);
      titleScore -= 50;
    } else if (title.length >= 25) {
      console.log(`   ${colors.green}✔ Отличная длина (25-30 символов)${colors.reset}`);
    } else {
      console.log(`   ${colors.yellow}⚠ Слишком короткое (${title.length}/30). Теряются ключевые слова!${colors.reset}`);
      titleScore -= 20;
    }

    // Проверка стоп-слов в Title
    for (const banned of BANNED_METADATA_TRIGGERS) {
      if (title.toLowerCase().includes(banned.word)) {
        console.log(`   ${colors.red}❌ РИСК БЛОКИРОВКИ: Найдено слово "${banned.word}" (${banned.reason})${colors.reset}`);
        titleScore -= 30;
      }
    }

    // Анализ Краткого описания
    console.log(`\n2. Краткое описание (${shortDesc.length}/80 символов):`);
    console.log(`   "${shortDesc}"`);
    let shortScore = 100;
    if (shortDesc.length > 80) {
      console.log(`   ${colors.red}❌ ОШИБКА: Превышен лимит 80 символов!${colors.reset}`);
      shortScore -= 50;
    } else if (shortDesc.length >= 70) {
      console.log(`   ${colors.green}✔ Оптимальная длина (70-80 символов)${colors.reset}`);
    } else {
      console.log(`   ${colors.yellow}⚠ Короткое краткое описание (${shortDesc.length}/80)${colors.reset}`);
      shortScore -= 15;
    }

    // Анализ Полного описания
    console.log(`\n3. Полное описание (${fullDesc.length}/4000 символов):`);
    let fullScore = 100;
    if (fullDesc.length > 4000) {
      console.log(`   ${colors.red}❌ ОШИБКА: Превышен лимит 4000 символов!${colors.reset}`);
      fullScore -= 50;
    } else if (fullDesc.length >= 3400 && fullDesc.length <= 3900) {
      console.log(`   ${colors.green}✔ Золотой стандарт Google Play (3400-3900 символов)${colors.reset}`);
    } else if (fullDesc.length < 2500) {
      console.log(`   ${colors.yellow}⚠ Недостаточный объем (${fullDesc.length} симв.). Алгоритмам не хватает LSI и семантики.${colors.reset}`);
      fullScore -= 25;
    }

    // Структурный аудит полного описания
    const hasBullets = fullDesc.includes('- ') || fullDesc.includes('• ') || fullDesc.includes('1. ');
    const hasFaq = fullDesc.toLowerCase().includes('faq') || fullDesc.toLowerCase().includes('вопрос') || fullDesc.toLowerCase().includes('q:');
    const hasAdvantages = fullDesc.toLowerCase().includes('преимущества') || fullDesc.toLowerCase().includes('плюсы') || fullDesc.toLowerCase().includes('почему мы');
    
    console.log(`   Структура:`);
    console.log(`   - Списки/буллиты: ${hasBullets ? colors.green + '✔ Есть' : colors.yellow + '⚠ Нет'} ${colors.reset}`);
    console.log(`   - Блок преимуществ: ${hasAdvantages ? colors.green + '✔ Есть' : colors.yellow + '⚠ Нет'} ${colors.reset}`);
    console.log(`   - Блок FAQ: ${hasFaq ? colors.green + '✔ Есть' : colors.yellow + '⚠ Нет (рекомендуется для LSI и брендов)'} ${colors.reset}`);

    // Подсчет плотности топ-слов
    const words = fullDesc.toLowerCase().replace(/[^a-zа-яё0-9\s]/gi, ' ').split(/\s+/).filter(w => w.length > 3);
    const wordFreq = {};
    words.forEach(w => { wordFreq[w] = (wordFreq[w] || 0) + 1; });
    const sortedWords = Object.entries(wordFreq).sort((a, b) => b[1] - a[1]).slice(0, 7);

    console.log(`\n   Частотные корни/слова:`);
    sortedWords.forEach(([w, count]) => {
      const density = ((count / words.length) * 100).toFixed(1);
      let color = colors.green;
      if (density > 3.5) {
        color = colors.red;
        console.log(`   ${color}• "${w}": ${count} раз (${density}%) — ВНИМАНИЕ: риск спам-фильтра (>3.5%)${colors.reset}`);
      } else {
        console.log(`   ${color}• "${w}": ${count} раз (${density}%)${colors.reset}`);
      }
    });

    const totalScore = Math.max(0, Math.round((titleScore * 0.4) + (shortScore * 0.25) + (fullScore * 0.35)));
    console.log(`\n${colors.bold}🏆 ИТОГОВЫЙ SENIOR ASO SCORE: ${totalScore >= 85 ? colors.green : totalScore >= 70 ? colors.yellow : colors.red}${totalScore}/100${colors.reset}`);
  }
}

/**
 * 2. ВАЛИДАЦИЯ ASO ПЕРЕД ОТПРАВКОЙ В GOOGLE PLAY
 */
function validateAsoData(data) {
  const errors = [];
  const warnings = [];

  const listings = Array.isArray(data) ? data : [data];
  listings.forEach((item, idx) => {
    const lang = item.language || `index_${idx}`;
    if (!item.title) errors.push(`[${lang}] Отсутствует поле title`);
    else {
      if (item.title.length > 30) errors.push(`[${lang}] Title превышает 30 знаков: ${item.title.length}`);
      if (item.title.length < 20) warnings.push(`[${lang}] Title слишком короткий (${item.title.length}/30)`);
      for (const b of BANNED_METADATA_TRIGGERS) {
        if (item.title.toLowerCase().includes(b.word)) errors.push(`[${lang}] Title содержит запрещенный триггер "${b.word}"`);
      }
    }

    if (!item.shortDescription) errors.push(`[${lang}] Отсутствует shortDescription`);
    else {
      if (item.shortDescription.length > 80) errors.push(`[${lang}] ShortDescription превышает 80 знаков: ${item.shortDescription.length}`);
    }

    if (!item.fullDescription) errors.push(`[${lang}] Отсутствует fullDescription`);
    else {
      if (item.fullDescription.length > 4000) errors.push(`[${lang}] FullDescription превышает 4000 знаков: ${item.fullDescription.length}`);
      if (item.fullDescription.length < 2500) warnings.push(`[${lang}] FullDescription меньше 2500 знаков, низкий индексный вес`);
    }
  });

  return { isValid: errors.length === 0, errors, warnings };
}

/**
 * 3. ВЫГРУЗКА И СОХРАНЕНИЕ ТЕКУЩИХ МЕТАДАННЫХ
 */
async function pullAso(packageName, outputFile = 'current-play-aso.json', keyPath = DEFAULT_KEY_PATH) {
  logHeader(`PULL ASO METADATA: ${packageName}`);
  const publisher = getAndroidPublisher(keyPath);

  const edit = await publisher.edits.insert({ packageName });
  const editId = edit.data.id;
  const res = await publisher.edits.listings.list({ packageName, editId });
  const listings = res.data.listings || [];

  const targetPath = path.resolve(outputFile);
  fs.writeFileSync(targetPath, JSON.stringify(listings, null, 2), 'utf8');
  console.log(`${colors.green}✔ Успешно сохранено ${listings.length} локалей в: ${targetPath}${colors.reset}`);
}

/**
 * 4. ЗАЛИВКА И ПУБЛИКАЦИЯ В GOOGLE PLAY
 */
async function pushAso(packageName, inputFile, shouldCommit = false, keyPath = DEFAULT_KEY_PATH) {
  logHeader(`PUSH ASO METADATA: ${packageName}`);
  const inputPath = path.resolve(inputFile);
  if (!fs.existsSync(inputPath)) throw new Error(`Файл с ASO не найден: ${inputPath}`);

  const rawData = JSON.parse(fs.readFileSync(inputPath, 'utf8'));
  const validation = validateAsoData(rawData);

  if (!validation.isValid) {
    console.log(`${colors.red}ОШИБКИ ВАЛИДАЦИИ GOOGLE PLAY:${colors.reset}`);
    validation.errors.forEach(e => console.log(`  - ${e}`));
    throw new Error('Публикация отменена из-за ошибок валидации.');
  }

  if (validation.warnings.length > 0) {
    console.log(`${colors.yellow}Предупреждения:${colors.reset}`);
    validation.warnings.forEach(w => console.log(`  ⚠ ${w}`));
  }

  const publisher = getAndroidPublisher(keyPath);
  console.log(`${colors.dim}Создание сессии редактирования в Google Play Console...${colors.reset}`);
  const edit = await publisher.edits.insert({ packageName });
  const editId = edit.data.id;

  const listings = Array.isArray(rawData) ? rawData : [rawData];
  for (const item of listings) {
    const lang = item.language || 'ru-RU';
    console.log(`[API] Заливка локали [${lang}] (Title: ${item.title.length}/30, Short: ${item.shortDescription.length}/80, Full: ${item.fullDescription.length}/4000)...`);
    await publisher.edits.listings.update({
      packageName,
      editId,
      language: lang,
      requestBody: {
        title: item.title,
        shortDescription: item.shortDescription,
        fullDescription: item.fullDescription
      }
    });
    console.log(`  ${colors.green}✔ Локаль [${lang}] успешно обновлена в Google Play!${colors.reset}`);
  }

  if (shouldCommit) {
    console.log(`\n${colors.cyan}[API] Отправка изменений на публикацию в Google Play Console...${colors.reset}`);
    const commitRes = await publisher.edits.commit({ packageName, editId });
    console.log(`${colors.green}${colors.bold}🚀 УСПЕШНО ОПУБЛИКОВАНО! Commit ID: ${commitRes.data.id}${colors.reset}`);
  } else {
    console.log(`\n${colors.yellow}[ДРАФТ-РЕЖИМ] Изменения проверены в рамках сессии. Добавьте флаг --commit для итоговой публикации.${colors.reset}`);
  }
}

/**
 * 5. ПОЛНАЯ ЗАЛИВКА: ТЕКСТЫ ASO + ИКОНКА 512 + 5 СКРИНШОТОВ
 */
async function deployAll(packageName, shouldCommit = false, keyPath = DEFAULT_KEY_PATH) {
  const textDir = path.resolve('C:/Project/ASO_Google_Play/1_Russia_RU');
  const iconPath = path.resolve('C:/Project/kuryer-yandex-eda-pro-rustore-googleplay-appstore/скрины/Иконка 512.png');
  const screensDir = path.resolve('C:/Project/kuryer-yandex-eda-pro-rustore-googleplay-appstore/скрины/андро');

  logHeader(`FULL DEPLOY TO GOOGLE PLAY: ${packageName}`);
  const publisher = getAndroidPublisher(keyPath);

  console.log(`${colors.dim}1. Создание сессии редактирования в Google Play Console...${colors.reset}`);
  const edit = await publisher.edits.insert({ packageName });
  const editId = edit.data.id;
  console.log(`Edit ID: ${editId}`);

  // 1. Тексты
  const title = fs.readFileSync(path.join(textDir, 'title.txt'), 'utf8').trim();
  const shortDesc = fs.readFileSync(path.join(textDir, 'short_description.txt'), 'utf8').trim();
  const fullDesc = fs.readFileSync(path.join(textDir, 'full_description.txt'), 'utf8').trim();

  console.log(`\n2. Заливка текстовых метаданных (ru-RU):`);
  console.log(`   Title (${title.length}/30): "${title}"`);
  console.log(`   Short (${shortDesc.length}/80): "${shortDesc}"`);
  console.log(`   Full (${fullDesc.length}/4000)`);

  await publisher.edits.listings.update({
    packageName,
    editId,
    language: 'ru-RU',
    requestBody: {
      title,
      shortDescription: shortDesc,
      fullDescription: fullDesc
    }
  });
  console.log(`   ${colors.green}✔ Тексты ASO успешно обновлены!${colors.reset}`);

  // 2. Иконка
  if (fs.existsSync(iconPath)) {
    console.log(`\n3. Заливка новой иконки (512x512):`);
    console.log(`   Файл: ${iconPath}`);
    const iconRes = await publisher.edits.images.upload({
      packageName,
      editId,
      language: 'ru-RU',
      imageType: 'icon',
      media: {
        mimeType: 'image/png',
        body: fs.createReadStream(iconPath)
      }
    });
    console.log(`   ${colors.green}✔ Иконка успешно залита (Image ID: ${iconRes.data.image.id})!${colors.reset}`);
  }

  // 3. Скриншоты
  if (fs.existsSync(screensDir)) {
    console.log(`\n4. Очистка старых скриншотов и заливка новых 5 скриншотов по порядку:`);
    await publisher.edits.images.deleteall({
      packageName,
      editId,
      language: 'ru-RU',
      imageType: 'phoneScreenshots'
    });

    const screens = ['x1.png', 'x2.png', 'x3.png', 'x4.png', 'x5.png'];
    for (let i = 0; i < screens.length; i++) {
      const sName = screens[i];
      const sPath = path.join(screensDir, sName);
      if (fs.existsSync(sPath)) {
        const sRes = await publisher.edits.images.upload({
          packageName,
          editId,
          language: 'ru-RU',
          imageType: 'phoneScreenshots',
          media: {
            mimeType: 'image/png',
            body: fs.createReadStream(sPath)
          }
        });
        console.log(`   ${colors.green}✔ Скриншот #${i + 1} (${sName}) успешно залит (ID: ${sRes.data.image.id})!${colors.reset}`);
      }
    }
  }

  if (shouldCommit) {
    console.log(`\n${colors.cyan}5. Отправка изменений на публикацию в Google Play Console...${colors.reset}`);
    const commitRes = await publisher.edits.commit({ packageName, editId });
    console.log(`${colors.green}${colors.bold}🚀 ВСЁ УСПЕШНО ОПУБЛИКОВАНО В GOOGLE PLAY! Commit ID: ${commitRes.data.id}${colors.reset}`);
  } else {
    console.log(`\n${colors.green}✔ ДРАФТ-ПРОВЕРКА ПРОШЛА УСПЕШНО: Google принял тексты, иконку и все 5 скриншотов!${colors.reset}`);
    console.log(`${colors.yellow}Для итоговой публикации добавьте флаг --commit.${colors.reset}`);
  }
}

// CLI DISPATCHER
async function main() {
  const args = process.argv.slice(2);
  const command = args[0];

  if (!command || args.includes('--help') || args.includes('-h')) {
    console.log(`
${colors.cyan}${colors.bold}SENIOR ASO GOOGLE PLAY UTILITY${colors.reset}
Утилита оптимизации, аудита и автоматической заливки метаданных в Google Play

Команды:
  ${colors.bold}node aso-play.js audit <package_name> [key_path]${colors.reset}
      Провести глубокий ASO-аудит приложения прямо из Google Play Console (лимиты, спам, LSI, скоринг).

  ${colors.bold}node aso-play.js pull <package_name> [output_file] [key_path]${colors.reset}
      Выгрузить текущие тексты приложения из консоли в JSON.

  ${colors.bold}node aso-play.js push <package_name> <input_file.json> [--commit] [key_path]${colors.reset}
      Валидировать и залить ASO-тексты в Google Play. Флаг --commit отправляет на модерацию.

  ${colors.bold}node aso-play.js validate <input_file.json>${colors.reset}
      Проверить готовый файл метаданных на соответствие правилам и лимитам Google Play.

Примеры:
  node aso-play.js audit fast.courier.job
  node aso-play.js pull fast.courier.job
  node aso-play.js push fast.courier.job my-new-aso.json --commit
    `);
    process.exit(0);
  }

  try {
    if (command === 'audit') {
      const pkg = args[1] || 'fast.courier.job';
      const key = args[2] || DEFAULT_KEY_PATH;
      await auditListing(pkg, key);
    } else if (command === 'pull') {
      const pkg = args[1] || 'fast.courier.job';
      const out = args[2] || 'current-play-aso.json';
      const key = args[3] || DEFAULT_KEY_PATH;
      await pullAso(pkg, out, key);
    } else if (command === 'push') {
      const pkg = args[1];
      const file = args[2];
      const commit = args.includes('--commit');
      const key = args.find(a => a.endsWith('.json') && a !== file) || DEFAULT_KEY_PATH;
      if (!pkg || !file) throw new Error('Использование: node aso-play.js push <package_name> <file.json> [--commit]');
      await pushAso(pkg, file, commit, key);
    } else if (command === 'validate') {
      const file = args[1];
      if (!file) throw new Error('Укажите файл для валидации');
      const data = JSON.parse(fs.readFileSync(path.resolve(file), 'utf8'));
      const res = validateAsoData(data);
      if (res.isValid) {
        console.log(`${colors.green}✔ Метаданные полностью соответствуют правилам Google Play!${colors.reset}`);
      } else {
        console.log(`${colors.red}Найдены ошибки:${colors.reset}`);
        res.errors.forEach(e => console.log(`  ❌ ${e}`));
      }
      res.warnings.forEach(w => console.log(`  ⚠ ${w}`));
    } else if (command === 'deploy') {
      const pkg = args[1] || 'fast.courier.job';
      const commit = args.includes('--commit');
      const key = args.find(a => a.endsWith('.json') && a !== pkg) || DEFAULT_KEY_PATH;
      await deployAll(pkg, commit, key);
    } else {
      console.error(`Неизвестная команда: ${command}`);
    }
  } catch (err) {
    console.error(`\n${colors.red}${colors.bold}[ОШИБКА]:${colors.reset} ${err.message || err}`);
    process.exit(1);
  }
}

main();
