const test = require("node:test");
const assert = require("node:assert");
const fs = require("fs");
const path = require("path");
const { generate, parse } = require("./gen-enchants");

const sample = fs.readFileSync(path.join(__dirname, "fixtures", "Recipes.sample.lua"), "utf8");

test("keeps only Enchanting recipes that enchant gear", () => {
  const ids = parse(sample).map((e) => e.id);
  assert.deepStrictEqual(ids, [7418, 7420, 13868, 13937, 20034]);
});

test("records the formula item and the main inventory type", () => {
  const out = generate(sample);
  assert.match(out, /\[7418\] = \{ f = false, t = "INVTYPE_WRIST", en = "Enchant Bracer - Inferior Stamina" \},/);
  assert.match(out, /\[13868\] = \{ f = 11205, t = "INVTYPE_HAND", en = "Enchant Gloves - Advanced Herbalism" \},/);
  assert.match(out, /\[20034\] = \{ f = 16252, t = "INVTYPE_WEAPON", en = "Enchant Weapon - Crusader" \},/);
  assert.match(out, /\[7420\] = \{ f = false, t = "INVTYPE_CHEST", en = "Enchant Chest - Minor Health" \},/);
});

test("leaves the English name out when the source has none", () => {
  assert.match(generate(sample), /\[13937\] = \{ f = false, t = "INVTYPE_2HWEAPON" \},/);
});

test("drops crafted items and other professions", () => {
  const out = generate(sample);
  assert.doesNotMatch(out, /\[7421\]/);
  assert.doesNotMatch(out, /\[2149\]/);
});

test("output is a Lua chunk filling ns.Enchants", () => {
  const out = generate(sample);
  assert.match(out, /^-- /);
  assert.match(out, /local ADDON, ns = \.\.\.\nns\.Enchants = \{\n/);
  assert.match(out, /\n\}\n$/);
});
