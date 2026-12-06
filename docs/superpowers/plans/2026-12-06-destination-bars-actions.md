# Sell and post from the destination bars — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Right click on an icon of the vendor or auction bar does what right click on the bag item does (sell / put in the AH "Sell" tab); "Ignored" reads "Back" while the ignored view is open.

**Architecture:** Icons become `SecureActionButtonTemplate` buttons whose right-button action is `type2 = "item"`, `item = "<bag> <slot>"` — the game's own "use container item", so nothing of ours touches the AH sell frame (no taint). What the click does and which footer text shows is decided by two pure functions in `Core/Bars.lua` (unit-tested); the UI only applies them. Changes to secure buttons wait out combat.

**Tech Stack:** WoW Forever addon Lua (Interface 16001, modern API), fengari tests (`node tools/runlua.js`).

**Spec:** `docs/superpowers/specs/2026-12-06-destination-bars-actions-design.md` (complements `2026-12-06-destination-bars-design.md`).

## Global Constraints

- Right click = same as right click in the bag, vendor and auction bars only. Left click does nothing. Disenchant bar: view only.
- Shift + right click keeps toggling the ignore list. In the ignored view, plain right click does nothing on ignored items.
- "Ignored" button reads "Back" ("Voltar") while the ignored view is shown.
- pt footer copy: vendor "Clique direito: vender · Shift + clique direito: ignorar"; auction "Clique direito: pôr à venda · Shift + clique direito: ignorar".
- No secure attribute / Show / Hide / SetPoint on protected frames during combat lockdown.
- Texts in all 10 languages (enUS in `Core/Init.lua` + 9 `Locales/*.lua`). Never commit `tools/deploy.ps1`.

## Review Focus

- Shift + right click must not sell: `shift-type2` overrides `type2`, so Shift never uses the item.
- A click must not toggle the ignore list twice (PostClick firing on both down and up).
- Combat at the vendor: Refresh/Hide during lockdown must not raise "action blocked"; the bar catches up at PLAYER_REGEN_ENABLED.
- The icon's bag/slot must be the current stack after a sale: the bag event rebuilds the attributes (a stale slot would use the wrong item).
- The ignored view: ignored icons get no action even though they are listed.

---

### Task 1: Click action and footer text as pure functions

**Files:**
- Modify: `Core/Bars.lua`
- Test: `tests/test_bars.lua`

**Interfaces:**
- Produces: `Bars.ClickAction(dest, ignored) -> "item" | nil` — `"item"` for dest `"vendor"` or `"auction"` when not `ignored`; nil otherwise.
- Produces: `Bars.HintKey(dest, showIgnored) -> string` — `"BAR_HINT_UNIGNORE"` when showIgnored; else `"BAR_HINT_SELL"` (vendor), `"BAR_HINT_POST"` (auction), `"BAR_HINT_IGNORE"` (disenchant / anything else).

- [ ] **Step 1: Write the failing tests** in `tests/test_bars.lua`

```lua
T.test("bars: right click acts only on vendor and auction items not ignored", function()
	T.eq(B.ClickAction("vendor", false), "item"); T.eq(B.ClickAction("auction", nil), "item")
	T.eq(B.ClickAction("disenchant", false), nil)
	T.eq(B.ClickAction("vendor", true), nil); T.eq(B.ClickAction("auction", true), nil)
end)

T.test("bars: footer text by bar and view", function()
	T.eq(B.HintKey("vendor", false), "BAR_HINT_SELL"); T.eq(B.HintKey("auction", false), "BAR_HINT_POST")
	T.eq(B.HintKey("disenchant", false), "BAR_HINT_IGNORE")
	T.eq(B.HintKey("vendor", true), "BAR_HINT_UNIGNORE"); T.eq(B.HintKey("disenchant", true), "BAR_HINT_UNIGNORE")
end)
```

- [ ] **Step 2: Run** `node tools/runlua.js tests/run_all.lua` — Expected: the two new tests FAIL (`attempt to call a nil value (field 'ClickAction')`).
- [ ] **Step 3: Implement** both functions in `Core/Bars.lua` (pure, no WoW API).
- [ ] **Step 4: Run** `node tools/runlua.js tests/run_all.lua` — Expected: 190 passed, 0 failed.
- [ ] **Step 5: Commit** `feat: decide the bar click action and footer text`

### Task 2: Texts

**Files:**
- Modify: `Core/Init.lua`, `Locales/{ptBR,deDE,frFR,esES,itIT,ruRU,koKR,zhCN,zhTW}.lua`

**Interfaces:**
- Produces keys: `BAR_HINT_SELL`, `BAR_HINT_POST`, `BAR_BACK`.
- enUS: `"Right click: sell · Shift + right click: ignore"`, `"Right click: put up for sale · Shift + right click: ignore"`, `"Back"`.
- ptBR: the Global Constraints copy, and `BAR_BACK = "Voltar"`. Other languages: same meaning, the game's own words for "right click" as the existing `BAR_HINT_IGNORE` line of that file uses them.

- [ ] **Step 1: Add the enUS keys** to `Core/Init.lua` next to `BAR_HINT_UNIGNORE`, then run `node tools/runlua.js tests/run_all.lua` — Expected: `test_locales` FAILS naming the three keys missing in the 9 locales.
- [ ] **Step 2: Add the keys to the 9 locale files** (node script in the scratchpad, as for 1.4.0's first texts).
- [ ] **Step 3: Run** `node tools/runlua.js tests/run_all.lua` and `node tools/runlua.js tests/parse_all.lua` — Expected: all passed, 0 syntax errors.
- [ ] **Step 4: Commit** `feat: texts for selling from the bars, in 10 languages`

### Task 3: Secure icons, "Back" button, combat

**Files:**
- Modify: `UI/DestinationBar.lua`, `CHANGELOG.md`

**Interfaces:**
- Consumes: `ns.Bars.ClickAction`, `ns.Bars.HintKey` (Task 1); `L.BAR_HINT_SELL`, `L.BAR_HINT_POST`, `L.BAR_BACK` (Task 2).

- [ ] **Step 1: Icons as secure buttons.** In `button(i)`: `CreateFrame("Button", nil, frame.content, "SecureActionButtonTemplate")`, `RegisterForClicks("AnyUp")`, `SetAttribute("shift-type2", "ignore")` (an action the template has no handler for: Shift + right click never uses the item). Replace `OnClick` with `SetScript("PostClick", onClick)`; `onClick` keeps its Shift + RightButton check. Keep `OnEnter`/`OnLeave`.
- [ ] **Step 2: Attributes in Refresh.** Per icon: `b:SetAttribute("type2", ns.Bars.ClickAction(current, icon.ignored))` and `b:SetAttribute("item", icon.bag .. " " .. icon.slot)`. Hidden buttons: `type2` nil.
- [ ] **Step 3: Combat.** At the top of `Refresh` and `Hide`: if `InCombatLockdown()`, set a `dirty` flag (Hide: remember a pending hide) and return; register `PLAYER_REGEN_ENABLED` and on it apply the pending hide or `Refresh()`. `button()` is only reached from Refresh, so creation is covered too.
- [ ] **Step 4: Back button and footer.** `frame.ignored:SetText(showIgnored and L.BAR_BACK or L.BAR_IGNORED)` (drop the yellow tint); `frame.hint:SetText(L[ns.Bars.HintKey(current, showIgnored)])`. Update the file's header comment (right click sells / puts up for sale).
- [ ] **Step 5: Changelog.** In `## 1.4.0 (unreleased)`, replace "It only shows: clicking an icon sells or posts nothing." with: right click on an icon does what right click on the bag item does — at the vendor it sells, at the auction house it opens the item in the Sell tab with the lowest current price; the Disenchant bar only shows. Add: the "Ignored" button reads "Back" while ignored items are shown.
- [ ] **Step 6: Run** `node tools/runlua.js tests/run_all.lua` and `node tools/runlua.js tests/parse_all.lua` — Expected: 190 passed; 0 syntax errors.
- [ ] **Step 7: Commit** `feat: sell and post from the destination bars with a right click`
- [ ] **Step 8: In-game check** (needs the user's OK for `tools/deploy.ps1`): vendor right click sells, one stack per click, bar updates; AH right click opens the Sell tab with the lowest price and "Criar Leilão" posts without "Interface action failed"; Shift + right click only ignores (nothing sold); left click does nothing; disenchant bar and ignored view: right click does nothing; "Ignorados" ↔ "Voltar"; General.log clean. If the AH click does not open the Sell tab, stop and go back to the user (spec).
