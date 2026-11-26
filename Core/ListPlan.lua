local ADDON, ns = ...

-- What "My list" asks to buy, block by block: turns the saved list (ns.List.Blocks) and the recipes into the shape
-- ns.Pricing.Blocks and ns.BuyQueue.FromBlocks take. Pure: the recipes come in through getRecipe / canBuyReady.
local ListPlan = {}
ns.ListPlan = ListPlan

-- Whether the recipe can be switched to "ready-made": it crafts an item that can be bought (not a gear enchant).
function ListPlan.Switchable(recipe, canBuyReady)
	return recipe ~= nil and not recipe.isGear and recipe.output ~= nil and recipe.output ~= false
		and canBuyReady(recipe) and true or false
end

-- The mode the item is priced in: "ready" only when it was chosen and the recipe allows it; "mat" otherwise.
function ListPlan.ModeOf(item, recipe, canBuyReady)
	if item.mode == "ready" and ListPlan.Switchable(recipe, canBuyReady) then return "ready" end
	return "mat"
end

-- blocks = List.Blocks(lists); getRecipe(spellID) -> recipe|nil (nil while its data is loading).
-- Returns { {key=, reagents={[itemID]=qty}, ready={{itemID=, qty=}...}, loaded=bool}... } in the same order;
-- loaded is false when some recipe of the block is not loaded yet (and so is missing from the sums).
-- The orders block (key "orders") takes its parts from orderParts(item) -> { ready = {{itemID, qty}...},
-- reagents = {[itemID] = qty} } | nil (nil while it is still loading).
local function addOrder(b, it, orderParts)
	local parts = orderParts and orderParts(it)
	if not parts then
		b.loaded = false
		return
	end
	for _, r in ipairs(parts.ready or {}) do b.ready[#b.ready + 1] = { itemID = r.itemID, qty = r.qty } end
	for id, qty in pairs(parts.reagents or {}) do b.reagents[id] = (b.reagents[id] or 0) + qty end
end

local function addRecipe(b, it, getRecipe, canBuyReady)
	local r = getRecipe(it.id)
	if not r then
		b.loaded = false
	elseif ListPlan.ModeOf(it, r, canBuyReady) == "ready" then
		b.ready[#b.ready + 1] = { itemID = r.output, qty = it.qty }
	else
		local times = ns.Crafts.Times(r.isGear and 1 or it.qty, r.yield)
		for _, x in ipairs(ns.Crafts.Scale(r.reagents or {}, times)) do
			b.reagents[x.itemID] = (b.reagents[x.itemID] or 0) + x.qty
		end
	end
end

function ListPlan.Build(blocks, getRecipe, canBuyReady, orderParts)
	local out = {}
	for _, block in ipairs(blocks or {}) do
		local b = { key = block.key, reagents = {}, ready = {}, loaded = true }
		for _, it in ipairs(block.items) do
			if block.key == "orders" then
				addOrder(b, it, orderParts)
			else
				addRecipe(b, it, getRecipe, canBuyReady)
			end
		end
		out[#out + 1] = b
	end
	return out
end

-- Whether some recipe of the block can be switched (the block header then shows the Materials | Ready switch).
function ListPlan.AnySwitchable(items, getRecipe, canBuyReady)
	for _, it in ipairs(items) do
		if ListPlan.Switchable(getRecipe(it.id), canBuyReady) then return true end
	end
	return false
end

-- Fixes a Pricing.Blocks result (in place) for what Build saw: a block with a recipe not loaded yet is incomplete,
-- and a block or grand total with no priced row shows no price ("—", never 0c). Returns result.
function ListPlan.Finish(input, result)
	local any = false
	for i, b in ipairs(input) do
		local priced = result.blocks[i].priced
		if not b.loaded then priced.complete, result.complete = false, false end
		local hasPrice = false
		for _, row in ipairs(priced.rows) do
			if row.total then hasPrice = true end
		end
		priced.anyPriced = hasPrice
		if hasPrice then any = true end
	end
	result.anyPriced = any
	return result
end

-- The recipe items (formula, plan, pattern) of every list item that has one: total copper, and whether any has one.
-- Items bought ready-made need no recipe. unitPrice(itemID) -> copper|nil.
function ListPlan.Formulas(blocks, getRecipe, unitPrice, canBuyReady)
	local total, any = 0, false
	for _, block in ipairs(blocks or {}) do
		for _, it in ipairs(block.key ~= "orders" and block.items or {}) do
			local r = getRecipe(it.id)
			if r and r.formula and ListPlan.ModeOf(it, r, canBuyReady) ~= "ready" then
				any = true
				total = total + (unitPrice(r.formula) or 0)
			end
		end
	end
	return total, any
end
