// Helpers for the UX walkthrough (see README.md in this directory).
//
// A walk starts where a user starts and moves through visible controls only:
// `t.click()` and `t.clickLink()` rather than typed URLs. `t.go()` exists for
// the one place a person types an address (the login page) and for proving a
// refusal of a URL somebody bookmarked, and every use outside those is a
// finding of its own.
//
// Every step records what a person would notice: the HTTP status, the browser
// title, the page heading, which main and admin menu item is marked current,
// JavaScript errors and failed requests. `t.done()` writes them to
// <out>/<walk>-<install>-<browser>-<width>.json, which is what the report cites.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';

function loadPlaywright() {
  for (const r of [process.cwd() + '/', '/opt/node-tools/node_modules/', '/usr/local/lib/node_modules/']) {
    try { return createRequire(r)('playwright'); } catch { /* next */ }
  }
  throw new Error('Playwright not found (npm install -g playwright)');
}

export const BASE = process.env.WT_URL || 'http://127.0.0.1:3000';
export const INSTALL = process.env.WT_INSTALL || 'standalone';
export const BROWSER = process.env.WT_BROWSER || 'chromium';
export const WIDTH = Number(process.env.WT_WIDTH || 1366);
const OUT = process.env.WT_OUT || 'docs/audit/ux-2026-12-16';
const PASSWORD = process.env.WT_PASSWORD || 'Walkthrough1!';
// Screenshots only at one width by default: the other widths are checked for
// layout and recorded, and a screenshot is taken when WT_SHOTS=all.
const SHOTS = process.env.WT_SHOTS || 'all';

export async function walk(name) {
  const pw = loadPlaywright();
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await pw[BROWSER].launch();
  const steps = [];
  let context, page, user = 'anonymous', pending = [];

  async function fresh(lang = 'en') {
    if (context) await context.close();
    context = await browser.newContext({ viewport: { width: WIDTH, height: 900 }, locale: lang });
    page = await context.newPage();
    page.on('pageerror', e => pending.push('JS ' + String(e.message || e).split('\n')[0]));
    page.on('console', m => { if (m.type() === 'error') pending.push('console ' + m.text().split('\n')[0]); });
    page.on('response', r => {
      if (r.status() >= 400 && r.request().resourceType() !== 'document') pending.push(`${r.status()} ${r.url().replace(BASE, '')}`);
    });
    page.on('dialog', d => { pending.push(`dialog(${d.type()}): ${d.message()}`); d.accept(); });
    t.page = page;
  }

  async function settle() {
    await page.waitForLoadState('load').catch(() => {});
    await page.waitForLoadState('networkidle', { timeout: 4000 }).catch(() => {});
  }

  async function observe() {
    return page.evaluate(() => {
      const txt = el => (el ? el.textContent.replace(/\s+/g, ' ').trim() : null);
      return {
        title: document.title,
        h2: txt(document.querySelector('#content h2')),
        mainMenuCurrent: txt(document.querySelector('#main-menu a.selected')),
        adminMenuCurrent: txt(document.querySelector('#admin-menu a.selected')),
        settingsTab: txt(document.querySelector('.tabs a.selected')),
        flash: txt(document.querySelector('#flash_notice, #flash_error, #flash_warning, #errorExplanation')),
        hScroll: document.documentElement.scrollWidth > document.documentElement.clientWidth + 1,
      };
    });
  }

  const t = {
    page: null,
    BASE, INSTALL, BROWSER, WIDTH,
    async login(login, { lang = 'en' } = {}) {
      await fresh(lang);
      user = login;
      await page.goto(BASE + '/login');
      await page.fill('#username', login);
      await page.fill('#password', PASSWORD);
      await Promise.all([page.waitForNavigation().catch(() => {}), page.click('#login-submit')]);
      await settle();
      if (page.url().includes('/login')) throw new Error(`login failed for ${login}`);
    },
    async anonymous() { await fresh(); user = 'anonymous'; },
    // Typed address: the login page, a bookmark, or a refusal check.
    async go(url) {
      const r = await page.goto(BASE + url);
      await settle();
      return r ? r.status() : null;
    },
    async click(selectorOrLocator, opts = {}) {
      const loc = typeof selectorOrLocator === 'string' ? page.locator(selectorOrLocator).first() : selectorOrLocator;
      await loc.scrollIntoViewIfNeeded().catch(() => {});
      try {
        await loc.click({ timeout: 15000, ...opts });
      } catch (e) {
        await page.screenshot({ path: path.join(OUT, `${INSTALL}-${name}-FAILED-click-${BROWSER}-${WIDTH}.png`), fullPage: true }).catch(() => {});
        throw e;
      }
      await settle();
    },
    async clickLink(text, within = '') {
      const loc = page.locator(`${within} a`, { hasText: text }).first();
      await t.click(loc);
    },
    // A menu link as a person reaches it: in the menu itself on a wide screen,
    // behind Redmine's own mobile toggle (the flyout) on a narrow one.
    async menu(text, scope) {
      if (await page.locator(scope).first().isVisible()) return t.clickLink(text, scope);
      await t.click('.mobile-toggle-button');
      const loc = page.locator('.flyout-menu a', { hasText: text }).first();
      if (!(await loc.count())) { await t.click('.mobile-toggle-button'); return false; }
      await t.click(loc);
      return true;
    },
    async has(selectorOrText) {
      const loc = selectorOrText.startsWith('text=') || /^[#.\[a-z]/.test(selectorOrText)
        ? page.locator(selectorOrText) : page.getByText(selectorOrText);
      return (await loc.count()) > 0;
    },
    async text(selector) {
      const loc = page.locator(selector).first();
      return (await loc.count()) ? (await loc.innerText()).replace(/\s+/g, ' ').trim() : null;
    },
    // One step of the walk: what the user did, what they expected, and what
    // the page shows. A screenshot is taken unless shot:false.
    async step(id, did, expected, { shot = true, fullPage = true, extra = {} } = {}) {
      await settle();
      const seen = await observe();
      // PNG for the primary run (Chromium, 1366); a lighter JPEG for the others.
      const primary = BROWSER === 'chromium' && WIDTH === 1366;
      const file = `${INSTALL}-${name}-${id}-${BROWSER}-${WIDTH}.${primary ? 'png' : 'jpg'}`;
      if (shot && (SHOTS === 'all' || primary)) {
        await page.screenshot({ path: path.join(OUT, file), fullPage, ...(primary ? {} : { type: 'jpeg', quality: 60 }) });
      }
      const entry = { id, user, did, expected, url: page.url().replace(BASE, ''), ...seen, problems: pending, screenshot: shot ? file : null, ...extra };
      pending = [];
      steps.push(entry);
      const flag = entry.problems.length ? `  !! ${entry.problems.join(' | ')}` : '';
      console.log(`[${id}] ${user} ${entry.url} | title="${seen.title}" h2="${seen.h2}" main=${seen.mainMenuCurrent} admin=${seen.adminMenuCurrent}${seen.hScroll ? ' HSCROLL' : ''}${flag}`);
      return entry;
    },
    note(id, text) { steps.push({ id, note: text }); console.log(`[${id}] NOTE ${text}`); },
    async done() {
      const file = path.join(OUT, `${name}-${INSTALL}-${BROWSER}-${WIDTH}.json`);
      fs.writeFileSync(file, JSON.stringify({ walk: name, install: INSTALL, browser: BROWSER, width: WIDTH, base: BASE, steps }, null, 2));
      await browser.close();
    },
  };
  return t;
}
