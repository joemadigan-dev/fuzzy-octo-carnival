// Super6 auto-player.
// Logs in to https://super6.skysports.com/ and, if the current round has not
// been played yet, submits Quick Picks with a Golden Goal of 3.
//
// Credentials come from the environment only: SUPER6_USERNAME, SUPER6_PASSWORD.
// Optional: GOLDEN_GOAL (default 3), HEADLESS=false to watch it run,
// DRY_RUN=true to stop just before "Submit Predictions".
//
// Exit codes: 0 = submitted or already played or no round open, 1 = error.
// Screenshots of every key step land in ./artifacts so failures can be diagnosed.

import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';

const SITE = 'https://super6.skysports.com/';
const USERNAME = process.env.SUPER6_USERNAME;
const PASSWORD = process.env.SUPER6_PASSWORD;
const GOLDEN_GOAL = process.env.GOLDEN_GOAL || '3';
const HEADLESS = process.env.HEADLESS !== 'false';
const DRY_RUN = process.env.DRY_RUN === 'true';
const ART = process.env.ARTIFACTS_DIR
  ? process.env.ARTIFACTS_DIR.replace(/\/?$/, '/')
  : new URL('./artifacts/', import.meta.url).pathname;

const log = (...a) => console.log(new Date().toISOString(), ...a);

async function shot(page, name) {
  try { await page.screenshot({ path: `${ART}${name}.png`, fullPage: true }); } catch {}
}

// Clicks "Allow Necessary Only" if the cookie banner is showing (in any frame).
async function dismissCookies(page, timeout = 5000) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    for (const frame of page.frames()) {
      const btn = frame.getByRole('button', { name: /allow necessary only/i }).first();
      if (await btn.isVisible().catch(() => false)) {
        await btn.click();
        log('Cookie banner dismissed (Allow Necessary Only).');
        await page.waitForTimeout(500);
        return true;
      }
    }
    await page.waitForTimeout(250);
  }
  return false;
}

// Returns the first visible locator from a list of candidates, or null.
async function firstVisible(candidates, timeout = 15000) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    for (const loc of candidates) {
      if (await loc.first().isVisible().catch(() => false)) return loc.first();
    }
    await new Promise(r => setTimeout(r, 300));
  }
  return null;
}

// Waits until the logged-in home page shows either "Play for Free" or "View Predictions".
async function detectState(page, timeout = 30000) {
  const play = page.getByRole('button', { name: /play for free/i })
    .or(page.getByRole('link', { name: /play for free/i }));
  // A played round shows "View Predictions", or "Edit Predictions" while the
  // round is still open for changes (seen on Joe's account, 26 Dec 2026).
  const view = page.getByRole('button', { name: /(view|edit) predictions/i })
    .or(page.getByRole('link', { name: /(view|edit) predictions/i }));
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    await dismissCookies(page, 300);
    if (await view.first().isVisible().catch(() => false)) return { state: 'played' };
    if (await play.first().isVisible().catch(() => false)) return { state: 'open', play: play.first() };
    await page.waitForTimeout(500);
  }
  return { state: 'unknown' };
}

// Clicks a button; if something covers it (e.g. a late cookie banner or a
// pop-up), dismisses the banner, presses Escape and tries again.
async function robustClick(page, locator) {
  try {
    await locator.click({ timeout: 8000 });
    return;
  } catch (first) {
    log('Click was blocked, retrying after clearing banners.');
    await dismissCookies(page, 2000);
    await page.keyboard.press('Escape').catch(() => {});
    await locator.scrollIntoViewIfNeeded().catch(() => {});
    await locator.click({ timeout: 12000 });
  }
}

async function fillGoldenGoal(page, minute) {
  const section = page.locator('section, div, fieldset')
    .filter({ hasText: /golden goal/i })
    .filter({ has: page.locator('input, select') }).last();
  const deadline = Date.now() + 15000;
  while (Date.now() < deadline) {
    const select = page.locator('select').filter({ hasText: /predict the minute/i })
      .or(section.locator('select')).first();
    if (await select.isVisible().catch(() => false)) {
      await select.scrollIntoViewIfNeeded();
      await select.selectOption({ label: String(minute) })
        .catch(() => select.selectOption(String(minute)));
      return;
    }
    const input = page.getByPlaceholder(/predict the minute|golden goal/i)
      .or(page.locator('input[name*="golden" i], input[id*="golden" i]'))
      .or(section.locator('input:not([type="hidden"])')).first();
    if (await input.isVisible().catch(() => false)) {
      await input.scrollIntoViewIfNeeded();
      await input.click();
      await input.fill('');
      await input.pressSequentially(String(minute));
      await input.press('Tab').catch(() => {});
      return;
    }
    // Last resort: the box may be a button that opens an input.
    const opener = page.getByText(/predict the minute/i).first();
    if (await opener.isVisible().catch(() => false)) {
      await opener.click().catch(() => {});
      await page.waitForTimeout(800);
      const focused = page.locator('input:focus');
      if (await focused.count()) {
        await focused.pressSequentially(String(minute));
        await focused.press('Tab').catch(() => {});
        return;
      }
    }
    await page.waitForTimeout(400);
  }
  throw new Error('Could not find the Golden Goal field.');
}

async function main() {
  if (!USERNAME || !PASSWORD) throw new Error('SUPER6_USERNAME and SUPER6_PASSWORD must be set.');
  mkdirSync(ART, { recursive: true });

  const browser = await chromium.launch({ headless: HEADLESS, executablePath: process.env.CHROMIUM_PATH || undefined });
  const context = await browser.newContext({
    locale: 'en-GB',
    timezoneId: 'Europe/London',
    viewport: { width: 1280, height: 900 },
  });
  const page = await context.newPage();
  page.setDefaultTimeout(20000);

  try {
    // 1. Home page and cookie banner.
    log('Opening', SITE);
    await page.goto(SITE, { waitUntil: 'domcontentloaded' });
    await dismissCookies(page, 15000);
    await shot(page, '01-home');

    // 2. Login. The header button reads "Login / Register" (checked on the live site, Dec 2026).
    await page.getByRole('link', { name: /login/i })
      .or(page.getByRole('button', { name: /login/i })).first().click();
    log('Clicked Login.');
    await page.waitForLoadState('domcontentloaded');
    await dismissCookies(page, 4000);
    await shot(page, '02-login-page');

    const title = await page.title();
    if (/attention required|blocked|just a moment/i.test(title) ||
        await page.getByText(/you have been blocked/i).isVisible().catch(() => false)) {
      throw new Error('The Sky Bet login page blocked this connection (Cloudflare). ' +
        'Run the player from a home network instead (see super6/README.md).');
    }

    // GUESS: the Sky Bet login form field selectors could not be inspected
    // without credentials, so several likely candidates are tried in order.
    // Only <input> elements are considered, so toggles and buttons that share
    // a label (e.g. "Show password") are never picked.
    const userField = await firstVisible([
      page.locator('input[name="username"], input#username, input[name="email"], input[type="email"], input[autocomplete="username"]'),
      page.locator('input:not([type="password"]):not([type="hidden"]):not([type="checkbox"])').and(page.getByLabel(/username|email/i)),
      page.locator('input').and(page.getByPlaceholder(/username|email/i)),
    ]);
    if (!userField) throw new Error('Could not find the username field on the login page.');
    await userField.fill(USERNAME);

    // Checked on Joe's Mac run: the label "password" also matches a
    // "Show password" toggle button, so the real input is targeted by type.
    const passField = await firstVisible([
      page.locator('input[type="password"]'),
      page.locator('input').and(page.getByLabel(/password/i)),
    ]);
    if (!passField) throw new Error('Could not find the password field on the login page.');
    await passField.fill(PASSWORD);

    // GUESS: submit button text.
    const submit = await firstVisible([
      page.getByRole('button', { name: /^(log ?in|sign ?in|continue)$/i }),
      page.locator('button[type="submit"], input[type="submit"]'),
    ]);
    if (!submit) throw new Error('Could not find the login submit button.');
    await submit.click();
    log('Submitted login form.');

    await page.waitForURL(/super6\.skysports\.com/, { timeout: 45000 }).catch(() => {});
    await page.waitForLoadState('domcontentloaded');
    await dismissCookies(page, 4000);
    await shot(page, '03-after-login');
    if (!/super6\.skysports\.com/.test(page.url())) {
      throw new Error(`Login did not return to Super6 (still on ${page.url()}). ` +
        'Check the credentials, or whether Sky asked for extra verification.');
    }

    // Sky can pause an account for checks (seen 2026-12-21: "Your play has been
    // paused at this moment due to some routine checks"). Unlocking it is for
    // the account holder to do by hand, so the player stops and says so.
    if (await page.getByText(/play has been paused|routine checks|unlock(ing)? your account/i)
        .first().isVisible().catch(() => false)) {
      throw new Error('Sky has paused this account for routine checks. Log in at ' +
        'super6.skysports.com yourself and follow the steps to unlock it; the player will work again after that.');
    }

    // 3. Played already, or open?
    const status = await detectState(page);
    if (status.state === 'played') {
      log('RESULT: "View/Edit Predictions" is showing, so this round is already played. Nothing to do.');
      return;
    }
    if (status.state !== 'open') {
      log('RESULT: Neither "Play for Free" nor "View Predictions" is showing. No round looks open right now. ' +
        'If that seems wrong, check the 03-after-login screenshot.');
      return;
    }

    // 4. Play for Free, Quick Picks, Golden Goal, Submit.
    await robustClick(page, status.play);
    log('Clicked Play for Free.');
    await page.waitForLoadState('domcontentloaded');
    await dismissCookies(page, 2000);

    const quick = await firstVisible([
      page.getByRole('button', { name: /quick ?picks?/i }),
      page.getByText(/quick ?picks?/i),
    ], 20000);
    if (!quick) throw new Error('Could not find the Quick Picks button.');
    await robustClick(page, quick);
    log('Clicked Quick Picks.');
    await page.waitForTimeout(1500);
    await shot(page, '04-quick-picks');

    // GUESS: the Golden Goal input. Tried by label, then by the input inside
    // the section headed "Golden Goal", then by name/id.
    // Seen on the live site (Joe's run, 22 Dec 2026): the Golden Goal box is
    // labelled "Predict the minute". Handles it being a text input or a <select>.
    await fillGoldenGoal(page, GOLDEN_GOAL);
    log(`Entered Golden Goal: ${GOLDEN_GOAL}.`);
    await shot(page, '05-golden-goal');

    const submitPreds = page.getByRole('button', { name: /submit predictions/i }).first();
    await submitPreds.scrollIntoViewIfNeeded();
    if (DRY_RUN) {
      log('RESULT: DRY_RUN is set, so stopping before Submit Predictions. Everything up to here worked.');
      return;
    }
    await robustClick(page, submitPreds);
    log('Clicked Submit Predictions.');
    await page.waitForTimeout(4000);
    await shot(page, '06-submitted');

    const confirmed = await firstVisible([
      page.getByRole('button', { name: /view predictions|edit predictions/i }),
      page.getByText(/predictions (have been )?(submitted|saved)|good luck/i),
    ], 15000);
    log(confirmed
      ? 'RESULT: Predictions submitted and confirmed.'
      : 'RESULT: Submit was clicked, but no confirmation text was spotted. Check the 06-submitted screenshot.');
  } catch (err) {
    await shot(page, '99-error');
    throw err;
  } finally {
    await browser.close();
  }
}

// Error messages from Playwright include a call log that can contain the
// values being typed. Keep only the first line and mask the credentials.
function safeError(err) {
  let msg = String(err?.message || err).split('\n')[0];
  for (const secret of [PASSWORD, USERNAME]) {
    if (secret) msg = msg.split(secret).join('***');
  }
  return msg;
}

main().catch(err => {
  log('ERROR:', safeError(err));
  process.exitCode = 1;
});
