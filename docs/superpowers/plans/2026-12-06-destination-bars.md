# Destination Bars (1.4.0) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A window beside the vendor, auction house or Enchanting window that shows the bag items whose best destination is that window (sell to vendor, sell at the auction house, disenchant), with an ignore list.

**Architecture:** Pure modules (no WoW API, unit-tested with fengari) decide who can disenchant (`Core/Disenchant.lua`), which destination wins (`Core/Destination.lua`) and how the bars are built (`Core/Bars.lua`). A new `disenchant` source kind reads TSM `Destroy` or Auctionator. `Sources/Known.lua` also records each character's Enchanting rank. `UI/DestinationBar.lua` scans the bags, anchors the window and handles clicks.

**Tech Stack:** Lua (WoW Forever client, Interface 16001), tests via `node tools/runlua.js` (fengari).

**Spec:** `docs/superpowers/specs/2026-12-06-destination-bars-design.md`

## Global Constraints

- Every new addon file goes in `DontBeFooled.toc` (after the files it uses) and in `tests/parse_all.lua`; every new test suite goes in the `suites` list of `tests/run_all.lua`.
- Every new text key goes in `Core/Init.lua` (English) and all 9 files in `Locales/` with the same placeholders (`tests/test_locales.lua` enforces it).
- Commit only the files of the task. Never commit `tools/deploy.ps1`, `README.md`, `UI/Buy.lua`, `docs/curseforge-description.md` or `art/export/*` (the user's uncommitted work), unless a task names them.
- Money is copper per unit. Auction house cut `ns.VendorCheck.AH_CUT` (0.05) is reused, never copied.
- The bars only show; a plain click on an icon does nothing.
- Code comments and identifiers in English, like the rest of the repo.

## Review Focus

- A soulbound item at the vendor: never in the auction house bar; in the vendor bar if it has a vendor price; in the disenchant bar only when the current character can disenchant it. (Task 2 tests.)
- An item with an auction price but no vendor price (`vendor = 0`): must still get the auction destination, not be dropped because `VendorCheck.Evaluate` returns nil for vendor 0. (Task 2 test.)
- Two stacks of the same item in the bags: one icon with the summed count, not two. (Task 3 test.)
- Alt recorded before 1.4.0 (no `enchanting` field) or of the other faction: never counts as a disenchanter. (Task 1 tests.)
- Item data not loaded yet (`GetItemInfo` returns nil on first scan): the item is skipped and the bar rescans on `GET_ITEM_INFO_RECEIVED`, never errors. (Task 5, in-game check.)

---

### Task 1: Who can disenchant (pure) and recording the Enchanting rank

**Files:**
- Create: `Core/Disenchant.lua`
- Modify: `Sources/Known.lua` (record `char.enchanting`)
- Test: `tests/test_disenchant.lua`

**Interfaces:**
- Produces:
  - `ns.Disenchant.RequiredSkill(itemLevel: number) -> number`
  - `ns.Disenchant.IsDisenchantable(classID: number, quality: number) -> boolean` — weapon (2) or armor (4), quality 2, 3 or 4.
  - `ns.Disenchant.WhoCan(chars, current: string, faction: string, itemLevel: number, bound: boolean, countAlts: boolean) -> "player"|"alt"|nil` — `chars` is `db.known[realm]`; a character counts when `type(char.enchanting) == "number"` and `>= RequiredSkill(itemLevel)`; alts only when not `bound`, `countAlts` is true and `char.faction == faction` (a nil faction does NOT count here: mail across factions is impossible).
  - `db.known[realm][name].enchanting`: Enchanting rank (number) or nil.
  - `ns.Known.EnchanterOf(itemLevel, bound) -> "player"|"alt"|nil` (in `Sources/Known.lua`, wraps `WhoCan` with the current realm/name/faction and `db.settings.countAlts ~= false`).

- [ ] **Step 1: Write the failing tests** in `tests/test_disenchant.lua` (load with `T.ns({ "Core/Disenchant.lua" })`):

```lua
T.test("disenchant: required skill by item level", function()
	local R = D.RequiredSkill
	T.eq(R(5), 1); T.eq(R(20), 1); T.eq(R(21), 25); T.eq(R(25), 25); T.eq(R(26), 50)
	T.eq(R(50), 150); T.eq(R(60), 200); T.eq(R(65), 225); T.eq(R(66), 250); T.eq(R(90), 250)
end)
T.test("disenchant: only green or better weapons and armor", function()
	T.eq(D.IsDisenchantable(2, 2), true); T.eq(D.IsDisenchantable(4, 4), true)
	T.eq(D.IsDisenchantable(4, 1), false); T.eq(D.IsDisenchantable(4, 5), false); T.eq(D.IsDisenchantable(0, 3), false)
end)
local CHARS = {
	Me = { faction = "Horde", enchanting = 100 },
	Alt = { faction = "Horde", enchanting = 300 },
	Ally = { faction = "Alliance", enchanting = 300 },
	Old = { faction = "Horde" }, -- recorded before 1.4.0
}
T.test("disenchant: the current character with enough skill", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 40, true, true), "player") -- 40 needs 100
end)
T.test("disenchant: an unbound item can go to a same-faction alt", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 60, false, true), "alt") -- 60 needs 200
end)
T.test("disenchant: a bound item only counts the current character", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 60, true, true), nil)
end)
T.test("disenchant: alts off, other faction, or no rank recorded", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 60, false, false), nil)
	T.eq(D.WhoCan({ Me = {}, Ally = CHARS.Ally }, "Me", "Horde", 60, false, true), nil)
	T.eq(D.WhoCan({ Me = {}, Old = CHARS.Old }, "Me", "Horde", 5, false, true), nil)
	T.eq(D.WhoCan(nil, "Me", "Horde", 5, false, true), nil)
end)
```

- [ ] **Step 2: Add `"test_disenchant"` to `tests/run_all.lua`, run** `node tools/runlua.js tests/run_all.lua` — Expected: the new tests FAIL (module missing).

- [ ] **Step 3: Implement `Core/Disenchant.lua`.** `RequiredSkill`: `1` up to level 20, else `math.min(250, 25 * math.ceil((itemLevel - 20) / 5))`. Constants (`MAX_SKILL = 250`, class IDs, qualities) at the top, with a comment that the table is the Classic rule and must be confirmed in game.

- [ ] **Step 4: Run tests** — Expected: all PASS.

- [ ] **Step 5: Record the rank in `Sources/Known.lua`.** Add `scanEnchanting()` that sets `store().enchanting` to the Enchanting rank or nil. First check, in the game's AddOns folder (`K:\Blizzard\World of Warcraft\_forever_\Interface\AddOns`, e.g. TradeSkillMaster or Questie), which API the Forever client has: `GetProfessions` + `GetProfessionInfo` (skillLine 333) or `GetNumSkillLines` + `GetSkillLineInfo` (localized name; compare with the spell name of Enchanting, `C_Spell.GetSpellName(7411)` or `GetSpellInfo(7411)`). Guard every call with `pcall`. Call it from the existing login hook and on `SKILL_LINES_CHANGED` and `TRADE_SKILL_SHOW`. Add `ns.Known.EnchanterOf`. Add `Core/Disenchant.lua` to the toc (before `Sources/Known.lua`) and to `tests/parse_all.lua`.

- [ ] **Step 6: Run** `node tools/runlua.js tests/run_all.lua` and `node tools/runlua.js tests/parse_all.lua` — Expected: all pass, 0 syntax errors.

- [ ] **Step 7: Commit**

```bash
git add Core/Disenchant.lua Sources/Known.lua tests/test_disenchant.lua tests/run_all.lua tests/parse_all.lua DontBeFooled.toc
git commit -m "feat: know who on the account can disenchant an item"
```

---

### Task 2: Disenchant value source and destination choice (pure)

**Files:**
- Modify: `Sources/Sources.lua` (new kind `disenchant`), `Sources/TSM.lua`, `Sources/Auctionator.lua`, `Core/VendorCheck.lua` (extract `Expected`)
- Create: `Core/Destination.lua`
- Test: `tests/test_destination.lua`, add cases to `tests/test_sources.lua` and `tests/test_tsm.lua`

**Interfaces:**
- Consumes: nothing from Task 1.
- Produces:
  - `ns.Sources.DisenchantValue(itemID) -> copper|nil` — the first available `disenchant` source with a value > 0; source shape `{ name, priority, IsAvailable, GetDisenchantValue = function(itemID) }`. TSM (100): `TSM_API.GetCustomPriceValue("Destroy", "i:" .. itemID)`. Auctionator (50): available only when `Auctionator.API.v1.GetDisenchantPriceByItemID` is a function; calls it with `(ADDON, itemID)`.
  - `ns.VendorCheck.Expected(o) -> expected: number|nil, hours: number|nil` — the expected auction income per unit, `o` as in `Evaluate` but `vendor` may be 0 or nil (deposit then uses `MIN_DEPOSIT`); nil when `price` is missing or ≤ 0. `Evaluate` keeps its behavior and uses it.
  - `ns.Destination.Choose(o) -> dest: "vendor"|"auction"|"disenchant"|nil, value: number|nil` — `o = { vendor, price, minProfit, saleRate, soldPerDay, time, bound, quest, disenchant }`; `disenchant` is the raw source value, passed only when someone can disenchant the item (nil otherwise).

Choose rules (spec "A conta"): quest → nil. `threshold = (vendor or 0) * (1 + minProfit / 100)`. Auction candidate when not bound and `Expected` > 0; disenchant candidate `disenchant * (1 - AH_CUT)` when > 0. A candidate passes when value ≥ threshold. The highest passing candidate wins, auction on a tie. None passes → `"vendor", vendor` when vendor > 0, else nil.

- [ ] **Step 1: Write the failing tests** in `tests/test_destination.lua` (load `Core/Init.lua`, `Core/Money.lua`, `Core/VendorCheck.lua`, `Core/Destination.lua` as `test_vendorcheck.lua` does):

```lua
local function C(o) o.minProfit = o.minProfit or 10; return DS.Choose(o) end
T.test("destination: auction below the minimum profit goes to the vendor", function()
	T.eq(C({ vendor = 100, price = 105 }), "vendor")
end)
T.test("destination: auction wins with no one to disenchant", function()
	local d, v = C({ vendor = 100, price = 200 }); T.eq(d, "auction"); T.eq(v, 190)
end)
T.test("destination: disenchant beats the auction house", function()
	local d, v = C({ vendor = 100, price = 200, disenchant = 300 }); T.eq(d, "disenchant"); T.eq(v, 285)
end)
T.test("destination: disenchant below the minimum profit loses to the vendor", function()
	T.eq(C({ vendor = 100, disenchant = 110 }), "vendor") -- 104.5 < 110
end)
T.test("destination: a tie goes to the auction house", function()
	T.eq(C({ vendor = 10, price = 200, disenchant = 200 }), "auction")
end)
T.test("destination: bound items never go to the auction house", function()
	T.eq(C({ vendor = 100, price = 900, bound = true }), "vendor")
	T.eq(C({ vendor = 100, price = 900, bound = true, disenchant = 300 }), "disenchant")
	T.eq(C({ vendor = 0, price = 900, bound = true }), nil)
end)
T.test("destination: no vendor price still goes to the auction house", function()
	local d, v = C({ vendor = 0, price = 50 }); T.eq(d, "auction"); T.eq(v, 47.5)
end)
T.test("destination: quest items and items with no price stay out", function()
	T.eq(C({ vendor = 100, price = 900, quest = true }), nil)
	T.eq(C({}), nil)
end)
```

In `tests/test_sources.lua`: register two `disenchant` sources and check `S.DisenchantValue` takes the highest available one and skips one that errors or returns 0. In `tests/test_tsm.lua`: add `Destroy = 1234` to `raw` and check `ns.Sources.DisenchantValue(1) == 1234`.

- [ ] **Step 2: Add `"test_destination"` to `tests/run_all.lua`, run** — Expected: new tests FAIL.

- [ ] **Step 3: Implement** `Sources.DisenchantValue` (add `disenchant = {}` to `registry` and document the kind in the header comment), the TSM and Auctionator registrations, `VendorCheck.Expected`, and `Core/Destination.lua`. Add `Core/Destination.lua` to the toc (after `Core/VendorCheck.lua`) and to `tests/parse_all.lua`.

- [ ] **Step 4: Run** `node tools/runlua.js tests/run_all.lua` and `tests/parse_all.lua` — Expected: all pass, including the existing `test_vendorcheck` suite unchanged.

- [ ] **Step 5: Commit**

```bash
git add Core/Destination.lua Core/VendorCheck.lua Sources/Sources.lua Sources/TSM.lua Sources/Auctionator.lua tests/test_destination.lua tests/test_sources.lua tests/test_tsm.lua tests/run_all.lua tests/parse_all.lua DontBeFooled.toc
git commit -m "feat: pick each item's best destination, disenchant included"
```

---

### Task 3: Building the bars and the ignore list (pure)

**Files:**
- Create: `Core/Bars.lua`
- Modify: `Core/Init.lua` (db defaults)
- Test: `tests/test_bars.lua`

**Interfaces:**
- Consumes: nothing (entries arrive with `dest` and `value` already chosen).
- Produces:
  - `ns.Bars.Build(entries, dest: string, ignored: table, showIgnored: boolean) -> list` — `entries` = `{ { itemID, count, bag, slot, dest, value }, ... }` (one per bag slot). Returns the icons for `dest`: one per itemID (counts summed, `bag`/`slot` of the first stack kept), each `{ itemID, count, bag, slot, value, total = value * count, ignored = true|nil }`. Ignored items are left out, or included with `ignored = true` when `showIgnored`. Sorted by `total` descending, then `itemID` ascending.
  - `ns.Bars.ToggleIgnored(ignored: table, itemID) -> boolean` — flips `ignored[itemID]` between `true` and `nil`; returns the new state.
  - `db.ignored` (table, account-wide), `db.barPos` (table: `{ vendor|auction|disenchant = { point, x, y } }`), `db.settings.destinationBars` (boolean, default true) — defaults set in `Core/Init.lua` next to `vendorCheck`.

- [ ] **Step 1: Write the failing tests** in `tests/test_bars.lua`:

```lua
local E = {
	{ itemID = 1, count = 5, bag = 0, slot = 1, dest = "vendor", value = 10 },
	{ itemID = 1, count = 3, bag = 1, slot = 4, dest = "vendor", value = 10 },
	{ itemID = 2, count = 1, bag = 0, slot = 2, dest = "vendor", value = 70 },
	{ itemID = 3, count = 1, bag = 0, slot = 3, dest = "auction", value = 500 },
	{ itemID = 4, count = 1, bag = 0, slot = 5, dest = "vendor", value = 1 },
}
T.test("bars: one icon per item with the counts summed", function()
	local list = B.Build(E, "vendor", {}, false)
	T.eq(#list, 3); T.eq(list[1].itemID, 1); T.eq(list[1].count, 8); T.eq(list[1].total, 80)
	T.eq(list[1].bag, 0); T.eq(list[1].slot, 1)
end)
T.test("bars: highest total first, item ID breaks ties", function()
	local list = B.Build(E, "vendor", {}, false)
	T.eq(list[2].itemID, 2); T.eq(list[3].itemID, 4)
end)
T.test("bars: only the asked destination", function()
	T.eq(#B.Build(E, "auction", {}, false), 1); T.eq(#B.Build(E, "disenchant", {}, false), 0)
end)
T.test("bars: ignored items are hidden, or shown marked", function()
	T.eq(#B.Build(E, "vendor", { [2] = true }, false), 2)
	local list = B.Build(E, "vendor", { [2] = true }, true)
	T.eq(#list, 3); T.eq(list[2].ignored, true); T.eq(list[1].ignored, nil)
end)
T.test("bars: toggling the ignore list", function()
	local ig = {}
	T.eq(B.ToggleIgnored(ig, 7), true); T.eq(ig[7], true)
	T.eq(B.ToggleIgnored(ig, 7), false); T.eq(ig[7], nil)
end)
```

- [ ] **Step 2: Add `"test_bars"` to `tests/run_all.lua`, run** — Expected: FAIL.

- [ ] **Step 3: Implement `Core/Bars.lua`** and the db defaults. Toc after `Core/Destination.lua`; add to `tests/parse_all.lua`.

- [ ] **Step 4: Run both test commands** — Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add Core/Bars.lua Core/Init.lua tests/test_bars.lua tests/run_all.lua tests/parse_all.lua DontBeFooled.toc
git commit -m "feat: build the destination bars and the ignore list"
```

---

### Task 4: Texts in 10 languages and the settings checkbox

**Files:**
- Modify: `Core/Init.lua`, `Locales/*.lua` (9 files), `UI/Settings.lua`

**Interfaces:**
- Produces these keys (English values exact; ptBR exact as below; other languages translated by the implementer):

| Key | English | ptBR |
|---|---|---|
| `BAR_VENDOR` | `Sell to the vendor` | `Vender ao vendedor` |
| `BAR_AUCTION` | `Sell at the auction house` | `Vender no leilão` |
| `BAR_DISENCHANT` | `Disenchant` | `Desencantar` |
| `BAR_TITLE` | `%s (%d)` | `%s (%d)` |
| `BAR_EMPTY_VENDOR` | `No items to sell to the vendor` | `Nenhum item para vender ao vendedor` |
| `BAR_EMPTY_AUCTION` | `No items to sell at the auction house` | `Nenhum item para vender no leilão` |
| `BAR_EMPTY_DISENCHANT` | `No items to disenchant` | `Nenhum item para desencantar` |
| `BAR_IGNORED` | `Ignored` | `Ignorados` |
| `BAR_HINT_IGNORE` | `Shift + right click an item to ignore it` | `Shift + clique direito num item para ignorá-lo` |
| `BAR_HINT_UNIGNORE` | `Shift + right click an item to stop ignoring it` | `Shift + clique direito num item para deixar de ignorá-lo` |
| `SET_DESTINATION_BARS` | `Show what to sell or disenchant at the vendor, auction house and Enchanting` | `Mostrar o que vender ou desencantar no vendedor, no leilão e no Encantamento` |

`BAR_TITLE` is the same in every language: add it to `SAME_AS_ENGLISH` for each locale in `tests/test_locales.lua`.

- [ ] **Step 1: Add the keys to `Core/Init.lua` only, run** `node tools/runlua.js tests/run_all.lua` — Expected: `test_locales` FAILS listing the missing keys per language.
- [ ] **Step 2: Add the translations to the 9 locale files, run** — Expected: all pass.
- [ ] **Step 3: Add the checkbox in `UI/Settings.lua`** below the minimum profit field (`checkbox(-280, L.SET_DESTINATION_BARS)`, saving `ns.db.settings.destinationBars`; when turned off, call `ns.DestinationBar.Hide()` if it exists; `sync()` sets its checked state). Run `tests/parse_all.lua` — Expected: 0 syntax errors.
- [ ] **Step 4: Commit**

```bash
git add Core/Init.lua Locales tests/test_locales.lua UI/Settings.lua
git commit -m "feat: destination bar texts in 10 languages and their setting"
```

---

### Task 5: The window

**Files:**
- Create: `UI/DestinationBar.lua`
- Modify: `DontBeFooled.toc` (after `UI/VendorTooltip.lua`), `tests/parse_all.lua`

**Interfaces:**
- Consumes: `ns.Disenchant.IsDisenchantable`, `ns.Known.EnchanterOf` (Task 1); `ns.Sources.DisenchantValue`, `ns.Destination.Choose` (Task 2); `ns.Bars.Build`, `ns.Bars.ToggleIgnored`, `db.ignored`, `db.barPos`, `db.settings.destinationBars` (Task 3); the `BAR_*` texts (Task 4); `ns.Sources.UnitPrice`, `ns.Sources.Sales`, `ns.Compat.GetItemInfo`.
- Produces: `ns.DestinationBar.Show(dest)`, `ns.DestinationBar.Hide()`.

Behavior (spec "A janela" and "Lista de ignorados"):
- Events: `MERCHANT_SHOW`/`MERCHANT_CLOSED` → `"vendor"`; `AUCTION_HOUSE_SHOW`/`AUCTION_HOUSE_CLOSED` → `"auction"`; `TRADE_SKILL_SHOW`/`TRADE_SKILL_CLOSE` → `"disenchant"` only when the open profession is Enchanting (check `C_TradeSkillUI.GetTradeSkillLine()` / `GetBaseProfessionInfo()` skill line 333; confirm which exists, like Task 1 Step 5). Nothing when `db.settings.destinationBars` is false.
- Anchor to the right of the opened window (`MerchantFrame`; `AuctionHouseFrame` or `AuctionFrame`; `ProfessionsFrame` or `TradeSkillFrame`), whichever exists, else screen center. Movable; on drag stop save `db.barPos[dest]`, which then wins over the anchor.
- Scan `C_Container` bags 0–4 (the backpack and the bags). Per slot: item ID, count, link, bound (`C_Container.GetContainerItemInfo(bag, slot).isBound`), quest (classID 12 or `questInfo`), item level, classID, quality and vendor price from `ns.Compat.GetItemInfo`. Skip slots whose item info is not loaded yet; rescan on `GET_ITEM_INFO_RECEIVED`. `disenchant` value only when `IsDisenchantable` and `EnchanterOf(itemLevel, bound)` is not nil. `time` from `GetGameTime()` like `UI/VendorTooltip.lua`.
- Rescan on `BAG_UPDATE_DELAYED` (or `BAG_UPDATE` debounced 0.2 s with `C_Timer.After`) while the window is shown.
- Layout: title `BAR_TITLE:format(<bar name>, #icons)`, an "Ignored" toggle button (`BAR_IGNORED`), a grid of 37 px item buttons (8 per row, count bottom right, desaturated + 50% alpha when `ignored`), `BAR_EMPTY_<DEST>` when empty, footer `BAR_HINT_IGNORE` or `BAR_HINT_UNIGNORE` by the toggle state. Window grows with the rows (max 6 rows, then scroll).
- Icon hover: `GameTooltip:SetOwner(self, "ANCHOR_RIGHT")` + `GameTooltip:SetBagItem(bag, slot)` (the existing tooltip hook adds the verdict). Shift + right click: `ns.Bars.ToggleIgnored(ns.db.ignored, itemID)` and rebuild. Every other click: nothing.

- [ ] **Step 1: Implement `UI/DestinationBar.lua`**, add it to the toc and `tests/parse_all.lua`.
- [ ] **Step 2: Run** `node tools/runlua.js tests/run_all.lua` and `node tools/runlua.js tests/parse_all.lua` — Expected: all pass, 0 syntax errors.
- [ ] **Step 3: Commit**

```bash
git add UI/DestinationBar.lua DontBeFooled.toc tests/parse_all.lua
git commit -m "feat: destination bar window at the vendor, auction house and Enchanting"
```

- [ ] **Step 4: In-game check (with the user).** Ask before running `tools/deploy.ps1` (it overwrites the CurseForge copy). Then confirm and record in the spec's "A confirmar no jogo" section:
  1. Vendor window: bar appears beside it, soulbound gear present, no auction-only items.
  2. Auction house: bar shows only auction items; vendor-price-less items with an AH price included.
  3. Enchanting window on an enchanter: disenchant bar; another profession's window shows nothing.
  4. TSM `Destroy` gives a value for a green weapon (compare with TSM's own tooltip).
  5. Shift + right click hides an item; "Ignored" shows it grey; Shift + right click brings it back; survives `/reload`.
  6. Drag the window, close and reopen: position kept.
  7. `_forever_/Logs/General.log` has no Don't Be Fooled errors.
  8. Disenchanting a few items of known level confirms the skill table (or note the right values).

---

### Task 6: Changelog

**Files:**
- Modify: `CHANGELOG.md`

- [ ] **Step 1:** Add a `## 1.4.0 (unreleased)` section in the 1.3.0 style (one summary line, then `### Added` bullets): the three bars and when each appears, best-destination rule, who counts as a disenchanter (current character or same-realm same-faction alt with enough Enchanting; bound items only the current character; alts count after logging in once with 1.4.0), disenchant value from TSM `Destroy` or Auctionator minus the 5% cut, the ignore list and its Shift + right click, the settings checkbox.
- [ ] **Step 2: Commit**

```bash
git add CHANGELOG.md
git commit -m "docs: 1.4.0 changelog"
```

The release itself (version, zip, tag) follows the `releasing-a-mod` skill when the user asks for it.
