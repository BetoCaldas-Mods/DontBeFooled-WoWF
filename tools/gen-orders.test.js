const test = require("node:test");
const assert = require("node:assert");
const fs = require("fs");
const path = require("path");
const { generate, validate } = require("./gen-orders");

const sample = JSON.parse(fs.readFileSync(path.join(__dirname, "fixtures", "orders.sample.json"), "utf8"));
const copy = () => JSON.parse(JSON.stringify(sample));

test("the file defines ns.OrderData", () => {
  assert.ok(generate(sample).startsWith("local ADDON, ns = ...\nns.OrderData = {\n"));
});

test("a writ carries its item, quantity, rep, hand-in map, NPC and English name", () => {
  assert.match(generate(sample), /\[264011\] = \{ i = 3391, n = 1, r = 175, q = 94004, z = 1444, npc = "Piq'tiko", en = "[^"]+" \},/);
});

test("a writ without a known map gets z = false, a one-faction writ gets f, and quotes are escaped", () => {
  const lua = generate(sample);
  assert.match(lua, /\[264099\] = \{ i = 12345, n = 5, r = 300, q = 94099, z = false, npc = "Someone", en = "Craftsman's Writ: \\"Quoted\\" Item", f = "Horde" \},/);
});

test("validate rejects an unknown faction", () => {
  const data = copy(); data.writs[0].faction = "Neutral";
  assert.throws(() => validate(data), /faction/);
});

test("a crate carries its tier, Favor and fill options", () => {
  const lua = generate(sample);
  assert.match(lua, /\[248682\] = \{ t = 1, fv = 5, en = "Waylaid Crate: Apprentice Herbs", o = \{ \{ 2447, 20 \}, \{ 765, 20 \} \} \},/);
  assert.match(lua, /\[248711\] = \{ t = 4, fv = 40, /);
});

test("entries come out in numeric order", () => {
  const data = copy();
  data.writs.reverse();
  const lua = generate(data);
  assert.ok(lua.indexOf("[264011]") < lua.indexOf("[264099]"));
});

test("validate rejects broken data", () => {
  const noReq = copy(); delete noReq.writs[0].req.item;
  assert.throws(() => validate(noReq), /req/);
  const badRep = copy(); badRep.writs[0].rep = 100;
  assert.throws(() => validate(badRep), /rep/);
  const noOptions = copy(); noOptions.crates[0].options = [];
  assert.throws(() => validate(noOptions), /options/);
  const badFavor = copy(); badFavor.crates[0].favor = 10;
  assert.throws(() => validate(badFavor), /favor/);
  assert.doesNotThrow(() => validate(copy()));
});
