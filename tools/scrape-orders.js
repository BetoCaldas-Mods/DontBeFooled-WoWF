// Collects the Craftsman's Writs and Waylaid Crates of WoW Forever from Wowhead, as the JSON tools/gen-orders.js
// reads (tools/data/orders-wowhead.json).
//
// Wowhead builds its pages in the browser, so this runs there: open https://www.wowhead.com/forever/ , paste this
// file into the developer console and run `await scrapeOrders()`. The result is copied to the clipboard (copy()) and
// returned; `problems` lists what could not be read and needs a look by hand before saving.
async function scrapeOrders() {
  const COIN_POUCH = 284584;
  const TIERS = { Apprentice: 1, Journeyman: 2, Expert: 3, Artisan: 4 };
  const FAVOR = { 1: [5, 10], 2: [10, 20], 3: [15, 30], 4: [20, 40] };
  const problems = [];
  // One request every 4 s, cached for reruns; Wowhead answers bursts with 403 or a "confirm you are human" page
  // (405): wait and retry then, and if the check page shows in the tab, complete it by hand before rerunning.
  const cache = (window.__scrapeCache = window.__scrapeCache || new Map());
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const page = async (path) => {
    if (cache.has(path)) return cache.get(path);
    for (let wait = 30000; ; wait = Math.min(wait * 2, 300000)) {
      await sleep(4000);
      const res = await fetch("/forever" + path);
      // the search also lists quests named like the items: their "item" pages answer 404/405; skip those
      if (res.status >= 400 && res.status < 500 && res.status !== 403 && res.status !== 429) return "";
      if (res.ok) {
        const html = await res.text();
        cache.set(path, html);
        return html;
      }
      console.log(`${res.status} on ${path}, waiting ${wait / 1000} s`);
      await sleep(wait);
    }
  };
  const gathered = (html) => {
    const out = {};
    for (const m of html.matchAll(/WH\.Gatherer\.addData\(3, \d+, (\{.*?\})\);/g)) Object.assign(out, JSON.parse(m[1]));
    return out;
  };
  // Items whose English name starts with `prefix`, from Wowhead's search page.
  const search = async (query, prefix) => {
    const html = await page("/search?q=" + encodeURIComponent(query));
    const found = new Map();
    // only the "item" list of the results (quests and guides come in other lists)
    const guid = (html.match(/template: "item",[^]*?WH\.getPageData\("([^"]+)"\)/) || [])[1];
    const json = guid && (html.match(new RegExp(`id="data\\.${guid}">(\\[.*?\\])</script>`)) || [])[1];
    for (const it of json ? JSON.parse(json) : []) {
      if (typeof it.name === "string" && it.name.startsWith(prefix)) found.set(it.id, it.name);
    }
    return found;
  };
  // Item ID by exact English name (crate options only list names).
  const idCache = new Map();
  const itemId = async (name) => {
    if (idCache.has(name)) return idCache.get(name);
    let id = null;
    for (const candidate of [name, name.replace(/s$/, ""), name.replace(/es$/, "")]) {
      for (const [k, v] of await search(candidate.replace(/'/g, " "), candidate)) if (v === candidate) { id = k; break; }
      if (id) break;
    }
    idCache.set(name, id);
    return id;
  };

  const writs = [];
  // (an apostrophe in the query makes the CDN answer 403)
  for (const [item, en] of await search("Craftsman Writ", "Craftsman's Writ: ")) {
    const itemHtml = await page("/item=" + item);
    const quest = Number((itemHtml.match(/quest=(\d+)/) || [])[1]);
    if (!quest) continue; // not a Forever writ (other data environments share the search)
    const q = await page("/quest=" + quest);
    const items = gathered(q);
    const req = Object.keys(items).map(Number).filter((id) => id !== item && id !== COIN_POUCH);
    const qty = Number((q.match(/requesting (\d+) /) || [])[1]);
    const rep = Number((q.match(/"reprewards":\[\[\d+,(\d+)\]/) || [])[1]);
    const npc = (q.match(/End: \[url=\\\/forever\\\/npc=\d+\\\/[^\]]*\]([^\[]+)\[/) || [])[1];
    const area = Number((q.match(/"objectives":\{"(\d+)":/) || [])[1]) || null;
    if (req.length !== 1 || !qty || !rep) problems.push({ writ: item, quest, req, qty, rep });
    writs.push({ item, quest, en, req: { item: req[0], qty }, rep, npc: npc || "", area });
  }

  const crates = [];
  for (const [item, en] of await search("Waylaid Crate", "Waylaid Crate: ")) {
    const html = await page("/item=" + item);
    const tip = JSON.parse((html.match(/g_items\[\d+\]\.tooltip_enus = (".*?");/) || [])[1] || '""');
    const quality = Number((tip.match(/<b class="q(\d)">/) || [])[1]);
    const tier = TIERS[(en.match(/(Apprentice|Journeyman|Expert|Artisan)/) || [])[1]];
    const options = [];
    for (const m of tip.replace(/<br\s*\/?>/g, "\n").replace(/<[^>]+>/g, "").matchAll(/^- (\d+) (.+)$/gm)) {
      const name = m[2].trim();
      const id = await itemId(name);
      if (!id) problems.push({ crate: item, option: name });
      options.push({ item: id, qty: Number(m[1]) });
    }
    if (!tier || !quality || options.length === 0) problems.push({ crate: item, en, tier, quality, options });
    crates.push({ item, en, tier, quality, favor: tier && quality ? FAVOR[tier][quality - 1] : null, options });
  }

  const result = { writs, crates };
  console.log(`writs ${writs.length}, crates ${crates.length}, problems ${problems.length}`, problems);
  if (typeof copy === "function") copy(JSON.stringify(result, null, 1));
  return { result, problems };
}
