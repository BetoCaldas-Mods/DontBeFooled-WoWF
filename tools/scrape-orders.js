// Collects the Craftsman's Writs and Waylaid Crates of WoW Forever from Wowhead, as the JSON tools/gen-orders.js
// reads (tools/data/orders-wowhead.json).
//
// Wowhead builds its pages in the browser, so this runs there: open https://www.wowhead.com/forever/ , paste this
// file into the developer console and run `await scrapeOrders()`. The result is copied to the clipboard (copy()) and
// returned; `problems` lists what could not be read and needs a look by hand before saving.
//
// Wowhead answers bursts with 403, or with a "confirm you are human" page (405): requests go out one every 10 s,
// pages are cached in the tab (window.__scrapeCache) so a rerun picks up where it stopped, and on 403/405/429 the
// scraper waits and retries. If the check page shows up in the tab, complete it by hand.
async function scrapeOrders() {
  const TIERS = { Apprentice: 1, Journeyman: 2, Expert: 3, Artisan: 4 };
  const FAVOR = { 1: [5, 10], 2: [10, 20], 3: [15, 30], 4: [20, 40] };
  const COIN_POUCH = 284584;
  const problems = [];
  const cache = (window.__scrapeCache = window.__scrapeCache || new Map());
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const page = async (path) => {
    if (cache.has(path)) return cache.get(path);
    for (let wait = 60000; ; wait = Math.min(wait * 2, 600000)) {
      await sleep(10000);
      const res = await fetch("/forever" + path);
      if (res.status === 404) return "";
      if (res.ok) {
        const html = await res.text();
        cache.set(path, html);
        window.__progress = `${cache.size} ${path}`;
        return html;
      }
      window.__progress = `${res.status} on ${path}, waiting ${wait / 1000} s (complete the check in the tab if shown)`;
      await sleep(wait);
    }
  };
  // One result list ("item", "quest") of Wowhead's search page.
  const results = (html, template) => {
    const guid = (html.match(new RegExp(`template: "${template}",[^]*?WH\\.getPageData\\("([^"]+)"\\)`)) || [])[1];
    const json = guid && (html.match(new RegExp(`id="data\\.${guid}">(\\[.*?\\])</script>`)) || [])[1];
    return json ? JSON.parse(json) : [];
  };
  const gathered = (html) => {
    const out = {};
    for (const m of html.matchAll(/WH\.Gatherer\.addData\(3, \d+, (\{.*?\})\);/g)) Object.assign(out, JSON.parse(m[1]));
    return out;
  };
  // Item ID by exact English name (crate options only list names). No apostrophes in queries: they get a 403.
  const idCache = new Map();
  const itemId = async (name) => {
    if (idCache.has(name)) return idCache.get(name);
    let id = null;
    const html = await page("/search?q=" + encodeURIComponent(name.replace(/'/g, " ")));
    for (const candidate of [name, name.replace(/s$/, ""), name.replace(/es$/, "")]) {
      const hit = results(html, "item").find((it) => it.name === candidate);
      if (hit) { id = hit.id; break; }
    }
    idCache.set(name, id);
    return id;
  };

  // Writs: the writ items and their daily quests (same name) come from one search page.
  const search = await page("/search?q=Craftsman%20Writ");
  const quests = new Map(results(search, "quest").filter((q) => q.daily).map((q) => [q.name, q]));
  const writs = [];
  for (const it of results(search, "item").filter((i) => i.name.startsWith("Craftsman's Writ: "))) {
    const quest = quests.get(it.name);
    if (!quest) { problems.push({ writ: it.id, why: "no quest" }); continue; }
    const q = await page("/quest=" + quest.id);
    const req = Object.keys(gathered(q)).map(Number).filter((id) => id !== it.id && id !== COIN_POUCH);
    const qty = Number((q.match(/requesting (\d+) /) || [])[1]);
    const rep = (quest.reprewards || [])[0] ? quest.reprewards[0][1] : null;
    const npc = (q.match(/End: \[url=\\\/forever\\\/npc=\d+\\\/[^\]]*\]([^\[]+)\[/) || [])[1];
    const area = Number((q.match(/"objectives":\{"(\d+)":/) || [])[1]) || null;
    if (req.length !== 1 || !qty || !rep) problems.push({ writ: it.id, quest: quest.id, req, qty, rep });
    writs.push({ item: it.id, quest: quest.id, en: it.name, req: { item: req[0], qty }, rep, npc: npc || "", area });
  }

  // Crates: each crate's tooltip lists its fill options by name.
  const crates = [];
  const crateList = results(await page("/search?q=Waylaid%20Crate"), "item").filter((i) => i.name.startsWith("Waylaid Crate: "));
  for (const it of crateList) {
    const html = await page("/item=" + it.id);
    const tip = JSON.parse((html.match(/g_items\[\d+\]\.tooltip_enus = (".*?");/) || [])[1] || '""');
    const tier = TIERS[(it.name.match(/(Apprentice|Journeyman|Expert|Artisan)/) || [])[1]];
    const quality = it.quality;
    const options = [];
    for (const m of tip.replace(/<br\s*\/?>/g, "\n").replace(/<[^>]+>/g, "").matchAll(/^- (\d+) (.+)$/gm)) {
      const name = m[2].trim();
      const id = await itemId(name);
      if (!id) problems.push({ crate: it.id, option: name });
      options.push({ item: id, qty: Number(m[1]) });
    }
    if (!tier || !quality || options.length === 0) problems.push({ crate: it.id, name: it.name, tier, quality, options });
    crates.push({ item: it.id, en: it.name, tier, quality, favor: tier && quality ? FAVOR[tier][quality - 1] : null, options });
  }

  const result = { writs, crates };
  console.log(`writs ${writs.length}, crates ${crates.length}, problems ${problems.length}`, problems);
  if (typeof copy === "function") copy(JSON.stringify(result, null, 1));
  return { result, problems };
}
