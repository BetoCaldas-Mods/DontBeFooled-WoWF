// Reads the Craftsman's Writs and Waylaid Crates from the vendored, MIT-licensed sources in tools/data/sources
// (AllTheThings for the writs and the map constants, Waylaid Value for the crates; see its README.md) and writes the
// JSON tools/gen-orders.js turns into Data/Orders.lua.
//
// Usage: node tools/import-orders.js tools/data/sources tools/data/orders.json
const fs = require("fs");
const path = require("path");

// Reputation per writ since the WoW: Forever hotfixes of 2026-12-08 (was 75, 125, 200).
const REP_BY_TIER = { Journeyman: 175, Expert: 225, Artisan: 300 };
const TIERS = { Apprentice: 1, Journeyman: 2, Expert: 3, Artisan: 4 };
const FAVOR = { 1: [5, 10], 2: [10, 20], 3: [15, 30], 4: [20, 40] };
// Crates filled with crafted goods (green) pay double; the rest (herbs, ore, cloth, dust) are white.
const CRAFTED = /\b(Fabrics|Ingots|Parts)\b/;
const FACTIONS = { HORDE_ONLY: "Horde", ALLIANCE_ONLY: "Alliance" };

function parseMaps(text) {
  const maps = {};
  for (const m of text.matchAll(/^\s*([A-Z][A-Z0-9_]*) = (\d+);/gm)) maps[m[1]] = Number(m[2]);
  return maps;
}

function parseWrits(text, maps) {
  const writs = [];
  // One block per quest: from "q(id, {" up to its "isDaily = true".
  for (const m of text.matchAll(/q\((\d+), \{\s*-- (Craftsman's Writ: .+?) \[(Journeyman|Expert|Artisan)\]([^]*?)isDaily = true/g)) {
    const [, quest, en, tier, body] = m;
    const qs = body.match(/qs = (\d+),/);
    const cost = body.match(/cost = \{ \{ "i", (\d+), (\d+) \} \},/);
    if (!qs || !cost) throw new Error(`writ ${quest}: no writ item or cost`);
    const cr = body.match(/cr = \d+,\s*-- ([^<\n]+)/);
    const coord = body.match(/coord = \{ [\d.]+, [\d.]+, MAP\.([A-Z0-9_]+) \}/);
    if (coord && !maps[coord[1]]) throw new Error(`writ ${quest}: unknown map ${coord[1]}`);
    const races = body.match(/races = ([A-Z_]+),/);
    writs.push({
      item: Number(qs[1]), quest: Number(quest), en, req: { item: Number(cost[1]), qty: Number(cost[2]) },
      rep: REP_BY_TIER[tier], npc: cr ? cr[1].trim() : "", map: coord ? maps[coord[1]] : null,
      faction: races ? FACTIONS[races[1]] || null : null,
    });
  }
  return writs;
}

function parseCrates(text) {
  const crates = [];
  for (const m of text.matchAll(/\{id=(\d+), name="([^"]+)", level=\d+, favor=(\w+),[^]*?options=\{(.*?)\}\}/g)) {
    const [, id, name, listed, opts] = m;
    const tier = TIERS[(name.match(/(Apprentice|Journeyman|Expert|Artisan)/) || [])[1]];
    if (!tier) throw new Error(`crate ${id}: no tier in "${name}"`);
    const quality = CRAFTED.test(name) ? 2 : 1;
    const favor = FAVOR[tier][quality - 1];
    if (listed !== "nil" && Number(listed) !== favor) throw new Error(`crate ${id}: listed favor ${listed}, rule ${favor}`);
    const options = [...opts.matchAll(/id=(\d+), quantity=(\d+)/g)].map((o) => ({ item: Number(o[1]), qty: Number(o[2]) }));
    crates.push({ item: Number(id), en: "Waylaid Crate: " + name, tier, quality, favor, options });
  }
  return crates;
}

function build(dir) {
  const read = (f) => fs.readFileSync(path.join(dir, f), "utf8");
  return {
    writs: parseWrits(read("att-craftsmans-writs.lua"), parseMaps(read("att-maps.lua"))),
    crates: parseCrates(read("waylaid-value-Data.lua")),
  };
}

module.exports = { parseMaps, parseWrits, parseCrates, build };

if (require.main === module) {
  const [dir, dest] = process.argv.slice(2);
  if (!dir || !dest) { console.error("usage: node tools/import-orders.js <sources dir> <orders.json>"); process.exit(2); }
  const data = build(dir);
  fs.writeFileSync(dest, JSON.stringify(data, null, 1) + "\n");
  console.log(`writs ${data.writs.length} (without map ${data.writs.filter((w) => w.map === null).length}), crates ${data.crates.length}`);
}
