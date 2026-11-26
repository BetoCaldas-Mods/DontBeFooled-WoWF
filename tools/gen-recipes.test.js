const test = require("node:test");
const assert = require("node:assert");
const fs = require("fs");
const path = require("path");
const { generate, parse, PROFESSIONS } = require("./gen-recipes");

const sample = fs.readFileSync(path.join(__dirname, "fixtures", "Recipes.sample.lua"), "utf8");

test("groups recipes by profession key, dropping excluded skill lines", () => {
  const out = parse(sample);
  assert.deepStrictEqual(out.enchanting.map((e) => e.id), [7418, 7420, 7421, 13868, 13937, 20034]);
  assert.deepStrictEqual(out.alchemy.map((e) => e.id), [2329, 3170]);
  assert.deepStrictEqual(out.engineering.map((e) => e.id), [3924]);
  assert.deepStrictEqual(out.blacksmithing, []);
  assert.ok(!JSON.stringify(out).includes("9999"));
});

test("crafted items carry output and yield, gear enchants carry the inventory type", () => {
  const out = parse(sample);
  assert.deepStrictEqual(out.alchemy[0], { id: 2329, f: false, o: 2454, y: 1, c: 2450, en: "Elixir of Lion's Strength" });
  assert.strictEqual(out.alchemy[1].y, 2);
  assert.strictEqual(out.engineering[0].y, 200);
  const crafted = out.enchanting.find((e) => e.id === 7421);
  assert.strictEqual(crafted.o, 6218);
  assert.strictEqual(crafted.t, undefined);
  const gear = out.enchanting.find((e) => e.id === 7418);
  assert.strictEqual(gear.t, "INVTYPE_WRIST");
  assert.strictEqual(gear.o, undefined);
});

test("profession order is fixed", () => {
  assert.deepStrictEqual(PROFESSIONS.map((p) => p.key),
    ["enchanting", "alchemy", "blacksmithing", "leatherworking", "tailoring", "engineering", "cooking", "firstaid", "poisons", "smelting"]);
});

test("crafted recipe line format", () => {
  const out = generate(sample);
  assert.match(out.alchemy, /\[2329\] = \{ f = false, o = 2454, y = 1, c = 2450, en = "[^"]+" \},/);
  assert.match(out.alchemy, /\[3170\] = \{ f = false, o = 3387, y = 2, c = 2451, en = "[^"]+" \},/);
  assert.match(out.engineering, /y = 200,/);
});

test("gear enchants keep their format", () => {
  const out = generate(sample).enchanting;
  assert.match(out, /\[7418\] = \{ f = false, t = "INVTYPE_WRIST", c = 2496, en = "Enchant Bracer - Inferior Stamina" \},/);
  assert.match(out, /\[13868\] = \{ f = 11205, t = "INVTYPE_HAND", c = 2497, en = "Enchant Gloves - Advanced Herbalism" \},/);
  assert.match(out, /\[20034\] = \{ f = 16252, t = "INVTYPE_WEAPON", c = 2502, en = "Enchant Weapon - Crusader" \},/);
  assert.match(out, /\[7420\] = \{ f = false, t = "INVTYPE_CHEST", c = 2495, en = "Enchant Chest - Minor Health" \},/);
});

test("leaves the English name out when the source has none", () => {
  assert.match(generate(sample).enchanting, /\[13937\] = \{ f = false, t = "INVTYPE_2HWEAPON", c = 2501 \},/);
});

test("every file is a Lua chunk filling ns.RecipeData.<key>", () => {
  const out = generate(sample);
  for (const { key } of PROFESSIONS) {
    assert.ok(out[key].startsWith(`local ADDON, ns = ...\nns.RecipeData = ns.RecipeData or {}\nns.RecipeData.${key} = {\n`), key);
    assert.match(out[key], /\n\}\n$/);
  }
});
