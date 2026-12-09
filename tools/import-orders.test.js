const test = require("node:test");
const assert = require("node:assert");
const path = require("path");
const { parseMaps, parseWrits, parseCrates, build } = require("./import-orders");

const MAPS = `local MAP = {
	FERALAS = 1444;
	ARATHI_HIGHLANDS = 1417;
	DUSKWOOD = 1431;
};`;

const WRITS = `
					prof(ALCHEMY, {
						q(94260, {	-- Craftsman's Writ: Catseye Draught [Expert]
							qs = 264060,	-- Craftsman's Writ: Catseye Draught (QS!)
							cr = 262143,	-- Scout Raroul
							coord = { 72.4, 52.4, MAP.FERALAS },
							cost = { { "i", 10592, 1 } },	-- Catseye Draught
							isDaily = true,
						}),
						q(94212, {	-- Craftsman's Writ: Elixir of Wisdom [Journeyman]
							qs = 264012,	-- Craftsman's Writ: Elixir of Wisdom (QS!)
							cr = 257296,	-- Muggol Breezebeard <Wildhammer Clan>
							coord = { 48.8, 55.8, MAP.ARATHI_HIGHLANDS },
							cost = { { "i", 3383, 1 } },	-- Elixir of Wisdom
							races = HORDE_ONLY,
							isDaily = true,
						}),
						q(94321, {	-- Craftsman's Writ: Flask of Chromatic Resistance [Artisan]
							qs = 264121,	-- Craftsman's Writ: Flask of Chromatic Resistance (QS!)
							-- TODO: Wowhead doesn't list the customer yet.
							cost = { { "i", 13513, 1 } },	-- Flask of Chromatic Resistance
							isDaily = true,
						}),
						q(94237, {	-- Craftsman's Writ: Crafted Solid Shot [Journeyman]
							qs = 264037,	-- Craftsman's Writ: Crafted Solid Shot (QS!)
							coord = { 26.2, 36.2, MAP.DUSKWOOD },
							coord = { 26.1, 36.2, MAP.DUSKWOOD },	-- Battered Trunk (object 642320)
							cost = { { "i", 8069, 200 } },	-- Crafted Solid Shot
							races = ALLIANCE_ONLY,
							isDaily = true,
						}),
`;

const CRATES = `local _, A = ...
A.Crates = {
  {id=248682, name="Apprentice Herbs", level=10, favor=5, provisional=false, options={{id=2447, quantity=20, name="Peacebloom"}, {id=765, quantity=20, name="Silverleaf"}}},
  {id=248690, name="Earthly Expert Herbs", level=20, favor=15, provisional=true, options={{id=3357, quantity=20, name="Liferoot"}}},
  {id=248711, name="Artisan Fabrics", level=35, favor=nil, provisional=false, options={{id=14048, quantity=8, name="Bolt of Runecloth"}, {id=8172, quantity=2, name="Cured Thick Hide"}}},
}`;

test("map constants become uiMapIDs by name", () => {
  assert.deepStrictEqual(parseMaps(MAPS), { FERALAS: 1444, ARATHI_HIGHLANDS: 1417, DUSKWOOD: 1431 });
});

test("a writ carries its item, quantity, rep by tier, NPC and hand-in map", () => {
  const [w] = parseWrits(WRITS, parseMaps(MAPS));
  assert.deepStrictEqual(w, {
    item: 264060, quest: 94260, en: "Craftsman's Writ: Catseye Draught", req: { item: 10592, qty: 1 }, rep: 225,
    npc: "Scout Raroul", map: 1444, faction: null,
  });
});

test("the NPC's title is dropped and a one-faction writ keeps its faction", () => {
  const w = parseWrits(WRITS, parseMaps(MAPS))[1];
  assert.strictEqual(w.npc, "Muggol Breezebeard");
  assert.strictEqual(w.rep, 175);
  assert.strictEqual(w.faction, "Horde");
});

test("a writ without a known customer has no NPC and no map", () => {
  const w = parseWrits(WRITS, parseMaps(MAPS))[2];
  assert.strictEqual(w.npc, "");
  assert.strictEqual(w.map, null);
  assert.strictEqual(w.rep, 300);
});

test("a writ handed in at an object takes the first spot's map, and its quantity", () => {
  const w = parseWrits(WRITS, parseMaps(MAPS))[3];
  assert.strictEqual(w.map, 1431);
  assert.strictEqual(w.npc, "");
  assert.deepStrictEqual(w.req, { item: 8069, qty: 200 });
  assert.strictEqual(w.faction, "Alliance");
});

test("an unknown map constant is an error, not a silent gap", () => {
  assert.throws(() => parseWrits(WRITS, { FERALAS: 1444 }), /ARATHI_HIGHLANDS/);
});

test("crates get tier from the name, quality from the kind, and Favor from the rule", () => {
  const crates = parseCrates(CRATES);
  assert.deepStrictEqual(crates[0], {
    item: 248682, en: "Waylaid Crate: Apprentice Herbs", tier: 1, quality: 1, favor: 5,
    options: [{ item: 2447, qty: 20 }, { item: 765, qty: 20 }],
  });
  assert.strictEqual(crates[1].tier, 3);
  assert.strictEqual(crates[1].favor, 15);
  assert.strictEqual(crates[2].quality, 2);
  assert.strictEqual(crates[2].favor, 40);
});

test("a crate whose listed Favor disagrees with the rule is an error", () => {
  assert.throws(() => parseCrates(CRATES.replace("favor=5", "favor=10")), /favor/);
});

test("the vendored sources give 150 writs and 30 crates", () => {
  const data = build(path.join(__dirname, "data", "sources"));
  assert.strictEqual(data.writs.length, 150);
  assert.strictEqual(data.crates.length, 30);
  assert.ok(data.writs.every((w) => w.en.startsWith("Craftsman's Writ: ")));
});
