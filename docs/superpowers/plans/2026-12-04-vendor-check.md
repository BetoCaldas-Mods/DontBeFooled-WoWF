# Leilão ou vendedor? Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Warn in the item tooltip when posting the item at the auction house is expected to earn less than the vendor price plus a minimum profit %.

**Architecture:** A pure module (`Core/VendorCheck.lua`) does all the math and builds the warning text; TSM sale data comes through a new `"sales"` kind in the existing `ns.Sources` registry; a thin UI file (`UI/VendorTooltip.lua`) hooks item tooltips, gathers inputs and adds the line. Two settings (on/off, minimum %) live in `db.settings` and the existing settings panel.

**Tech Stack:** Lua 5.1 (WoW Forever client, Interface 16001), tests on fengari via `node tools/runlua.js tests/run_all.lua`.

**Spec:** `docs/superpowers/specs/2026-12-04-vendor-check-design.md`

## Global Constraints

- Work on branch `feat/vendor-check` off `main`. Never commit `tools/deploy.ps1` (local user change).
- All math per unit, in copper. AH cut 5%. Deposit rates: 2 h = 5%, 8 h = 20%, 24 h = 60% of vendor price; `MIN_DEPOSIT = 1` copper (to be confirmed in game; one constant).
- Duration by TSM region sold-per-day: `>= 2` → 2 h; `>= 1 and < 2` → 8 h; `< 1` → 24 h.
- Expected AH = `P × 0.95 − D × (1 − s) / s`; `s <= 0` means "does not sell" (always warn, loss text). Warn when expected `< V × (1 + X/100)` (strict).
- Without sale data: expected = `P × 0.95`, no duration, text says the sale chance is unknown.
- No warning for: bound items (BoP, quest, or a "Soulbound" line), `sellPrice` 0/nil, no AH price.
- Settings: `db.settings.vendorCheck` (bool, default `true`), `db.settings.minProfit` (number, default `10`).
- Item API only through `ns.Compat` (the Forever client has no global `GetItemInfo`).
- Every new English text gets all 10 locale translations (`tests/test_locales.lua` enforces it).

## Review Focus

- TSM loaded but no sale data for this item (new/rare item) → falls back to the percentage-only text, never errors. (Task 1 & 2 tests)
- Expected value negative (low sale rate, big deposit) → loss text, never a negative money string like "-5s". (Task 1 test)
- `minProfit = 0` and expected exactly equals vendor → no warning (strict `<`). (Task 1 test)
- Tooltip built several times for the same item (bag refresh, hover) → exactly one warning line per build; no duplicated lines. (Task 3 manual check)
- TSM reports sale rate / sold per day on a different scale than the tooltip shows (e.g. ×1000) → numbers in the warning match TSM's tooltip (0,144 / 2,376 for item 10061). (Task 3 manual check)

---

### Task 1: Pure calculation and message — `Core/VendorCheck.lua`

**Files:**
- Create: `Core/VendorCheck.lua`
- Create: `tests/test_vendorcheck.lua`
- Modify: `tests/run_all.lua` (add `"test_vendorcheck"` to `suites`)
- Modify: `DontBeFooled.toc` (add `Core\VendorCheck.lua` right after `Core\Money.lua`)
- Modify: `Core/Init.lua` (English texts below), `Locales/*.lua` (all 10 translations)

**Interfaces:**
- Consumes: `ns.Money.FormatColored(copper)`, `ns.L`.
- Produces:
  - `ns.VendorCheck.AH_CUT = 0.05`, `MIN_DEPOSIT = 1`, `RATE = { [2] = 0.05, [8] = 0.20, [24] = 0.60 }`
  - `VendorCheck.Duration(soldPerDay: number) -> 2|8|24`
  - `VendorCheck.Deposit(vendor: copper, hours: 2|8|24) -> copper` = `max(MIN_DEPOSIT, floor(vendor × RATE[hours]))`
  - `VendorCheck.Evaluate(o) -> result|nil`, `o = { vendor, price, minProfit, saleRate?, soldPerDay? }`. Returns nil when `vendor` or `price` is missing/≤ 0. Sale data counts only when both `saleRate` and `soldPerDay` are numbers. Result: `{ warn = bool, expected = copper (may be negative or -math.huge), hours = n|nil, saleRate = s|nil, loss = bool }` where `loss = expected <= 0`.
  - `VendorCheck.Message(result) -> string|nil` (nil unless `result.warn`).
- English texts (in `Core/Init.lua`'s `L`):
  - `VENDOR_BETTER = "Better to sell to the vendor: %s vs ~%s at the auction house (%d h, sells %d%%)"`
  - `VENDOR_BETTER_UNKNOWN = "Better to sell to the vendor: %s vs ~%s at the auction house (sale chance unknown)"`
  - `VENDOR_BETTER_LOSS = "Better to sell to the vendor: %s; the auction house loses money (%d h, sells %d%%)"`
  - `SET_VENDOR_CHECK = "Warn when the auction house is not worth it"`
  - `SET_MIN_PROFIT = "Minimum profit over the vendor: %d%%"`
  - ptBR: "Melhor vender ao vendedor: %s contra ~%s no leilão (%d h, vende %d%%)", "… (chance de venda desconhecida)", "Melhor vender ao vendedor: %s; no leilão você perde dinheiro (%d h, vende %d%%)", "Avisar quando o leilão não compensa", "Lucro mínimo sobre o vendedor: %d%%".
  - Message wraps the whole line in `|cffff8040…|r` (alert orange); percent = `floor(s × 100 + 0.5)`.

- [ ] **Step 1: Write the failing tests** in `tests/test_vendorcheck.lua` (load `Core/Money.lua`, `Core/VendorCheck.lua` via `T.ns`, set `ns.L` from the English keys above):

```lua
T.test("vendorcheck: duration by sold per day", function()
	T.eq(VC.Duration(2.376), 2); T.eq(VC.Duration(2), 2); T.eq(VC.Duration(1.99), 8)
	T.eq(VC.Duration(1), 8); T.eq(VC.Duration(0.99), 24); T.eq(VC.Duration(0), 24)
end)
T.test("vendorcheck: deposit is a share of the vendor price, never below the minimum", function()
	T.eq(VC.Deposit(7661, 2), 383); T.eq(VC.Deposit(7661, 8), 1532); T.eq(VC.Deposit(7661, 24), 4596)
	T.eq(VC.Deposit(10, 2), 1) -- floor(0.5) = 0 -> MIN_DEPOSIT
end)
T.test("vendorcheck: turban (slow seller) warns", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.144, soldPerDay = 2.376 })
	T.eq(r.hours, 2); T.eq(r.warn, true); T.eq(r.loss, false)
	T.eq(math.floor(r.expected), 6741) -- 9018.35 - 383 * 0.856/0.144
	T.eq(VC.Message(r):find("14%", 1, true) ~= nil, true)
end)
T.test("vendorcheck: fast seller with a good margin does not warn", function()
	local r = VC.Evaluate({ vendor = 500, price = 700, minProfit = 10, saleRate = 0.703, soldPerDay = 414 })
	T.eq(r.warn, false); T.eq(VC.Message(r), nil)
end)
T.test("vendorcheck: no sale data compares the percentage only", function()
	local r = VC.Evaluate({ vendor = 500, price = 500, minProfit = 10 })
	T.eq(r.hours, nil); T.eq(r.expected, 475); T.eq(r.warn, true)
	T.eq(VC.Message(r):find("unknown", 1, true) ~= nil, true)
	r = VC.Evaluate({ vendor = 500, price = 500, minProfit = 10, saleRate = 0.5 }) -- half the data counts as none
	T.eq(r.hours, nil)
end)
T.test("vendorcheck: never sells is a loss, never a negative money string", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0, soldPerDay = 0.1 })
	T.eq(r.warn, true); T.eq(r.loss, true); T.eq(r.hours, 24)
	T.eq(VC.Message(r):find("-", 1, true), nil)
	r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.05, soldPerDay = 0.1 })
	T.eq(r.loss, true); T.eq(VC.Message(r):find("-", 1, true), nil)
end)
T.test("vendorcheck: threshold is strict", function()
	local r = VC.Evaluate({ vendor = 95, price = 100, minProfit = 0 }) -- 95 vs 95
	T.eq(r.warn, false)
end)
T.test("vendorcheck: nothing to say without both prices", function()
	T.eq(VC.Evaluate({ vendor = 0, price = 100, minProfit = 10 }), nil)
	T.eq(VC.Evaluate({ vendor = 100, minProfit = 10 }), nil)
end)
```

- [ ] **Step 2: Run** `node tools/runlua.js tests/run_all.lua` — Expected: `test_vendorcheck` FAIL (module missing).
- [ ] **Step 3: Implement `Core/VendorCheck.lua`** (pure, no WoW API; header comment like `Core/Money.lua`). `s <= 0` → `expected = -math.huge`. Add the texts to `Core/Init.lua` and all `Locales/*.lua`.
- [ ] **Step 4: Run** `node tools/runlua.js tests/run_all.lua` — Expected: `N passed, 0 failed` (locales suite included).
- [ ] **Step 5: Commit** `feat: vendor check math and warning text` (files above).

### Task 2: TSM sale data as a `"sales"` source

**Files:**
- Modify: `Sources/Sources.lua` (registry gets `sales = {}`; doc comment lists the new kind)
- Modify: `Sources/TSM.lua`
- Test: `tests/test_sources.lua`

**Interfaces:**
- Produces: `ns.Sources.Sales(itemID) -> saleRate, soldPerDay` (numbers) or `nil` when no available source returns both as numbers. Source shape: `ns.Sources.Register("sales", { name, priority, IsAvailable, GetSales = function(itemID) return saleRate, soldPerDay end })`. Calls are `pcall`-wrapped like `UnitPrice`.
- TSM source (priority 100): `TSM_API.GetCustomPriceValue("DBRegionSaleRate", "i:" .. id)` and `("DBRegionSoldPerDay", …)`. Pass values through `normalize(v)` — a local in `TSM.lua` that is identity for now; Task 3's in-game check decides whether it must divide (e.g. ×1000 storage).

- [ ] **Step 1: Failing tests** in `tests/test_sources.lua`: a fake source returning `0.144, 2.376` → `Sources.Sales(1)` returns both; a source returning `0.144, nil` → `nil`; a source whose `GetSales` errors → `nil`; with no sales source → `nil`.
- [ ] **Step 2: Run** the suite — Expected: FAIL (`Sources.Sales` nil).
- [ ] **Step 3: Implement** `Sources.Sales` and the TSM `sales` registration.
- [ ] **Step 4: Run** — Expected: `0 failed`.
- [ ] **Step 5: Commit** `feat: TSM sale rate and sold per day as a sales source`.

### Task 3: Tooltip hook, settings, docs

**Files:**
- Create: `UI/VendorTooltip.lua` (toc: after `UI\Settings.lua`)
- Modify: `Core/Init.lua` (defaults: `vendorCheck = true` when not boolean; `minProfit = 10` when not a number ≥ 0)
- Modify: `UI/Settings.lua` (checkbox `L.SET_VENDOR_CHECK` + cycle button `L.SET_MIN_PROFIT` with values `{ 0, 5, 10, 15, 20, 25, 30, 40, 50 }`, same style as the price-source button; grow the panel height to fit)
- Modify: `CHANGELOG.md` (1.3.0 entry), `README.md` / `docs/curseforge-description.md` (one short paragraph)

**Interfaces:**
- Consumes: `ns.VendorCheck.Evaluate/Message`, `ns.Sources.UnitPrice`, `ns.Sources.Sales`, `ns.Compat.GetItemInfo` (`sellPrice` = select 11, `bindType` = select 14).
- Hook: if `TooltipDataProcessor and Enum.TooltipDataType` → `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, fn)`; else `HookScript("OnTooltipSetItem", fn)` on `GameTooltip` and `ItemRefTooltip`. Item ID from `tooltip:GetItem()` link (`item:(%d+)`).
- Skip when `ns.db` is nil, `vendorCheck` off, `bindType` is 1 (BoP) or 4 (quest), or any left line equals `ITEM_SOULBOUND`. Whole body in `pcall` — a tooltip must never break.
- Add the message with `tooltip:AddLine(msg, nil, nil, nil, true)` then `tooltip:Show()` only on the `OnTooltipSetItem` path.

- [ ] **Step 1: Implement** the three files' changes above.
- [ ] **Step 2: Run** `node tools/runlua.js tests/run_all.lua` and `node tools/runlua.js tests/parse_all.lua` — Expected: `0 failed`, every file parses.
- [ ] **Step 3: Manual check in game** (ask the user before running `tools/deploy.ps1`; it overwrites the CurseForge copy):
  - Item 10061 (unbound copy) or any slow seller: one orange line, sale % and h match TSM's tooltip (0,144 → "vende 14%", 2,376 → 2 h). If TSM's values arrive scaled, fix `normalize` in `Sources/TSM.lua` and add a test.
  - Fast seller with margin: no line. Soulbound item: no line. Hover the same item repeatedly: one line each time.
  - Post a cheap item and read the deposit: confirm 5%/20%/60% and whether the minimum is 1c or 1s; update `MIN_DEPOSIT`/`RATE` and the Task 1 tests if not.
  - Toggle the setting off → no line; cycle the minimum % → threshold changes.
- [ ] **Step 4: Commit** `feat: vendor check warning in item tooltips` (never `tools/deploy.ps1`).
