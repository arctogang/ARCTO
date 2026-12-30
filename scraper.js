/**
 * Краулер для arcto.apoliteia.ru (Музей Арктогеи)
 * Сайт — SPA на React Router v7 без SSR, поэтому обычный fetch/curl
 * покажет пустую страницу. Здесь используется настоящий headless-браузер
 * (Playwright + Chromium), который выполняет JavaScript, как обычный
 * пользователь, и вытаскивает уже отрендеренный текст.
 *
 * Запуск:
 *   npm init -y
 *   npm install playwright
 *   npx playwright install chromium
 *   node scraper.js
 *
 * Результат: файл data.json со списком страниц и их текстами.
 */

const { chromium } = require('playwright');
const fs = require('fs');

const START_URL = 'https://arcto.apoliteia.ru/';
const ORIGIN = 'https://arcto.apoliteia.ru';

// Сколько миллисекунд ждать после перехода на страницу, чтобы React
// успел всё дорисовать. Если данные будут обрезаны — увеличьте.
const RENDER_WAIT_MS = 1200;

// Пауза между запросами, чтобы не долбить сайт слишком часто.
const DELAY_BETWEEN_PAGES_MS = 600;

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function normalizeUrl(href) {
  try {
    const url = new URL(href, ORIGIN);
    // Работаем только в пределах этого сайта, без фрагментов (#...) и query-мусора
    if (url.origin !== ORIGIN) return null;
    url.hash = '';
    // Уберём слэш в конце для единообразия (кроме корня)
    let path = url.pathname;
    if (path.length > 1 && path.endsWith('/')) path = path.slice(0, -1);
    return ORIGIN + path;
  } catch {
    return null;
  }
}

async function extractPageData(page) {
  return page.evaluate(() => {
    // Уберём явно служебные/навигационные штуки, чтобы не засорять текст
    const clone = document.body.cloneNode(true);
    clone.querySelectorAll('script, style, noscript, svg').forEach((el) => el.remove());

    const title = document.title || '';

    // Пытаемся понять, где основной контент — обычно <main> или <article>
    const main =
      clone.querySelector('main') ||
      clone.querySelector('article') ||
      clone;

    const text = main.innerText
      .replace(/\n{3,}/g, '\n\n')
      .trim();

    // Соберём все ссылки на этой странице для дальнейшего обхода
    const links = Array.from(document.querySelectorAll('a[href]')).map(
      (a) => a.getAttribute('href')
    );

    return { title, text, links };
  });
}

async function main() {
  console.log('Запускаю браузер...');
  const browser = await chromium.launch({ headless: true });
  const page = await browser.newPage({
    userAgent:
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
  });

  const visited = new Set();
  const queue = [normalizeUrl(START_URL)];
  const results = [];

  while (queue.length > 0) {
    const url = queue.shift();
    if (!url || visited.has(url)) continue;
    visited.add(url);

    console.log(`[${visited.size}] Обрабатываю: ${url}`);

    try {
      await page.goto(url, { waitUntil: 'networkidle', timeout: 30000 });
      await sleep(RENDER_WAIT_MS);

      const { title, text, links } = await extractPageData(page);

      if (text && text.length > 0) {
        results.push({ url, title, text });
      } else {
        console.log(`  (пусто, пропускаю сохранение текста)`);
      }

      for (const href of links) {
        const normalized = normalizeUrl(href);
        if (normalized && !visited.has(normalized) && !queue.includes(normalized)) {
          queue.push(normalized);
        }
      }
    } catch (err) {
      console.error(`  Ошибка на ${url}: ${err.message}`);
    }

    await sleep(DELAY_BETWEEN_PAGES_MS);
  }

  await browser.close();

  fs.writeFileSync('data.json', JSON.stringify(results, null, 2), 'utf-8');
  console.log(`\nГотово! Собрано страниц: ${results.length}`);
  console.log('Результат сохранён в data.json');
}

main().catch((err) => {
  console.error('Критическая ошибка:', err);
  process.exit(1);
});
