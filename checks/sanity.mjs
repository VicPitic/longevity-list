// Browser sanity checks for the built site.
//
//   node checks/sanity.mjs [dist|docs]
//
// Runs every flow on a desktop and a phone viewport, with the site served
// both at the root of a domain and under a GitHub Pages project path.

import assert from "node:assert/strict";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { chromium, devices } from "playwright";
import { serve, subpath } from "./serve.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const { server, origin } = await serve(path.join(root, process.argv[2] ?? "dist"));
const storageKey = "everyday-goods-shortlist-v1";

const viewports = {
  desktop: { viewport: { width: 1280, height: 900 } },
  mobile: devices["iPhone 13"],
};
const mounts = { root: "/", subpath };

const titles = (page) => page.locator(".card-open").allTextContents();
const prices = (page) => page.locator(".card .money").allTextContents();
const query = (page) => new URL(page.url()).searchParams;

// The page redraws on the next animation frame after an interaction. Each
// helper below acts, then waits for that frame before the check reads the
// page.
const settled = (page) =>
  page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done))));
const click = async (locator) => (await locator.click(), settled(locator.page()));
const fill = async (locator, value) => (await locator.fill(value), settled(locator.page()));
const choose = async (locator, value) => (await locator.selectOption(value), settled(locator.page()));
const press = async (page, key) => (await page.keyboard.press(key), settled(page));

const checks = {
  async "loads all 57 products in four priority sections"({ page, problems }) {
    assert.equal(await page.locator(".card").count(), 57);
    assert.deepEqual(await page.locator(".shelf-title").allTextContents(), [
      "Starter picks",
      "Wearables and apps",
      "Buy when the need is clear",
      "For specific setups",
    ]);
    assert.deepEqual(
      await page.locator(".shelf").evaluateAll((shelves) => shelves.map((shelf) => shelf.querySelectorAll(".card").length)),
      [16, 12, 13, 16],
    );
    assert.equal(await page.locator("#results").textContent(), "57 products");
    assert.equal(await page.locator("#saved-count").textContent(), "0");
    assert.deepEqual(problems, []);
  },

  async "serves every product photo and portrait"({ page }) {
    const sources = await page.locator(".card img").evaluateAll((images) => images.map((image) => image.src));
    const photos = sources.filter((source) => source.includes("/images/"));
    assert.equal(new Set(photos).size, 57);
    assert.equal(new Set(sources.filter((source) => source.includes("/portraits/"))).size, 6);
    for (const source of new Set(sources)) {
      const response = await page.request.get(source);
      assert.equal(response.status(), 200, source);
    }
    const eager = page.locator('.card-visual img[loading="eager"]');
    assert.equal(await eager.count(), 5);
    assert.ok(await eager.first().evaluate((image) => image.complete && image.naturalWidth > 0));
  },

  async "keeps the metadata, social card and fonts"({ page, base }) {
    assert.equal(await page.title(), "Longevity List | Wellness Catalogue");
    const canonical = await page.locator('link[rel="canonical"]').getAttribute("href");
    assert.match(canonical, /^https:\/\/.+\/$/);
    assert.equal(await page.locator('meta[property="og:image"]').getAttribute("content"), canonical + "social-card.jpg");
    assert.equal(await page.locator('meta[name="twitter:card"]').getAttribute("content"), "summary_large_image");
    assert.equal((await page.request.get(base + "social-card.jpg")).status(), 200);
    assert.ok(await page.evaluate(() => document.fonts.ready.then(() => document.fonts.check('16px "DM Sans"') && document.fonts.check('16px "Instrument Serif"'))));
  },

  async "shows the green pulse logo, GitHub link and credits"({ page }) {
    const mark = page.locator(".masthead .mark");
    assert.equal(await mark.locator("use").getAttribute("href"), "#i-mark");
    assert.equal(await mark.evaluate((element) => getComputedStyle(element).color), "rgb(56, 86, 68)");
    assert.equal(await page.locator(".github-mark").getAttribute("href"), "https://github.com/VicPitic/longevity-list");
    assert.equal(await page.locator(".photo-credits li").count(), 6);
  },

  async "filters by category with Orion first in Sleep"({ page }) {
    assert.equal(await page.locator(".category-tag").count(), 13);
    await click(page.locator('.category-tag[data-category="Sleep"]'));
    assert.equal(await page.locator('.category-tag[aria-pressed="true"]').textContent(), "Sleep");
    const sleep = await titles(page);
    assert.equal(sleep[0], "Orion Sleep System");
    // Products filed elsewhere but also listed under Sleep come last.
    assert.ok(sleep.includes("Oura Ring 5") && sleep.indexOf("Oura Ring 5") > sleep.indexOf("Manta Sleep Mask"));
    assert.equal(sleep.length, 16);
    assert.deepEqual(await page.locator(".shelf-title").allTextContents(), ["Sleep"]);
    assert.equal(query(page).get("category"), "Sleep");
    assert.equal(await page.locator("#sort option").first().textContent(), "By relevance");

    await click(page.locator('.category-tag[data-category="Sauna & recovery"]'));
    assert.equal(query(page).get("category"), "Sauna & recovery");
    assert.equal(await page.locator(".card").count(), 4);
    await click(page.locator('.category-tag[data-category="All"]'));
    assert.equal(query(page).has("category"), false);
    assert.equal(await page.locator(".card").count(), 57);
  },

  async "searches, shows the empty state and clears filters"({ page }) {
    await fill(page.locator("#search"), "  bryan johnson ");
    assert.equal(await page.locator("#results").textContent(), "11 products");
    assert.equal(query(page).get("q"), "bryan johnson");
    await fill(page.locator("#search"), "zzz nothing");
    assert.equal(await page.locator(".card").count(), 0);
    assert.ok(await page.locator("#empty").isVisible());
    await click(page.locator("#reset"));
    assert.equal(await page.locator(".card").count(), 57);
    assert.equal(await page.locator("#search").inputValue(), "");
    assert.ok(await page.locator("#empty").isHidden());
    assert.equal(await page.evaluate(() => document.activeElement.id), "search");
    assert.equal(new URL(page.url()).search, "");
  },

  async "shows all nine Pondorasti picks with sourced portrait badges"({ page }) {
    await fill(page.locator("#search"), "pondorasti");
    assert.equal(await page.locator(".card").count(), 9);
    const portraits = page.locator('.card img[src="portraits/pondorasti.webp"]');
    assert.equal(await portraits.count(), 9);
    assert.deepEqual(
      await page.locator(".shelf").evaluateAll((shelves) =>
        shelves.map((shelf) => [shelf.querySelector(".shelf-title").textContent, shelf.querySelectorAll(".card").length])
      ),
      [["Starter picks", 4], ["Wearables and apps", 1], ["Buy when the need is clear", 4]],
    );
    const aranet = page.locator('[data-product="aranet4"]');
    const app = page.locator('[data-product="gentler-streak"]');
    assert.equal(await aranet.locator('.card-portrait').getAttribute('aria-label'), 'Used by Alexandru (@pondorasti)');
    assert.equal(await app.locator('.card-portrait').getAttribute('aria-label'), 'Suggested by Alexandru (@pondorasti)');
    await click(aranet.locator('.card-open'));
    assert.equal(await page.locator("#detail .brain-sources a").getAttribute("href"), "https://x.com/pondorasti/status/2127491212643107234");
  },

  async "sorts by price with quote-only products last"({ page }) {
    await choose(page.locator("#sort"), "low");
    let listed = await prices(page);
    assert.equal(listed[0], "Free");
    assert.equal(listed.at(-1), "Get quote");
    assert.equal(listed.at(-2), "$2,395");
    assert.equal(await page.locator(".shelf-title").count(), 0);
    assert.equal(await page.locator("h2.card-title").count(), 57);
    assert.equal(query(page).get("sort"), "low");
    await choose(page.locator("#sort"), "high");
    listed = await prices(page);
    assert.equal(listed[0], "$2,395");
    assert.equal(listed.at(-1), "Get quote");
    await choose(page.locator("#sort"), "recommended");
    assert.equal(query(page).has("sort"), false);
    assert.equal(await page.locator(".shelf").count(), 4);
  },

  async "shows prices, citations and expert sources in the product details"({ page }) {
    const detail = page.locator("#detail");
    await click(page.locator('[data-detail="whoop"]'));
    assert.ok(await detail.evaluate((dialog) => dialog.open));
    assert.equal(await detail.locator("h2").textContent(), "5.0 Fitness Band");
    assert.equal(await detail.locator(".meta").first().textContent(), "WHOOP · Health tracking");
    assert.equal(await detail.locator("p.money").textContent(), "About $199 USD per year");
    assert.equal(await detail.locator(".primary").textContent(), "View Product");
    assert.equal(await detail.locator(".primary").getAttribute("rel"), "noopener noreferrer");
    assert.ok((await detail.locator(".evidence-note li a").count()) >= 1);
    assert.match(await detail.locator(".evidence-note li a").first().getAttribute("href"), /^https:\/\//);
    assert.match(await detail.locator(".brain-sources li").first().textContent(), /^Used by Bryan Johnson\. /);
    assert.ok(await detail.locator("img").evaluate((image) => image.decode().then(() => image.naturalWidth > 0)));
    await press(page, "Escape");
    assert.equal(await detail.evaluate((dialog) => dialog.open), false);

    await click(page.locator('[data-detail="hevy"]'));
    assert.equal(await detail.locator("p.money").textContent(), "Free");
    assert.equal(await detail.locator(".primary").textContent(), "View App");
    assert.equal(await detail.locator(".brain-sources").count(), 0);
    await click(detail.locator("[data-close]"));
    assert.equal(await detail.evaluate((dialog) => dialog.open), false);

    await click(page.locator('[data-detail="cabin"]'));
    assert.equal(await detail.locator("p.money").textContent(), "Get a quote from the brand");
    await page.mouse.click(3, 3);
    await settled(page);
    assert.equal(await detail.evaluate((dialog) => dialog.open), false, "a backdrop click closes the dialog");
  },

  async "shows expert portraits on cards"({ page }) {
    const badges = page.locator("#portraits-omron-silver .card-portrait");
    assert.equal(await badges.count(), 1);
    assert.equal(await badges.first().getAttribute("aria-label"), "Used by Peter Attia (brand)");
    const guidance = page.locator("#portraits-creatine .card-portrait");
    assert.deepEqual(
      await guidance.evaluateAll((items) => items.map((item) => item.getAttribute("aria-label"))),
      ["Guidance from Rhonda Patrick, PhD (general approach)", "Guidance from Stuart Phillips, PhD (general approach)"],
    );
    assert.equal(await guidance.first().locator("use").getAttribute("href"), "#i-person");
    assert.equal(await page.locator('[data-detail="creatine"]').getAttribute("aria-describedby"), "portraits-creatine");
    assert.ok(await page.locator("#portraits-mask .approach img").evaluate((image) => image.decode().then(() => image.naturalWidth > 0)));
  },

  async "opens the details from the keyboard with focus on the close button"({ page }) {
    await page.locator('[data-detail="mask"]').focus();
    await press(page, "Enter");
    assert.ok(await page.locator("#detail").evaluate((dialog) => dialog.open));
    assert.equal(await page.evaluate(() => document.activeElement.getAttribute("aria-label")), "Close product details");
    await press(page, "Escape");
    assert.equal(await page.evaluate(() => document.activeElement.dataset.detail), "mask", "focus returns to the card");
  },

  async "saves to the shortlist, totals it and remembers it"({ page }) {
    const stored = () => page.evaluate((key) => JSON.parse(localStorage.getItem(key)), storageKey);
    await click(page.locator('.card [data-save="mask"]'));
    assert.equal(await page.locator('.card [data-save="mask"]').getAttribute("aria-pressed"), "true");
    assert.equal(await page.locator("#save-status").textContent(), "Saved Manta Sleep Mask");
    assert.equal(await page.locator("#saved-count").textContent(), "1");

    await click(page.locator('[data-detail="whoop"]'));
    const toggle = page.locator("#detail .secondary");
    assert.equal(await toggle.textContent(), "Save to Shortlist");
    await click(toggle);
    assert.equal(await toggle.textContent(), "Remove From Shortlist");
    await press(page, "Escape");
    await click(page.locator('.card [data-save="cabin"]'));
    await click(page.locator('.card [data-save="fitbit-air"]'));
    assert.deepEqual(await stored(), ["mask", "whoop", "cabin", "fitbit-air"]);

    await click(page.locator("#open-shortlist"));
    const shortlist = page.locator("#shortlist");
    assert.ok(await shortlist.evaluate((dialog) => dialog.open));
    assert.deepEqual(await shortlist.locator(".saved-item a").allTextContents(), [
      "Manta Sleep Mask",
      "5.0 Fitness Band",
      "Utu Small Dry Sauna Cabin",
      "Google Fitbit Air",
    ]);
    assert.deepEqual(await shortlist.locator(".saved-price").allTextContents(), ["$39", "$199/yr", "Get quote", "$99.99"]);
    assert.equal(await page.locator("#subtotal").textContent(), "$337.99");
    assert.equal(
      await page.locator("#budget-message").textContent(),
      "$1,662.01 left in your $2,000 budget. Excludes items requiring a quote. See product details for renewal or replacement costs.",
    );
    assert.equal(await shortlist.locator("progress").evaluate((bar) => bar.value), 337.99);

    await click(shortlist.locator('[data-save="whoop"]'));
    assert.equal(await shortlist.locator(".saved-item").count(), 3);
    assert.equal(await page.evaluate(() => document.activeElement.dataset.save), "cabin", "focus moves to the next row");
    await click(shortlist.locator("[data-close]").first());
    assert.equal(await shortlist.evaluate((dialog) => dialog.open), false);

    await page.reload();
    await settled(page);
    assert.equal(await page.locator("#saved-count").textContent(), "3");
    assert.equal(await page.locator('.card [data-save="cabin"]').getAttribute("aria-pressed"), "true");
    assert.equal(await page.locator('.card [data-save="whoop"]').getAttribute("aria-pressed"), "false");

    await click(page.locator("#open-shortlist"));
    for (const id of ["mask", "cabin", "fitbit-air"]) await click(shortlist.locator(`[data-save="${id}"]`));
    assert.equal(await shortlist.locator(".saved-empty").count(), 1);
    assert.equal(await page.locator("#budget-message").textContent(), "$2,000 left in your $2,000 budget.");
    assert.equal(await page.evaluate(() => document.activeElement.getAttribute("aria-label")), "Close shortlist");
    assert.deepEqual(await stored(), []);
  },

  async "reads shortlists stored by the previous site"({ page, base }) {
    await page.evaluate((key) => localStorage.setItem(key, '["orion","retired-product",7,"oura","orion"]'), storageKey);
    await page.goto(base);
    await settled(page);
    assert.equal(await page.locator("#saved-count").textContent(), "2");
    await page.evaluate((key) => localStorage.setItem(key, "not json"), storageKey);
    await page.goto(base);
    await settled(page);
    assert.equal(await page.locator("#saved-count").textContent(), "0");
    assert.equal(await page.locator(".card").count(), 57);
  },

  async "opens links from the previous site and follows history"({ page, base }) {
    await page.goto(base + "?category=Kitchen+%26+clothing&sort=high&q=ikea&collection=old&utm_source=test");
    await settled(page);
    assert.equal(await page.locator('.category-tag[aria-pressed="true"]').textContent(), "Kitchen & food");
    assert.equal(await page.locator("#search").inputValue(), "ikea");
    assert.equal(await page.locator("#sort").inputValue(), "high");
    assert.deepEqual(await titles(page), ["TILLREDA Induction Hob", "365+ Glass Containers (5)", "HEMKOMST Stainless Pan"]);

    await fill(page.locator("#search"), "ikea pan");
    assert.equal(query(page).get("category"), "Kitchen & food");
    assert.equal(query(page).has("collection"), false);
    assert.equal(query(page).get("utm_source"), "test");
    assert.ok(new URL(page.url()).pathname.endsWith(new URL(base).pathname), "the path is kept");

    await page.goto(base + "?category=Nope&sort=sideways");
    await settled(page);
    assert.equal(await page.locator(".card").count(), 57);
    assert.equal(await page.locator("#sort").inputValue(), "recommended");

    await page.evaluate(() => {
      history.pushState(null, "", "?category=Water");
      history.pushState(null, "", "?sort=low");
      history.back();
    });
    await page.waitForFunction(() => document.querySelector('.category-tag[aria-pressed="true"]')?.textContent === "Water");
    assert.equal(await page.locator(".card").count(), 1);
    assert.equal(await page.locator("#sort").inputValue(), "recommended");
  },

  async "fits the viewport with touch-sized controls"({ page, device }) {
    const overflow = () => page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    assert.equal(await overflow(), 0, "no sideways scrolling");
    const columns = await page.locator(".grid").first().evaluate((grid) => getComputedStyle(grid).gridTemplateColumns.split(" ").length);
    assert.equal(columns, device === "mobile" ? 2 : 5);
    for (const selector of [".save", ".category-tag", "#open-shortlist", ".github-mark", "#search", "#sort"]) {
      const box = await page.locator(selector).first().boundingBox();
      assert.ok(box.height >= 44, `${selector} is ${box.height}px tall`);
    }
    await click(page.locator('[data-detail="orion"]'));
    const viewport = page.viewportSize();
    const dialog = await page.locator("#detail").boundingBox();
    assert.ok(dialog.x >= 0 && dialog.y >= 0 && dialog.x + dialog.width <= viewport.width && dialog.y + dialog.height <= viewport.height);
    assert.equal(await overflow(), 0);
    await press(page, "Escape");
    await click(page.locator("#open-shortlist"));
    // The panel slides in, so measure it once the entrance has finished.
    await page.locator("#shortlist").evaluate((panel) => Promise.all(panel.getAnimations().map((animation) => animation.finished)));
    const panel = await page.locator("#shortlist").boundingBox();
    assert.ok(panel.x >= 0 && Math.round(panel.x + panel.width) <= viewport.width);
    assert.equal(await page.locator(".skip").getAttribute("href"), "#catalogue");
    assert.equal(await page.locator("#category-filter").getAttribute("role"), "group");
  },
};

async function withoutScripts({ browser, base, options }) {
  const context = await browser.newContext({ ...options, javaScriptEnabled: false });
  const page = await context.newPage();
  await page.goto(base);
  assert.equal(await page.locator(".card").count(), 57);
  assert.equal(await page.locator(".shelf-title").count(), 4);
  assert.match(await page.locator("noscript").textContent(), /Enable JavaScript/);
  await context.close();
}

const browser = await chromium.launch();
let failed = 0;
let passed = 0;

for (const [device, options] of Object.entries(viewports)) {
  for (const [mount, mountPath] of Object.entries(mounts)) {
    const base = origin + mountPath;
    const run = async (name, check) => {
      try {
        await check();
        passed += 1;
        console.log(`  ok    ${name}`);
      } catch (error) {
        failed += 1;
        console.log(`  FAIL  ${name}\n        ${String(error.message).split("\n").join("\n        ")}`);
      }
    };
    console.log(`${device}, ${mount} (${base})`);
    for (const [name, check] of Object.entries(checks)) {
      // A fresh context per check, so storage never leaks between them.
      const context = await browser.newContext(options);
      const page = await context.newPage();
      const problems = [];
      page.on("console", (message) => message.type() === "error" && problems.push(message.text()));
      page.on("pageerror", (error) => problems.push(error.message));
      page.on("requestfailed", (request) => problems.push(`failed: ${request.url()}`));
      page.on("response", (response) => response.status() >= 400 && problems.push(`${response.status()}: ${response.url()}`));
      await run(name, async () => {
        await page.goto(base);
        await settled(page);
        await check({ page, base, device, problems });
      });
      await context.close();
    }
    await run("shows the catalogue without scripts", () => withoutScripts({ browser, base, options }));
  }
}

await browser.close();
server.close();
console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
